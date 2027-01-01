import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../contract/events.dart';
import '../services/local_store.dart';
import '../services/mihenk_client.dart';
import '../theme/mihenk_theme.dart';
import 'brand_mark.dart';
import 'ebruli_studio_view.dart';
import 'feedback_bar.dart';
import 'pdf_viewer_sheet.dart';
import 'rich_message_view.dart';
import 'voice_panel.dart';

/// Eski bileşenler ve testler için korunan renk kısayolları.
class MihenkPalette {
  static const canvas = Color(0xFFF4F3F0);
  static const rail = Color(0xFFECEAE4);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceHigh = Color(0xFFECEAE4);
  static const border = Color(0xFFE5E3DD);
  static const textPrimary = Color(0xFF111214);
  static const textMuted = Color(0xFF5B5A55);
  static const accent = Color(0xFFE30613);
  static const gold = Color(0xFFB45309);
  static const green = Color(0xFF15803D);
  static const red = Color(0xFFE30613);
}

class AgentStepEntry {
  final String kind;
  final String title;
  final String detail;
  final bool? ok;
  const AgentStepEntry({
    required this.kind,
    required this.title,
    required this.detail,
    this.ok,
  });
}

class ActiveSubagent {
  final String agentId;
  final String role;
  final String badge;
  final String? detail;
  final bool finished;
  final bool ok;
  final int? durationMs;
  const ActiveSubagent({
    required this.agentId,
    required this.role,
    required this.badge,
    this.detail,
    this.finished = false,
    this.ok = true,
    this.durationMs,
  });
}

class SpecialistBadgeRow extends StatelessWidget {
  final ActiveSubagent agent;
  const SpecialistBadgeRow({super.key, required this.agent});

  @override
  Widget build(BuildContext context) {
    final t = MihenkTokens.of(context);
    final badgeColor = t.accent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [
          Text(
            agent.finished ? 'Tamamlandı' : 'Başlatıldı',
            style: TextStyle(color: t.muted, fontSize: 13, fontWeight: FontWeight.w500),
          ),
          Icon(
            agent.badge.toLowerCase().contains('ebruli') ? Icons.auto_awesome : Icons.hub_outlined,
            size: 16,
            color: badgeColor,
          ),
          Text(
            agent.role,
            style: TextStyle(color: t.text, fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: t.accentSoft,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: badgeColor.withValues(alpha: 0.45)),
            ),
            child: Text(
              agent.badge,
              style: TextStyle(color: badgeColor, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          if (agent.durationMs != null)
            Text(
              '${(agent.durationMs! / 1000).toStringAsFixed(1)}s',
              style: TextStyle(color: t.muted, fontSize: 12),
            ),
        ],
      ),
    );
  }
}

class _PulsingDotsIndicator extends StatefulWidget {
  const _PulsingDotsIndicator();

  @override
  State<_PulsingDotsIndicator> createState() => _PulsingDotsIndicatorState();
}

