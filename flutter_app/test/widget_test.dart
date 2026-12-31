import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mihenk_app/contract/events.dart';
import 'package:mihenk_app/ui/agent_workspace.dart';

void main() {
  test('SSE v2 parser parses plan_update, subagent_start, confirm_required and tool_result', () {
    final planEv = parseSseEvent(
      'plan_update',
      '{"activeLabel":"Ebruli konsepti çiziliyor","steps":[{"title":"Ebruli ile taslak üret","status":"done"},{"title":"Melez Vision ile incele","status":"in_progress"}]}',
    );
    expect(planEv, isA<PlanUpdateEvent>());
    final p = planEv as PlanUpdateEvent;
    expect(p.steps.length, 2);
    expect(p.steps[0].status, 'done');
    expect(p.steps[1].status, 'in_progress');
    expect(p.activeLabel, 'Ebruli konsepti çiziliyor');

    final agEv = parseSseEvent(
      'subagent_start',
      '{"agentId":"ag-1","role":"Görsel Tasarımcı","badge":"Ebruli","detail":"Koyu tema taslağı"}',
    );
    expect(agEv, isA<SubagentStartEvent>());
    expect((agEv as SubagentStartEvent).badge, 'Ebruli');

    final ev1 = parseSseEvent(
      'confirm_required',
      '{"confirmId":"cfm-1","callId":"c1","tool":"gorsel_ciz","reason":"Ebruli onayı","arguments":{"istem":"Ebruli tabela"},"timeoutSec":120}',
    );
    expect(ev1, isA<ConfirmRequiredEvent>());
    expect((ev1 as ConfirmRequiredEvent).tool, 'gorsel_ciz');

    final ev2 = parseSseEvent(
      'tool_result',
      '{"callId":"c1","name":"gorsel_ciz","ok":true,"summary":"Görsel hazır","durationMs":1450}',
    );
    expect(ev2, isA<ToolResultEvent>());
    expect((ev2 as ToolResultEvent).durationMs, 1450);
  });

  testWidgets('SpecialistBadgeRow and LivePlanChecklistCard render Ebruli badge and step states', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              SpecialistBadgeRow(
                agent: ActiveSubagent(
                  agentId: 'ag-1',
                  role: 'Görsel Tasarımcı',
                  badge: 'Ebruli',
                ),
              ),
              LivePlanChecklistCard(
                steps: [
                  PlanStepItem(title: 'Ebruli ile arayüz taslağı üret', status: 'done'),
                  PlanStepItem(title: 'Melez Vision ile renk paletini çıkar', status: 'in_progress'),
                  PlanStepItem(title: 'Bileşenleri güncelle ve doğrula', status: 'pending'),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Başlatıldı'), findsOneWidget);
    expect(find.text('Görsel Tasarımcı'), findsOneWidget);
    expect(find.text('Ebruli'), findsOneWidget);
    expect(find.text('Ebruli ile arayüz taslağı üret'), findsOneWidget);
    expect(find.text('Melez Vision ile renk paletini çıkar'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
    expect(find.byIcon(Icons.radio_button_unchecked), findsOneWidget);
  });

  testWidgets('ConfirmGateCard renders tool arguments and triggers decision callback', (tester) async {
    bool? decision;
    const req = ConfirmRequiredEvent(
      confirmId: 'cfm-42',
      callId: 'c42',
      tool: 'gorsel_ciz',
      reason: 'Ebruli çizimi için onayınız gerekir.',
      arguments: {'istem': 'Kapadokya balonları'},
      timeoutSec: 120,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConfirmGateCard(
            request: req,
            onDecision: (approved) => decision = approved,
          ),
        ),
      ),
    );

    expect(find.text('Onay Gerekli: gorsel_ciz'), findsOneWidget);
    expect(find.textContaining('Kapadokya balonları'), findsOneWidget);

    await tester.tap(find.text('Onayla ve Çalıştır'));
    await tester.pump();
    expect(decision, isTrue);
  });
}
