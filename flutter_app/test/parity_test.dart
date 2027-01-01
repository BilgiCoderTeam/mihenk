import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mihenk_app/main.dart';
import 'package:mihenk_app/services/local_store.dart';
import 'package:mihenk_app/services/mihenk_client.dart';
import 'package:mihenk_app/theme/mihenk_theme.dart';
import 'package:mihenk_app/ui/brand_mark.dart';
import 'package:mihenk_app/ui/ebruli_effects.dart';
import 'package:mihenk_app/ui/chart_card.dart';
import 'package:mihenk_app/ui/ebruli_studio_view.dart';
import 'package:mihenk_app/ui/feedback_bar.dart';
import 'package:mihenk_app/ui/pdf_viewer_sheet.dart';
import 'package:mihenk_app/ui/rich_message_view.dart';
import 'package:mihenk_app/ui/smart_ui_card.dart';
import 'package:mihenk_app/ui/voice_panel.dart';

void main() {
  test('LocalConversationStore persists conversations, messages and kv snapshots', () {
    String? saved;
    final store = LocalConversationStore(onPersist: (raw) => saved = raw);
    store.upsertConversation(const ConversationSummary(
      id: 'c1',
      title: 'Türkçe PDF Özeti',
      model: 'magibu-melez',
      updatedAt: 100,
    ));
    store.appendMessage(const ChatMessageItem(
      conversationId: 'c1',
      role: 'user',
      content: 'Sayfa 2 nedir?',
      createdAt: 101,
    ));
    store.setKv('theme', 'dark');

    expect(saved, isNotNull);
    final restored = LocalConversationStore();
    restored.importJson(saved!);
    expect(restored.listConversations().length, 1);
    expect(restored.listConversations().first.title, 'Türkçe PDF Özeti');
    expect(restored.listMessages('c1').single.content, 'Sayfa 2 nedir?');
    expect(restored.getKv('theme'), 'dark');
  });

  test('MihenkClient serializes new PDF, SES, feedback and conversation endpoints', () async {
    final mock = MockClient((req) async {
      final path = req.url.path;
      if (path == '/api/studio/health') {
        return http.Response(jsonEncode({'magibu_melez': true, 'ebruli': {'hazir': true}, 'ebruli_edit': {'hazir': false}}), 200);
      }
      if (path == '/api/status') {
        return http.Response(jsonEncode({'v': 2, 'upstreams': {'pdf': true, 'ses': true, 'atolye': true}}), 200);
      }
      if (path == '/api/pdf/upload') {
        return http.Response(jsonEncode({'id': 'doc-42', 'name': 'notlar.pdf', 'pages': 3}), 200);
      }
      if (path == '/api/ses/tts') {
        return http.Response(jsonEncode({'id': 'clip-9', 'duration': 2.5}), 200);
      }
      if (path == '/api/ses/stt64') {
        return http.Response(jsonEncode({'text': 'Merhaba Mihenk'}), 200);
      }
      if (path == '/api/feedback') {
        return http.Response(jsonEncode({'ok': true, 'id': 1}), 200);
      }
      if (path == '/api/conversations') {
        if (req.method == 'POST') return http.Response(jsonEncode({'ok': true, 'id': 'c1'}), 200);
        return http.Response(jsonEncode({'conversations': [{'id': 'c1', 'title': 'Deneme', 'model': 'magibu-melez', 'updatedAt': 1}]}), 200);
      }
      if (path == '/api/direct/ebruli') {
        return http.Response(jsonEncode({'ok': true, 'gorsel': 'data:image/png;base64,AAAA', 'tarif': 'test', 'saniye': 1.2}), 200);
      }
      return http.Response('{}', 404);
    });

    final client = MihenkClient(baseUrl: 'http://127.0.0.1:8099', deviceId: '11111111-1111-4111-8111-111111111111', httpClient: mock);

    final h = await client.fetchStudioHealth();
    expect(h.magibuMelez, isTrue);
    expect(h.ebruliReady, isTrue);
    expect(h.pdfReady, isTrue);
    expect(h.sesReady, isTrue);

    final pdf = await client.uploadPdfBytes(bytes: utf8.encode('%PDF'), filename: 'notlar.pdf');
    expect(pdf.ok, isTrue);
    expect(pdf.docId, 'doc-42');
    expect(pdf.pageCount, 3);

    final tts = await client.synthesizeSpeech('Selam');
    expect(tts.ok, isTrue);
    expect(tts.clipId, 'clip-9');

    final stt = await client.transcribeAudioBase64('AAAA');
    expect(stt.ok, isTrue);
    expect(stt.text, 'Merhaba Mihenk');

    expect(await client.sendFeedback(runId: 'run-1', rating: 1, note: 'İyi'), isTrue);
    expect(await client.saveConversation(id: 'c1', title: 'Deneme'), isTrue);
    expect((await client.fetchConversations()).single.id, 'c1');

    final img = await client.directEbruli(istek: 'Kapadokya');
    expect(img.ok, isTrue);
    expect(img.seconds, 1.2);
  });

  testWidgets('RichMessageView renders markdown, LaTeX fractions/sqrt, table and inline chart', (tester) async {
    const sample = r'''
# Özet Başlık
Bu bir **kalın** metin ve `kod` örneğidir.

$$E = \frac{a}{b} + \sqrt{x^2 + 1}$$

| Katman | Durum |
| --- | --- |
| Rust | Hazır |

```grafik
{"type":"bar","title":"Hız","labels":["L40S","A100"],"values":[1.1,1.3]}
```
''';

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: RichMessageView(text: sample),
          ),
        ),
      ),
    );

    expect(find.text('Özet Başlık'), findsOneWidget);
    expect(find.text('Hız'), findsOneWidget);
    expect(find.text('Katman'), findsOneWidget);
    expect(find.text('Rust'), findsOneWidget);
    expect(find.text('√'), findsOneWidget);
    expect(find.byType(MihenkChartCard), findsOneWidget);
  });

  testWidgets('MihenkChartCard renders bar, line and pie specs cleanly', (tester) async {
    final bar = MihenkChartSpec.tryParse('{"type":"bar","title":"Bar","labels":["A","B"],"values":[10,20]}')!;
    final line = MihenkChartSpec.tryParse('{"type":"line","title":"Line","labels":["A","B"],"values":[5,15]}')!;
    final pie = MihenkChartSpec.tryParse('{"type":"pie","title":"Pie","labels":["A","B"],"values":[30,70]}')!;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                MihenkChartCard(spec: bar),
                MihenkChartCard(spec: line),
                MihenkChartCard(spec: pie),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Bar'), findsOneWidget);
    expect(find.text('Line'), findsOneWidget);
    expect(find.text('Pie'), findsOneWidget);
  });

  testWidgets('FeedbackBar, PdfWorkspaceView, EbruliStudioView and VoiceModePanel mount cleanly', (tester) async {
    int? gotRating;
    final mock = MockClient((req) async => http.Response('{}', 200));
    final client = MihenkClient(baseUrl: 'http://127.0.0.1:8099', deviceId: '11111111-1111-4111-8111-111111111111', httpClient: mock);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FeedbackBar(
            runId: 'run-7',
            onSubmit: (rating, _) async {
              gotRating = rating;
              return true;
            },
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Beğendim'));
    await tester.pump();
    expect(gotRating, 1);

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: PdfWorkspaceView(client: client))));
    expect(find.text('Belge / PDF Çalışma Alanı'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: EbruliStudioView(client: client))));
    expect(find.text('Ebruli Çizim'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: VoiceModePanel(client: client))));
    expect(find.text('Türkçe Ses Stüdyosu (STT + Ahenk TTS)'), findsOneWidget);
  });

  testWidgets('MihenkApp uses original light stone theme, no suggestions, and Ebruli mode transforms composer', (tester) async {
    final mock = MockClient((req) async => http.Response('{"runs":[],"conversations":[]}', 200));
    final client = MihenkClient(baseUrl: 'http://127.0.0.1:8099', deviceId: '11111111-1111-4111-8111-111111111111', httpClient: mock);

    await tester.pumpWidget(MihenkApp(client: client));
    await tester.pump(const Duration(milliseconds: 200));

    expect(MihenkTokens.light.bg, const Color(0xFFF4F3F0));
    expect(MihenkTokens.light.accent, const Color(0xFFE30613));
    expect(find.byType(BrandMark), findsAtLeastNWidgets(1));
    expect(find.byType(EbruliButton), findsOneWidget);
    // Önerilen cümleler kaldırıldı
    expect(find.text('Türkiye’nin en uzun 5 nehrini anlat'), findsNothing);
    expect(find.text('Kısa bir kira sözleşmesi PDF hazırla'), findsNothing);

    // Ebruli tuşuna basınca özel tasarım açılır
    await tester.tap(find.byType(EbruliButton));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Ne çizelim?'), findsOneWidget);
    expect(find.byType(BicimSelector), findsOneWidget);
  });

  testWidgets('RichMessageView renders Smart UI card for completed and streaming smart-ui blocks', (tester) async {
    const completed = '''
Kısa açıklama:

```smart-ui
<style>.box { padding: 12px; }</style>
<div class="box"><h2>Örnek Pano</h2><p>Dinamik içerik</p></div>
```
''';

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: RichMessageView(text: completed),
          ),
        ),
      ),
    );

    expect(find.byType(SmartUiCard), findsOneWidget);
    expect(find.text('Smart UI'), findsOneWidget);
    expect(find.text('Örnek Pano'), findsOneWidget);
    expect(find.text('Kod'), findsOneWidget);

    const streaming = '''
Hazırlanıyor:

```smart-ui
<div class="card"><h1>Canlı Kart</h1>
''';

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: RichMessageView(text: streaming, isStreaming: true),
          ),
        ),
      ),
    );

    expect(find.byType(SmartUiCard), findsOneWidget);
    expect(find.text('Smart UI hazırlanıyor…'), findsOneWidget);
  });
}
