import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../contract/events.dart';
import 'sse_stream_bridge.dart';

class ToolSummary {
  final String name;
  final String description;
  final String policy;
  final String upstream;
  const ToolSummary({
    required this.name,
    required this.description,
    required this.policy,
    required this.upstream,
  });
}

class RunSummary {
  final String id;
  final String model;
  final String prompt;
  final String status;
  final int steps;
  const RunSummary({
    required this.id,
    required this.model,
    required this.prompt,
    required this.status,
    required this.steps,
  });
}

class ConversationSummary {
  final String id;
  final String title;
  final String model;
  final int updatedAt;
  const ConversationSummary({
    required this.id,
    required this.title,
    required this.model,
    this.updatedAt = 0,
  });
}

class ChatMessageItem {
  final int? id;
  final String conversationId;
  final String role;
  final String content;
  final Map<String, dynamic> meta;
  final int createdAt;
  const ChatMessageItem({
    this.id,
    required this.conversationId,
    required this.role,
    required this.content,
    this.meta = const {},
    this.createdAt = 0,
  });
}

class StudioHealth {
  final bool magibuMelez;
  final bool ebruliReady;
  final bool editReady;
  final bool pdfReady;
  final bool sesReady;
  final bool atolyeReady;
  const StudioHealth({
    this.magibuMelez = false,
    this.ebruliReady = false,
    this.editReady = false,
    this.pdfReady = false,
    this.sesReady = false,
    this.atolyeReady = false,
  });
}

class DirectImageResult {
  final bool ok;
  final String? imageDataUrl;
  final String? caption;
  final double? seconds;
  final String? error;
  const DirectImageResult({
    required this.ok,
    this.imageDataUrl,
    this.caption,
    this.seconds,
    this.error,
  });
}

class PdfUploadResult {
  final bool ok;
  final String docId;
  final String filename;
  final int pageCount;
  final String? error;
  const PdfUploadResult({
    required this.ok,
    this.docId = '',
    this.filename = '',
    this.pageCount = 0,
    this.error,
  });
}

class PdfRenderResult {
  final bool ok;
  final Uint8List? imageBytes;
  final String contentType;
  final String? error;
  const PdfRenderResult({
    required this.ok,
    this.imageBytes,
    this.contentType = 'image/png',
    this.error,
  });
}

class TtsResult {
  final bool ok;
  final String clipId;
  final double durationSec;
  final String? error;
  const TtsResult({
    required this.ok,
    this.clipId = '',
    this.durationSec = 0,
    this.error,
  });
}

class SttResult {
  final bool ok;
  final String text;
  final String? error;
  const SttResult({
    required this.ok,
    this.text = '',
    this.error,
  });
}

class RunDetail {
  final String runId;
  final String status;
  final String response;
  final int steps;
  const RunDetail({
    required this.runId,
    required this.status,
    required this.response,
    required this.steps,
  });
}

class MihenkClient {
  final String baseUrl;
  final String deviceId;
  final http.Client _http;
  final bool _customHttp;

  MihenkClient({
    required this.baseUrl,
    required this.deviceId,
    http.Client? httpClient,
  })  : _http = httpClient ?? http.Client(),
        _customHttp = httpClient != null;

  Map<String, String> _headers({bool jsonBody = false}) => {
        if (jsonBody) 'Content-Type': 'application/json',
        'X-Device-Id': deviceId,
      };

  Future<List<ToolSummary>> fetchTools() async {
    final uri = Uri.parse('$baseUrl/api/tools');
    final resp = await _http.get(uri, headers: _headers());
    if (resp.statusCode != 200) {
      throw Exception('Araç listesi alınamadı (${resp.statusCode})');
    }
    final map = jsonDecode(resp.body) as Map<String, dynamic>;
    final list = (map['tools'] as List<dynamic>? ?? const []);
    return list.whereType<Map<String, dynamic>>().map((m) {
      return ToolSummary(
        name: m['name']?.toString() ?? '',
        description: m['description']?.toString() ?? '',
        policy: m['policy']?.toString() ?? 'auto',
        upstream: m['upstream']?.toString() ?? '',
      );
    }).toList();
  }

  Future<List<RunSummary>> fetchRuns() async {
    final uri = Uri.parse('$baseUrl/api/runs');
    final resp = await _http.get(uri, headers: _headers());
    if (resp.statusCode != 200) return const [];
    final map = jsonDecode(resp.body) as Map<String, dynamic>;
    final list = (map['runs'] as List<dynamic>? ?? const []);
    return list.whereType<Map<String, dynamic>>().map((m) {
      return RunSummary(
        id: (m['runId'] ?? m['id'])?.toString() ?? '',
        model: m['model']?.toString() ?? 'magibu-melez',
        prompt: m['prompt']?.toString() ?? '',
        status: m['status']?.toString() ?? 'done',
        steps: (m['steps'] as num?)?.toInt() ?? 1,
      );
    }).toList();
  }