class _PulsingDotsIndicatorState extends State<_PulsingDotsIndicator> with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = MihenkTokens.of(context);
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, _) {
        return SizedBox(
          width: 14,
          height: 14,
          child: Wrap(
            spacing: 2,
            runSpacing: 2,
            children: List.generate(4, (i) {
              final phase = ((_anim.value * 4) - i).abs();
              final active = phase < 1.0 || phase > 3.0;
              return Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: active ? t.accent : t.muted.withValues(alpha: 0.35),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}

class LivePlanChecklistCard extends StatelessWidget {
  final List<PlanStepItem> steps;
  const LivePlanChecklistCard({super.key, required this.steps});

  @override
  Widget build(BuildContext context) {
    final t = MihenkTokens.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: EdgeInsets.only(bottom: i == steps.length - 1 ? 0 : 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 20,
                    child: Center(
                      child: switch (steps[i].status) {
                        'done' => Icon(Icons.check_circle_outline, size: 17, color: t.ok),
                        'failed' => Icon(Icons.cancel_outlined, size: 17, color: t.danger),
                        'in_progress' => const _PulsingDotsIndicator(),
                        _ => Icon(Icons.radio_button_unchecked, size: 16, color: t.faint),
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      steps[i].title,
                      style: TextStyle(
                        color: steps[i].status == 'pending' ? t.muted : t.text,
                        fontSize: 13.5,
                        fontWeight: steps[i].status == 'in_progress' ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class ConfirmGateCard extends StatelessWidget {
  final ConfirmRequiredEvent request;
  final void Function(bool approved) onDecision;

  const ConfirmGateCard({
    super.key,
    required this.request,
    required this.onDecision,
  });

  @override
  Widget build(BuildContext context) {
    final t = MihenkTokens.of(context);
    final prettyArgs = const JsonEncoder.withIndent('  ').convert(request.arguments);
    return Container(
      margin: const EdgeInsets.only(top: 10, bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.accent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, color: t.accent, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Onay Gerekli: ${request.tool}',
                  style: TextStyle(color: t.text, fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(request.reason, style: TextStyle(color: t.muted, fontSize: 13)),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: t.codeBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: t.border),
            ),
            child: SelectableText(
              prettyArgs,
              style: TextStyle(color: t.text, fontFamily: 'monospace', fontSize: 12),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton(
                onPressed: () => onDecision(false),
                style: OutlinedButton.styleFrom(
                  foregroundColor: t.danger,
                  side: BorderSide(color: t.danger.withValues(alpha: 0.5)),
                ),
                child: const Text('Reddet'),
              ),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: () => onDecision(true),
                style: FilledButton.styleFrom(
                  backgroundColor: t.accent,
                  foregroundColor: t.accentText,
                ),
                child: const Text('Onayla ve Çalıştır'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RenderedTurn {
  final String prompt;
  final String answer;
  final String runId;
  final String? imageDataUrl;
  final List<AgentStepEntry> trace;
  final List<PlanStepItem> planSteps;
  final List<ActiveSubagent> subagents;
  final List<ArtifactEvent> artifacts;
  final String thinking;

  const _RenderedTurn({
    required this.prompt,
    required this.answer,
    this.runId = '',
    this.imageDataUrl,
    this.trace = const [],
    this.planSteps = const [],
    this.subagents = const [],
    this.artifacts = const [],
    this.thinking = '',
  });
}

class AgentWorkspacePage extends StatefulWidget {
  final MihenkClient client;
  final bool isDark;
  final VoidCallback? onToggleTheme;

  const AgentWorkspacePage({
    super.key,
    required this.client,
    this.isDark = false,
    this.onToggleTheme,
  });

  @override
  State<AgentWorkspacePage> createState() => _AgentWorkspacePageState();
}

class _AgentWorkspacePageState extends State<AgentWorkspacePage> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _controller = TextEditingController();
  final _store = LocalConversationStore();

  final List<_RenderedTurn> _turns = [];
  final List<AgentStepEntry> _liveTrace = [];
  final List<PlanStepItem> _livePlanSteps = [];
  final List<ActiveSubagent> _liveSubagents = [];
  final List<ArtifactEvent> _liveArtifacts = [];
  List<RunSummary> _history = const [];

  ConfirmRequiredEvent? _pendingConfirm;
  String _livePrompt = '';
  String _activeLabel = '';
  String _thinkingBuffer = '';
  String _answerBuffer = '';
  String _currentRunId = '';
  String _currentConvId = '';
  String _model = 'magibu-melez';
  String _mode = 'confirm'; // confirm | turbo
  String _bicim = 'kare';
  bool _ebruliMode = false;
  bool _traceExpanded = false;
  bool _busy = false;
  int _elapsedSec = 0;
  Timer? _clock;

  static const _models = [
    ('magibu-melez', 'Magibu Melez'),
    ('kivilcim', 'Kıvılcım'),
    ('ersa', 'Ersa'),
  ];

  static const _suggestions = [
    (Icons.map_outlined, 'Türkiye’nin en uzun 5 nehrini anlat'),
    (Icons.description_outlined, 'Kısa bir kira sözleşmesi PDF hazırla'),
    (Icons.mail_outline, 'Bu e-postayı daha resmî bir dille yeniden yaz:'),
    (Icons.wb_sunny_outlined, 'Bugün İstanbul’da hava nasıl?'),
  ];

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      if (mounted) setState(() {});
    });
    _loadMetadata();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _controller.dispose();
    super.dispose();
  }

  String _greeting() {
    if (_ebruliMode) return 'Ne çizelim?';
    final h = DateTime.now().hour;
    if (h < 5) return 'İyi geceler, aklınızda ne var?';
    if (h < 12) return 'Günaydın, bugün ne yapalım?';
    if (h < 18) return 'İyi günler, nasıl yardımcı olabilirim?';
    return 'İyi akşamlar, neler konuşalım?';
  }

  String _modelLabel(String id) {
    return _models.firstWhere((m) => m.$1 == id, orElse: () => _models.first).$2;
  }

  Future<void> _loadMetadata() async {
    try {
      final runs = await widget.client.fetchRuns();
      await _store.syncFromServer(widget.client);
      if (mounted) {
        setState(() => _history = runs);
      }
    } catch (_) {}
  }

  void _startClock() {
    _clock?.cancel();
    _elapsedSec = 0;
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _busy) setState(() => _elapsedSec += 1);
    });
  }

  Future<void> _submit([String? overrideText]) async {
    final text = (overrideText ?? _controller.text).trim();
    if (text.isEmpty || _busy) return;
    _controller.clear();

    if (_currentConvId.isEmpty) {
      _currentConvId = 'conv-${DateTime.now().millisecondsSinceEpoch}';
      final title = text.length > 48 ? '${text.substring(0, 48)}...' : text;
      _store.upsertConversation(ConversationSummary(
        id: _currentConvId,
        title: title,
        model: _model,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ));
      unawaited(widget.client.saveConversation(id: _currentConvId, title: title, model: _model));
    }

    _store.appendMessage(ChatMessageItem(
      conversationId: _currentConvId,
      role: 'user',
      content: text,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    ));
    unawaited(widget.client.appendMessage(convId: _currentConvId, role: 'user', content: text));

    if (_ebruliMode) {
      await _submitEbruli(text);
      return;
    }

    setState(() {
      _busy = true;
      _livePrompt = text;
      _currentRunId = '';
      _activeLabel = 'Düşünülüyor...';
      _livePlanSteps.clear();
      _liveSubagents.clear();
      _liveTrace.clear();
      _liveArtifacts.clear();
      _pendingConfirm = null;
      _thinkingBuffer = '';
      _answerBuffer = '';
    });
    _startClock();

    try {
      await for (final ev in widget.client.streamRun(
        text: text,
        model: _model,
        agentic: true,
        mode: _mode,
      )) {
        if (!mounted) break;
        setState(() {
          switch (ev) {
            case StartEvent():
              _currentRunId = ev.runId;
            case ThinkingEvent():
              _thinkingBuffer += ev.text;
            case PlanUpdateEvent():
              _livePlanSteps
                ..clear()
                ..addAll(ev.steps);
              if (ev.activeLabel != null && ev.activeLabel!.isNotEmpty) {
                _activeLabel = ev.activeLabel!;
              }
            case PlanEvent():
              _activeLabel = ev.summary;
              _liveTrace.add(AgentStepEntry(kind: 'plan', title: 'Adım ${ev.step}', detail: ev.summary));
            case SubagentStartEvent():
              _liveSubagents.add(ActiveSubagent(
                agentId: ev.agentId,
                role: ev.role,
                badge: ev.badge,
                detail: ev.detail,
              ));
              _activeLabel = '${ev.badge}: ${ev.detail ?? ev.role}';
            case SubagentEndEvent():
              final idx = _liveSubagents.indexWhere((a) => a.agentId == ev.agentId);
              if (idx >= 0) {
                final prev = _liveSubagents[idx];
                _liveSubagents[idx] = ActiveSubagent(
                  agentId: prev.agentId,
                  role: prev.role,
                  badge: prev.badge,
                  detail: prev.detail,
                  finished: true,
                  ok: ev.ok,
                  durationMs: ev.durationMs,
                );
              }
            case ToolCallEvent():
              _liveTrace.add(AgentStepEntry(
                kind: 'tool',
                title: 'Araç: ${ev.name}',
                detail: jsonEncode(ev.arguments),
              ));
            case ConfirmRequiredEvent():
              _pendingConfirm = ev;
              _activeLabel = '${ev.tool} için onay bekleniyor';
            case ToolResultEvent():
              _liveTrace.add(AgentStepEntry(
                kind: 'result',
                title: '${ev.name} (${ev.durationMs} ms)',
                detail: ev.summary,
                ok: ev.ok,
              ));
            case VerifyEvent():
              _liveTrace.add(AgentStepEntry(
                kind: 'verify',
                title: ev.passed ? 'Doğrulama geçti' : 'Doğrulama uyarısı',
                detail: ev.notes,
                ok: ev.passed,
              ));
            case ArtifactEvent():
              _liveArtifacts.add(ev);
            case TokenEvent():
              _answerBuffer += ev.text;
            case ErrorEvent():
              _liveTrace.add(AgentStepEntry(
                kind: 'error',
                title: 'Hata (${ev.code})',
                detail: ev.message,
                ok: false,
              ));
              if (_answerBuffer.isEmpty) _answerBuffer = ev.message;
            case DoneEvent():
              _activeLabel = '';
          }
        });
      }
    } catch (e) {
      if (mounted && _answerBuffer.isEmpty) {
        _answerBuffer = 'Bağlantı hatası: $e';
      }
    } finally {
      _clock?.cancel();
      if (mounted) {
        final turn = _RenderedTurn(
          prompt: _livePrompt,
          answer: _answerBuffer,
          runId: _currentRunId,
          trace: List.of(_liveTrace),
          planSteps: List.of(_livePlanSteps),
          subagents: List.of(_liveSubagents),
          artifacts: List.of(_liveArtifacts),
          thinking: _thinkingBuffer,
        );
        if (_answerBuffer.isNotEmpty) {
          _store.appendMessage(ChatMessageItem(
            conversationId: _currentConvId,
            role: 'assistant',
            content: _answerBuffer,
            meta: {'runId': _currentRunId},
            createdAt: DateTime.now().millisecondsSinceEpoch,
          ));
          unawaited(widget.client.appendMessage(
            convId: _currentConvId,
            role: 'assistant',
            content: _answerBuffer,
            meta: {'runId': _currentRunId},
          ));
        }
        setState(() {
          _turns.add(turn);
          _busy = false;
          _livePrompt = '';
          _activeLabel = '';
          _pendingConfirm = null;
          _answerBuffer = '';
          _thinkingBuffer = '';
          _liveTrace.clear();
          _livePlanSteps.clear();
          _liveSubagents.clear();
          _liveArtifacts.clear();
        });
        _loadMetadata();
      }
    }
  }

  Future<void> _submitEbruli(String prompt) async {
    setState(() {
      _busy = true;
      _livePrompt = prompt;
      _activeLabel = 'Ebruli çiziyor...';
    });
    _startClock();
    try {
      final res = await widget.client.directEbruli(istek: prompt, bicim: _bicim);
      if (!mounted) return;
      final answer = res.ok
          ? (res.caption?.isNotEmpty == true ? res.caption! : 'Görsel hazır.')
          : (res.error ?? 'Görsel üretilemedi.');
      setState(() {
        _turns.add(_RenderedTurn(
          prompt: prompt,
          answer: answer,
          imageDataUrl: res.imageDataUrl,
        ));
      });
    } finally {
      _clock?.cancel();
      if (mounted) {
        setState(() {
          _busy = false;
          _livePrompt = '';
          _activeLabel = '';
        });
      }
    }
  }

  Future<void> _handleConfirm(bool approved) async {
    final req = _pendingConfirm;
    if (req == null) return;
    setState(() => _pendingConfirm = null);
    await widget.client.sendConfirm(confirmId: req.confirmId, approved: approved);
  }

  void _newChat() {
    if (_busy) return;
    setState(() {
      _turns.clear();
      _livePrompt = '';
      _activeLabel = '';
      _currentConvId = '';
      _currentRunId = '';
      _answerBuffer = '';
      _thinkingBuffer = '';
      _pendingConfirm = null;
      _livePlanSteps.clear();
      _liveSubagents.clear();
      _liveTrace.clear();
      _liveArtifacts.clear();
    });
  }

  void _openToolSheet(Widget child, {String title = ''}) {
    final t = MihenkTokens.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: t.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.88,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
                child: Row(
                  children: [
                    Text(
                      title,
                      style: TextStyle(color: t.text, fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: Icon(Icons.close, color: t.muted, size: 20),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: t.border),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = MihenkTokens.of(context);
    final wide = MediaQuery.of(context).size.width >= 900;
    final isEmpty = _turns.isEmpty && !_busy && _livePrompt.isEmpty;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: t.bg,
      drawer: wide ? null : Drawer(backgroundColor: t.side, child: _buildSidebar(t, inDrawer: true)),
      body: Row(
        children: [
          if (wide) SizedBox(width: 256, child: _buildSidebar(t)),
          Expanded(
            child: Column(
              children: [
                _buildHeader(t, wide, isEmpty),
                Expanded(
                  child: isEmpty ? _buildEmptyWelcome(t, wide) : _buildChatBody(t),
                ),
                if (!isEmpty)
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 760),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildComposer(t),
                              const SizedBox(height: 6),
                              Text(
                                'Yapay zekâ hata yapabilir. Önemli bilgileri doğrulayın.',
                                style: TextStyle(color: t.faint, fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar(MihenkTokens t, {bool inDrawer = false}) {
    final convs = _store.listConversations();
    return Container(
      decoration: BoxDecoration(
        color: t.side,
        border: Border(right: BorderSide(color: t.border)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
              child: Row(
                children: [
                  const BrandMark(size: 26),
                  const SizedBox(width: 10),
                  Text(
                    'Mihenk',
                    style: TextStyle(color: t.text, fontSize: 16.5, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: OutlinedButton.icon(
                onPressed: () {
                  _newChat();
                  if (inDrawer) Navigator.of(context).pop();
                },
                icon: Icon(Icons.edit_outlined, size: 16, color: t.text),
                label: Text('Yeni sohbet', style: TextStyle(color: t.text, fontSize: 13.5)),
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  side: BorderSide(color: t.border),
                  backgroundColor: t.surface,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
              child: Text(
                'SOHBETLER',
                style: TextStyle(
                  color: t.faint,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.7,
                ),
              ),
            ),
            Expanded(
              child: (convs.isEmpty && _history.isEmpty)
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Text(
                        'Henüz sohbet yok.',
                        style: TextStyle(color: t.muted, fontSize: 12.5),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      children: [
                        for (final c in convs)
                          ListTile(
                            dense: true,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            title: Text(
                              c.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: t.text, fontSize: 13),
                            ),
                            subtitle: Text(
                              _modelLabel(c.model),
                              style: TextStyle(color: t.faint, fontSize: 11),
                            ),
                            onTap: () async {
                              if (inDrawer) Navigator.of(context).pop();
                              await _store.loadMessagesFromServer(widget.client, c.id);
                              if (!mounted) return;
                              final msgs = _store.listMessages(c.id);
                              final loaded = <_RenderedTurn>[];
                              for (var i = 0; i < msgs.length; i++) {
                                if (msgs[i].role == 'user') {
                                  final ans = (i + 1 < msgs.length && msgs[i + 1].role == 'assistant')
                                      ? msgs[++i].content
                                      : '';
                                  loaded.add(_RenderedTurn(prompt: msgs[i].role == 'user' ? msgs[i].content : msgs[i - 1].content, answer: ans));
                                }
                              }
                              setState(() {
                                _currentConvId = c.id;
                                _turns
                                  ..clear()
                                  ..addAll(loaded);
                              });
                            },
                          ),
                        if (convs.isEmpty)
                          for (final r in _history)
                            ListTile(
                              dense: true,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              title: Text(
                                r.prompt,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: t.text, fontSize: 13),
                              ),
                              subtitle: Text(
                                _modelLabel(r.model),
                                style: TextStyle(color: t.faint, fontSize: 11),
                              ),
                            ),
                      ],
                    ),
            ),
            Divider(height: 1, color: t.border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Column(
                children: [
                  ListTile(
                    dense: true,
                    leading: Icon(Icons.picture_as_pdf_outlined, size: 18, color: t.accent),
                    title: Text('Belge / PDF', style: TextStyle(color: t.text, fontSize: 13)),
                    onTap: () {
                      if (inDrawer) Navigator.of(context).pop();
                      _openToolSheet(
                        PdfWorkspaceView(
                          client: widget.client,
                          onAskAboutDocument: (docId, page) {
                            Navigator.of(context).pop();
                            _controller.text = 'Belge $docId (sayfa $page) hakkında özet çıkar.';
                          },
                        ),
                        title: 'Belge / PDF',
                      );
                    },
                  ),
                  ListTile(
                    dense: true,
                    leading: Icon(Icons.auto_awesome_outlined, size: 18, color: t.accent),
                    title: Text('Ebruli-Edit Stüdyo', style: TextStyle(color: t.text, fontSize: 13)),
                    onTap: () {
                      if (inDrawer) Navigator.of(context).pop();
                      _openToolSheet(
                        EbruliStudioView(client: widget.client),
                        title: 'Ebruli & Ebruli-Edit',
                      );
                    },
                  ),
                  ListTile(
                    dense: true,
                    leading: Icon(
                      widget.isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                      size: 18,
                      color: t.muted,
                    ),
                    title: Text(
                      widget.isDark ? 'Açık tema' : 'Koyu tema',
                      style: TextStyle(color: t.text, fontSize: 13),
                    ),
                    onTap: widget.onToggleTheme,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(MihenkTokens t, bool wide, bool isEmpty) {
    return SafeArea(
      bottom: false,
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            if (!wide)
              IconButton(
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                icon: Icon(Icons.menu, color: t.text),
                tooltip: 'Sohbetler',
              ),
            if (!isEmpty)
              Expanded(
                child: Text(
                  _turns.isNotEmpty ? _turns.first.prompt : _livePrompt,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.text, fontSize: 15, fontWeight: FontWeight.w500),
                ),
              )
            else
              const Spacer(),
            if (!isEmpty)
              IconButton(
                onPressed: _newChat,
                icon: Icon(Icons.edit_outlined, size: 20, color: t.text),
                tooltip: 'Yeni sohbet',
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyWelcome(MihenkTokens t, bool wide) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const BrandMark(size: 46),
              const SizedBox(height: 16),
              Text(
                _greeting(),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: t.text,
                  fontSize: wide ? 34 : 26,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.6,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 26),
              _buildComposer(t),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  for (final s in _suggestions)
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        if (s.$2.endsWith(':')) {
                          _controller.text = '${s.$2} ';
                          _controller.selection = TextSelection.fromPosition(
                            TextPosition(offset: _controller.text.length),
                          );
                        } else {
                          _submit(s.$2);
                        }
                      },
                      child: Container(
                        width: wide ? 340 : double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: t.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: t.border),
                        ),
                        child: Row(
                          children: [
                            Icon(s.$1, size: 18, color: t.accent),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                s.$2,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: t.text, fontSize: 13.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'Yapay zekâ hata yapabilir. Önemli bilgileri doğrulayın.',
                style: TextStyle(color: t.faint, fontSize: 11.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChatBody(MihenkTokens t) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          children: [
            for (final turn in _turns) ...[
              _buildUserBubble(t, turn.prompt),
              for (final ag in turn.subagents) SpecialistBadgeRow(agent: ag),
              if (turn.planSteps.isNotEmpty) LivePlanChecklistCard(steps: turn.planSteps),
              if (turn.imageDataUrl != null) _buildInlineImage(t, turn.imageDataUrl!),
              if (turn.artifacts.isNotEmpty) _buildArtifactsStrip(t, turn.artifacts),
              if (turn.answer.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: RichMessageView(text: turn.answer),
                ),
              FeedbackBar(
                runId: turn.runId,
                onSubmit: (rating, note) => widget.client.sendFeedback(
                  runId: turn.runId,
                  rating: rating,
                  note: note,
                ),
              ),
              const SizedBox(height: 20),
            ],
            if (_livePrompt.isNotEmpty) ...[
              _buildUserBubble(t, _livePrompt),
              for (final ag in _liveSubagents) SpecialistBadgeRow(agent: ag),
              if (_livePlanSteps.isNotEmpty) LivePlanChecklistCard(steps: _livePlanSteps),
              if (_activeLabel.isNotEmpty || _liveTrace.isNotEmpty) _buildLiveActivityFooter(t),
              if (_pendingConfirm != null)
                ConfirmGateCard(request: _pendingConfirm!, onDecision: _handleConfirm),
              if (_liveArtifacts.isNotEmpty) _buildArtifactsStrip(t, _liveArtifacts),
              if (_answerBuffer.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: RichMessageView(text: _answerBuffer),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildUserBubble(MihenkTokens t, String text) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        constraints: const BoxConstraints(maxWidth: 560),
        decoration: BoxDecoration(
          color: t.userBubble,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: t.border),
        ),
        child: SelectableText(
          text,
          style: TextStyle(color: t.userText, fontSize: 14.5, height: 1.45),
        ),
      ),
    );
  }

  Widget _buildInlineImage(MihenkTokens t, String dataUrl) {
    Widget img;
    if (dataUrl.startsWith('http')) {
      img = Image.network(dataUrl, fit: BoxFit.contain);
    } else {
      try {
        final clean = dataUrl.contains(',') ? dataUrl.split(',').last : dataUrl;
        img = Image.memory(base64Decode(clean), fit: BoxFit.contain);
      } catch (_) {
        return const SizedBox.shrink();
      }
    }
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      constraints: const BoxConstraints(maxHeight: 420),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: img,
    );
  }

  Widget _buildLiveActivityFooter(MihenkTokens t) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => setState(() => _traceExpanded = !_traceExpanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  if (_busy) ...[
                    const _PulsingDotsIndicator(),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      _activeLabel.isEmpty ? 'Araç izleri' : _activeLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.muted, fontSize: 13),
                    ),
                  ),
                  if (_elapsedSec > 0)
                    Text('${_elapsedSec}s', style: TextStyle(color: t.faint, fontSize: 12)),
                  Icon(
                    _traceExpanded ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                    color: t.muted,
                  ),
                ],
              ),
            ),
          ),
          if (_traceExpanded && (_thinkingBuffer.isNotEmpty || _liveTrace.isNotEmpty))
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_thinkingBuffer.isNotEmpty) ...[
                    SelectableText(
                      _thinkingBuffer,
                      style: TextStyle(color: t.muted, fontSize: 12.5, height: 1.4),
                    ),
                    Divider(color: t.border, height: 16),
                  ],
                  for (final step in _liveTrace)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            step.ok == false
                                ? Icons.error_outline
                                : step.ok == true
                                    ? Icons.check_circle_outline
                                    : Icons.terminal,
                            size: 15,
                            color: step.ok == false ? t.danger : (step.ok == true ? t.ok : t.muted),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${step.title}: ${step.detail}',
                              style: TextStyle(color: t.muted, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildArtifactsStrip(MihenkTokens t, List<ArtifactEvent> artifacts) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: artifacts.map((art) {
          if (art.kind == 'image' && art.url != null && art.url!.startsWith('http')) {
            return Container(
              width: 240,
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Image.network(art.url!, height: 150, width: 240, fit: BoxFit.cover),
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(art.title, style: TextStyle(color: t.text, fontSize: 12.5)),
                  ),
                ],
              ),
            );
          }
          return Chip(
            backgroundColor: t.surface2,
            side: BorderSide(color: t.border),
            avatar: Icon(Icons.description_outlined, size: 17, color: t.accent),
            label: Text('${art.title} (${art.kind})', style: TextStyle(color: t.text)),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildComposer(MihenkTokens t) {
    final hasText = _controller.text.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 8),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: t.border),
        boxShadow: [
          if (!t.dark)
            const BoxShadow(
              color: Color(0x0A111214),
              blurRadius: 18,
              offset: Offset(0, 6),
            ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _controller,
            minLines: 1,
            maxLines: 5,
            onSubmitted: (_) => _submit(),
            style: TextStyle(color: t.text, fontSize: 15),
            decoration: InputDecoration(
              border: InputBorder.none,
              isDense: true,
              hintText: _ebruliMode ? 'Ne çizelim? Türkçe tarif edin...' : 'Mihenk’e sorun...',
              hintStyle: TextStyle(color: t.faint, fontSize: 15),
              contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            ),
          ),
          if (_ebruliMode)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Row(
                children: [
                  for (final b in ['kare', 'yatay', 'dikey'])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(b, style: const TextStyle(fontSize: 11.5)),
                        selected: _bicim == b,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _bicim = b),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Row(
            children: [
              PopupMenuButton<String>(
                tooltip: 'Ekle',
                icon: Icon(Icons.add, color: t.text, size: 22),
                color: t.surface,
                onSelected: (v) {
                  if (v == 'pdf') {
                    _openToolSheet(
                      PdfWorkspaceView(
                        client: widget.client,
                        onAskAboutDocument: (docId, page) {
                          Navigator.of(context).pop();
                          _controller.text = 'Belge $docId (sayfa $page) hakkında özet çıkar.';
                        },
                      ),
                      title: 'Belge / PDF',
                    );
                  } else if (v == 'edit') {
                    _openToolSheet(EbruliStudioView(client: widget.client), title: 'Ebruli & Ebruli-Edit');
                  } else if (v == 'voice') {
                    _openToolSheet(
                      VoiceModePanel(
                        client: widget.client,
                        onSendToAgent: (spoken) {
                          Navigator.of(context).pop();
                          _controller.text = spoken;
                        },
                      ),
                      title: 'Sesli Sohbet',
                    );
                  } else if (v == 'mode') {
                    setState(() => _mode = _mode == 'confirm' ? 'turbo' : 'confirm');
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'pdf', child: Text('Belge / PDF Ekle')),
                  const PopupMenuItem(value: 'edit', child: Text('Ebruli-Edit Stüdyo')),
                  const PopupMenuItem(value: 'voice', child: Text('Sesli Sohbet')),
                  PopupMenuItem(
                    value: 'mode',
                    child: Text(_mode == 'confirm' ? 'Kip: Onaylı (Turboya geç)' : 'Kip: Turbo (Onaylıya geç)'),
                  ),
                ],
              ),
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => setState(() => _ebruliMode = !_ebruliMode),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _ebruliMode ? t.accentSoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: _ebruliMode ? t.accent : t.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_awesome, size: 14, color: _ebruliMode ? t.accent : t.muted),
                      const SizedBox(width: 4),
                      Text(
                        'Ebruli',
                        style: TextStyle(
                          color: _ebruliMode ? t.accent : t.muted,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _model,
                  dropdownColor: t.surface,
                  style: TextStyle(color: t.muted, fontSize: 12.5, fontWeight: FontWeight.w500),
                  items: _models
                      .map((m) => DropdownMenuItem(value: m.$1, child: Text(m.$2)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _model = v);
                  },
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                onPressed: _busy
                    ? null
                    : hasText
                        ? _submit
                        : () => _openToolSheet(
                              VoiceModePanel(
                                client: widget.client,
                                onSendToAgent: (spoken) {
                                  Navigator.of(context).pop();
                                  _controller.text = spoken;
                                },
                              ),
                              title: 'Sesli Sohbet',
                            ),
                style: IconButton.styleFrom(
                  backgroundColor: t.accent,
                  foregroundColor: t.accentText,
                  minimumSize: const Size(38, 38),
                ),
                icon: _busy
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: t.accentText),
                      )
                    : Icon(hasText ? Icons.arrow_upward : Icons.mic_none, size: 19),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