  Future<StudioHealth> fetchStudioHealth() async {
    bool magibu = false;
    bool ebruli = false;
    bool edit = false;
    bool pdf = false;
    bool ses = false;
    bool atolye = false;
    try {
      final resp = await _http.get(Uri.parse('$baseUrl/api/studio/health'), headers: _headers());
      if (resp.statusCode == 200) {
        final m = jsonDecode(resp.body) as Map<String, dynamic>;
        magibu = m['magibu_melez'] == true;
        final eb = m['ebruli'];
        final ed = m['ebruli_edit'];
        ebruli = eb is Map && eb['hazir'] == true;
        edit = ed is Map && ed['hazir'] == true;
      }
    } catch (_) {}
    try {
      final resp = await _http.get(Uri.parse('$baseUrl/api/status'), headers: _headers());
      if (resp.statusCode == 200) {
        final m = jsonDecode(resp.body) as Map<String, dynamic>;
        final up = m['upstreams'];
        if (up is Map) {
          pdf = up['pdf'] == true;
          ses = up['ses'] == true;
          atolye = up['atolye'] == true;
        }
      }
    } catch (_) {}
    return StudioHealth(
      magibuMelez: magibu,
      ebruliReady: ebruli,
      editReady: edit,
      pdfReady: pdf,
      sesReady: ses,
      atolyeReady: atolye,
    );
  }

  Future<DirectImageResult> directEbruli({
    required String istek,
    String tarz = '',
    String bicim = 'kare',
    int? tohum,
  }) async {
    final payload = <String, dynamic>{
      'istek': istek,
      'tarz': tarz,
      'bicim': bicim,
      'tohum': ?tohum,
    };
    final resp = await _http.post(
      Uri.parse('$baseUrl/api/direct/ebruli'),
      headers: _headers(jsonBody: true),
      body: jsonEncode(payload),
    );
    final m = jsonDecode(resp.body) as Map<String, dynamic>;
    if (resp.statusCode == 200 && m['ok'] == true) {
      return DirectImageResult(
        ok: true,
        imageDataUrl: (m['gorsel'] ?? m['dosya'])?.toString(),
        caption: m['tarif']?.toString(),
        seconds: (m['saniye'] as num?)?.toDouble(),
      );
    }
    return DirectImageResult(
      ok: false,
      error: m['hata']?.toString() ?? 'Görsel üretilemedi (${resp.statusCode})',
    );
  }

  Future<DirectImageResult> directEdit({
    required String fotoBase64,
    required String komut,
    int adim = 24,
    double cfg = 4.0,
    int tohum = 1,
    double? guc,
  }) async {
    final payload = <String, dynamic>{
      'foto': fotoBase64,
      'komut': komut,
      'adim': adim,
      'cfg': cfg,
      'tohum': tohum,
      'guc': ?guc,
    };
    final resp = await _http.post(
      Uri.parse('$baseUrl/api/direct/edit'),
      headers: _headers(jsonBody: true),
      body: jsonEncode(payload),
    );
    final m = jsonDecode(resp.body) as Map<String, dynamic>;
    if (resp.statusCode == 200 && m['ok'] == true) {
      return DirectImageResult(
        ok: true,
        imageDataUrl: (m['gorsel'] ?? m['foto'] ?? m['sonuc'])?.toString(),
        seconds: (m['saniye'] as num?)?.toDouble(),
      );
    }
    return DirectImageResult(
      ok: false,
      error: m['hata']?.toString() ?? 'Görsel düzenlenemedi (${resp.statusCode})',
    );
  }

  Future<PdfUploadResult> uploadPdfBytes({
    required List<int> bytes,
    required String filename,
  }) async {
    final lower = filename.toLowerCase();
    final contentType = lower.endsWith('.pdf')
        ? 'application/pdf'
        : (lower.endsWith('.txt') || lower.endsWith('.md') || lower.endsWith('.csv'))
            ? 'text/plain; charset=utf-8'
            : 'application/octet-stream';
    final resp = await _http.post(
      Uri.parse('$baseUrl/api/pdf/upload'),
      headers: {
        'Content-Type': contentType,
        'X-Device-Id': deviceId,
        'X-File-Name': Uri.encodeComponent(filename),
      },
      body: bytes,
    );
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      final m = jsonDecode(resp.body) as Map<String, dynamic>;
      return PdfUploadResult(
        ok: true,
        docId: (m['id'] ?? m['doc_id'] ?? m['docId'])?.toString() ?? '',
        filename: (m['name'] ?? filename).toString(),
        pageCount: (m['pages'] ?? m['page_count'] ?? m['pageCount']) is num
            ? ((m['pages'] ?? m['page_count'] ?? m['pageCount']) as num).toInt()
            : 1,
      );
    }
    String errMsg = 'Belge yüklenemedi (${resp.statusCode})';
    try {
      final m = jsonDecode(resp.body);
      if (m is Map && (m['message'] ?? m['error']) != null) {
        errMsg = (m['message'] ?? m['error']).toString();
      }
    } catch (_) {}
    return PdfUploadResult(ok: false, error: errMsg);
  }

  Future<PdfRenderResult> renderPdfPage({
    required String docId,
    required int page,
    int dpi = 144,
  }) async {
    final resp = await _http.post(
      Uri.parse('$baseUrl/api/pdf/render'),
      headers: _headers(jsonBody: true),
      body: jsonEncode({'doc_id': docId, 'page': page, 'dpi': dpi}),
    );
    if (resp.statusCode == 200) {
      final ct = resp.headers['content-type'] ?? 'image/png';
      if (ct.contains('application/json')) {
        final m = jsonDecode(resp.body) as Map<String, dynamic>;
        final b64 = (m['image'] ?? m['data'] ?? m['png'])?.toString() ?? '';
        if (b64.isNotEmpty) {
          final clean = b64.contains(',') ? b64.split(',').last : b64;
          return PdfRenderResult(ok: true, imageBytes: base64Decode(clean), contentType: 'image/png');
        }
        return PdfRenderResult(ok: false, error: m['error']?.toString() ?? 'Sayfa görüntüsü boş');
      }
      return PdfRenderResult(ok: true, imageBytes: resp.bodyBytes, contentType: ct);
    }
    return PdfRenderResult(ok: false, error: 'Sayfa çizilemedi (${resp.statusCode})');
  }

  Future<TtsResult> synthesizeSpeech(String text) async {
    final resp = await _http.post(
      Uri.parse('$baseUrl/api/ses/tts'),
      headers: _headers(jsonBody: true),
      body: jsonEncode({'text': text}),
    );
    if (resp.statusCode == 200) {
      final m = jsonDecode(resp.body) as Map<String, dynamic>;
      return TtsResult(
        ok: true,
        clipId: m['id']?.toString() ?? '',
        durationSec: (m['duration'] as num?)?.toDouble() ?? 0,
      );
    }
    return TtsResult(ok: false, error: 'Ses üretilemedi (${resp.statusCode})');
  }

  Future<SttResult> transcribeAudioBase64(String audioBase64, {String ext = '.m4a'}) async {
    final resp = await _http.post(
      Uri.parse('$baseUrl/api/ses/stt64'),
      headers: _headers(jsonBody: true),
      body: jsonEncode({'audio': audioBase64, 'ext': ext}),
    );
    if (resp.statusCode == 200) {
      final m = jsonDecode(resp.body) as Map<String, dynamic>;
      return SttResult(ok: true, text: (m['text'] ?? m['metin'])?.toString() ?? '');
    }
    return SttResult(ok: false, error: 'Ses çözümlenemedi (${resp.statusCode})');
  }

  Future<bool> sendFeedback({
    required String runId,
    required int rating,
    String note = '',
  }) async {
    final resp = await _http.post(
      Uri.parse('$baseUrl/api/feedback'),
      headers: _headers(jsonBody: true),
      body: jsonEncode({'runId': runId, 'rating': rating, 'note': note}),
    );
    return resp.statusCode == 200;
  }

  Future<List<ConversationSummary>> fetchConversations() async {
    final resp = await _http.get(Uri.parse('$baseUrl/api/conversations'), headers: _headers());
    if (resp.statusCode != 200) return const [];
    final m = jsonDecode(resp.body) as Map<String, dynamic>;
    final list = (m['conversations'] as List<dynamic>? ?? const []);
    return list.whereType<Map<String, dynamic>>().map((raw) {
      return ConversationSummary(
        id: raw['id']?.toString() ?? '',
        title: raw['title']?.toString() ?? 'Adsız Görev',
        model: raw['model']?.toString() ?? 'magibu-melez',
        updatedAt: (raw['updatedAt'] as num?)?.toInt() ?? 0,
      );
    }).toList();
  }

  Future<bool> saveConversation({
    required String id,
    required String title,
    String model = 'magibu-melez',
  }) async {
    final resp = await _http.post(
      Uri.parse('$baseUrl/api/conversations'),
      headers: _headers(jsonBody: true),
      body: jsonEncode({'id': id, 'title': title, 'model': model}),
    );
    return resp.statusCode == 200;
  }

  Future<List<ChatMessageItem>> fetchMessages(String convId) async {
    final resp = await _http.get(
      Uri.parse('$baseUrl/api/conversations/${Uri.encodeComponent(convId)}/messages'),
      headers: _headers(),
    );
    if (resp.statusCode != 200) return const [];
    final m = jsonDecode(resp.body) as Map<String, dynamic>;
    final list = (m['messages'] as List<dynamic>? ?? const []);
    return list.whereType<Map<String, dynamic>>().map((raw) {
      Map<String, dynamic> meta = const {};
      final rawMeta = raw['metaJson'];
      if (rawMeta is String && rawMeta.isNotEmpty) {
        try {
          final parsed = jsonDecode(rawMeta);
          if (parsed is Map<String, dynamic>) meta = parsed;
        } catch (_) {}
      }
      return ChatMessageItem(
        id: (raw['id'] as num?)?.toInt(),
        conversationId: raw['conversationId']?.toString() ?? convId,
        role: raw['role']?.toString() ?? 'assistant',
        content: raw['content']?.toString() ?? '',
        meta: meta,
        createdAt: (raw['createdAt'] as num?)?.toInt() ?? 0,
      );
    }).toList();
  }

  Future<bool> appendMessage({
    required String convId,
    required String role,
    required String content,
    Map<String, dynamic> meta = const {},
  }) async {
    final resp = await _http.post(
      Uri.parse('$baseUrl/api/conversations/${Uri.encodeComponent(convId)}/messages'),
      headers: _headers(jsonBody: true),
      body: jsonEncode({'role': role, 'content': content, 'meta': meta}),
    );
    return resp.statusCode == 200;
  }

  Future<bool> sendConfirm({
    required String confirmId,
    required bool approved,
    String? note,
  }) async {
    final uri = Uri.parse('$baseUrl/api/confirm');
    final resp = await _http.post(
      uri,
      headers: _headers(jsonBody: true),
      body: jsonEncode({
        'confirmId': confirmId,
        'approved': approved,
        'note': note,
      }),
    );
    return resp.statusCode == 200;
  }

  Future<RunDetail?> fetchRunDetail(String runId) async {
    if (runId.isEmpty) return null;
    try {
      final resp = await _http.get(
        Uri.parse('$baseUrl/api/runs/${Uri.encodeComponent(runId)}'),
        headers: _headers(),
      );
      if (resp.statusCode != 200) return null;
      final m = jsonDecode(resp.body) as Map<String, dynamic>;
      final r = m['run'];
      if (r is! Map<String, dynamic>) return null;
      return RunDetail(
        runId: (r['runId'] ?? r['run_id'] ?? runId).toString(),
        status: r['status']?.toString() ?? '',
        response: r['response']?.toString() ?? '',
        steps: (r['steps'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }

  Stream<MihenkEvent> streamRun({
    required String text,
    String model = 'magibu-melez',
    bool agentic = true,
    String mode = 'confirm',
    List<String> attachments = const [],
    List<Map<String, String>> history = const [],
  }) async* {
    final payload = jsonEncode({
      'text': text,
      'model': model,
      'agentic': agentic,
      'mode': mode,
      'attachments': attachments,
      'history': history,
    });
    final hdrs = {
      'Content-Type': 'application/json',
      'Accept': 'text/event-stream',
      'X-Device-Id': deviceId,
    };

    final Stream<String> lineStream;
    if (supportsFetchSseStream && !_customHttp) {
      lineStream = postFetchSseLines(
        url: '$baseUrl/api/run',
        headers: hdrs,
        body: payload,
      );
    } else {
      final req = http.Request('POST', Uri.parse('$baseUrl/api/run'));
      req.headers.addAll(hdrs);
      req.body = payload;
      final streamed = await _http.send(req);
      if (streamed.statusCode != 200) {
        final errBody = await streamed.stream.bytesToString();
        yield ErrorEvent(code: 'http_${streamed.statusCode}', message: errBody);
        return;
      }
      lineStream = streamed.stream.transform(utf8.decoder).transform(const LineSplitter());
    }

    String currentEvent = 'message';
    final dataLines = <String>[];

    await for (final line in lineStream) {
      if (line.isEmpty) {
        if (dataLines.isNotEmpty) {
          final parsed = parseSseEvent(currentEvent, dataLines.join('\n'));
          if (parsed != null) yield parsed;
          dataLines.clear();
          currentEvent = 'message';
        }
        continue;
      }
      if (line.startsWith(':')) continue; // SSE keep-alive comment
      if (line.startsWith('event:')) {
        currentEvent = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        dataLines.add(line.substring(5).trim());
      }
    }
    if (dataLines.isNotEmpty) {
      final parsed = parseSseEvent(currentEvent, dataLines.join('\n'));
      if (parsed != null) yield parsed;
    }
  }
}
