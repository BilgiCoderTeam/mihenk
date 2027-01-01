import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../contract/events.dart';
import '../services/local_store.dart';
import '../services/mihenk_client.dart';
import 'ebruli_studio_view.dart';
import 'feedback_bar.dart';
import 'pdf_viewer_sheet.dart';
import 'rich_message_view.dart';
import 'voice_panel.dart';

class MihenkPalette {
  static const canvas = Color(0xFF111215);
  static const rail = Color(0xFF0D0E11);
  static const surface = Color(0xFF17191E);
  static const surfaceHigh = Color(0xFF1E2128);
  static const border = Color(0xFF282C36);
  static const textPrimary = Color(0xFFF0F2F6);
  static const textMuted = Color(0xFF8C93A3);
  static const accent = Color(0xFF6FA8FF);
  static const gold = Color(0xFFE6B84C);
  static const green = Color(0xFF56C288);
  static const red = Color(0xFFEF6B6B);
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

/// Uzman alt-ajan satırı: `Başlatıldı · Görsel Tasarımcı  [Ebruli]`
class SpecialistBadgeRow extends StatelessWidget {
  final ActiveSubagent agent;
  const SpecialistBadgeRow({super.key, required this.agent});

  @override
  Widget build(BuildContext context) {
    final badgeColor = agent.badge.toLowerCase().contains('ebruli')
        ? MihenkPalette.gold
        : MihenkPalette.accent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [
          Text(
            agent.finished ? 'Tamamlandı' : 'Başlatıldı',
            style: const TextStyle(
              color: MihenkPalette.textMuted,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          Icon(
            agent.badge.toLowerCase().contains('ebruli')
                ? Icons.auto_awesome
                : Icons.hub_outlined,
            size: 16,
            color: badgeColor,
          ),
          Text(
            agent.role,
            style: const TextStyle(
              color: MihenkPalette.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: badgeColor.withValues(alpha: 0.75)),
            ),
            child: Text(
              agent.badge,
              style: TextStyle(
                color: badgeColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
          ),
          if (agent.durationMs != null)
            Text(
              '${(agent.durationMs! / 1000).toStringAsFixed(1)}s',
              style: const TextStyle(color: MihenkPalette.textMuted, fontSize: 12),
            ),
        ],
      ),
    );
  }
}

/// 2x2 çalışan nokta göstergesi (aktif adım için).
class _PulsingDotsIndicator extends StatefulWidget {
  const _PulsingDotsIndicator();

  @override
  State<_PulsingDotsIndicator> createState() => _PulsingDotsIndicatorState();
}

class _PulsingDotsIndicatorState extends State<_PulsingDotsIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.35, end: 1.0).animate(_anim),
      child: SizedBox(
        width: 16,
        height: 16,
        child: Wrap(
          spacing: 3,
          runSpacing: 3,
          alignment: WrapAlignment.center,
          runAlignment: WrapAlignment.center,
          children: List.generate(
            4,
            (_) => Container(
              width: 4.5,
              height: 4.5,
              decoration: const BoxDecoration(
                color: MihenkPalette.accent,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Canlı adım kontrol listesi kartı (tamamlandı / sürüyor / bekliyor / hatalı).
class LivePlanChecklistCard extends StatelessWidget {
  final List<PlanStepItem> steps;
  const LivePlanChecklistCard({super.key, required this.steps});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: MihenkPalette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: MihenkPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int i = 0; i < steps.length; i++) ...[
            if (i > 0) const SizedBox(height: 11),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _buildIcon(steps[i].status),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    steps[i].title,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      fontWeight: steps[i].status == 'in_progress'
                          ? FontWeight.w700
                          : FontWeight.w400,
                      color: switch (steps[i].status) {
                        'in_progress' => MihenkPalette.textPrimary,
                        'done' => const Color(0xFFC5CBD6),
                        'failed' => MihenkPalette.red,
                        _ => MihenkPalette.textMuted,
                      },
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildIcon(String status) {
    return switch (status) {
      'done' => const Icon(
          Icons.check_circle_outline,
          size: 18,
          color: Color(0xFFA7B1C2),
        ),
      'in_progress' => const _PulsingDotsIndicator(),
      'failed' => const Icon(
          Icons.error_outline,
          size: 18,
          color: MihenkPalette.red,
        ),
      _ => const Icon(
          Icons.radio_button_unchecked,
          size: 18,
          color: Color(0xFF59606F),
        ),
    };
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
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: MihenkPalette.surfaceHigh,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: MihenkPalette.gold.withValues(alpha: 0.65)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_user_outlined, color: MihenkPalette.gold, size: 19),
              const SizedBox(width: 8),
              Text(
                'Onay Gerekli: ${request.tool}',
                style: const TextStyle(
                  color: MihenkPalette.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            request.reason,
            style: const TextStyle(color: MihenkPalette.textMuted, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: MihenkPalette.canvas,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: MihenkPalette.border),
            ),
            child: SelectableText(
              const JsonEncoder.withIndent('  ').convert(request.arguments),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                color: MihenkPalette.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton(
                onPressed: () => onDecision(false),
                child: const Text('Reddet'),
              ),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: () => onDecision(true),
                child: const Text('Onayla ve Çalıştır'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class AgentWorkspacePage extends StatefulWidget {
  final MihenkClient client;
  const AgentWorkspacePage({super.key, required this.client});

  @override
  State<AgentWorkspacePage> createState() => _AgentWorkspacePageState();
}

class _AgentWorkspacePageState extends State<AgentWorkspacePage> {
  final _controller = TextEditingController();
  final List<AgentStepEntry> _trace = [];
  final List<PlanStepItem> _planSteps = [];
  final List<ActiveSubagent> _subagents = [];
  final List<ArtifactEvent> _artifacts = [];
  final LocalConversationStore _store = LocalConversationStore();
  List<RunSummary> _history = const [];
  String _tab = 'agent'; // agent | studio | pdf | voice
  String _currentRunId = '';
  String _currentConvId = '';

  ConfirmRequiredEvent? _pendingConfirm;
  String _lastPrompt = '';
  String _activeLabel = '';
  String _thinkingBuffer = '';
  String _answerBuffer = '';
  String _model = 'magibu-melez';
  String _mode = 'confirm'; // confirm | turbo
  bool _traceExpanded = false;
  bool _busy = false;
  int _toolCount = 0;
  int _elapsedSec = 0;
  Timer? _clock;

  static const _models = [
    ('magibu-melez', 'Magibu Melez'),
    ('kivilcim', 'Kıvılcım'),
    ('ersa', 'Ersa'),
  ];

  @override
  void initState() {
    super.initState();
    _loadMetadata();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadMetadata() async {
    try {
      final tools = await widget.client.fetchTools();
      final runs = await widget.client.fetchRuns();
      await _store.syncFromServer(widget.client);
      if (mounted) {
        setState(() {
          _toolCount = tools.length;
          _history = runs;
        });
      }
    } catch (_) {}
  }

  void _startClock() {
    _clock?.cancel();
    _elapsedSec = 0;
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _busy) {
        setState(() => _elapsedSec += 1);
      }
    });
  }

  String _formatElapsed(int sec) {
    if (sec < 60) return '${sec}s';
    final m = sec ~/ 60;
    final s = sec % 60;
    return '${m}d ${s}s';
  }

  Future<void> _submit() async {
    final text = _controller.text.trim();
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
    setState(() {
      _busy = true;
      _currentRunId = '';
      _lastPrompt = text;
      _activeLabel = 'Görev planlanıyor...';
      _planSteps.clear();
      _subagents.clear();
      _trace.clear();
      _artifacts.clear();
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
            case ThinkingEvent():
              _thinkingBuffer += ev.text;
            case PlanUpdateEvent():
              _planSteps
                ..clear()
                ..addAll(ev.steps);
              if (ev.activeLabel != null && ev.activeLabel!.isNotEmpty) {
                _activeLabel = ev.activeLabel!;
              }
            case PlanEvent():
              _activeLabel = ev.summary;
              _trace.add(AgentStepEntry(kind: 'plan', title: 'Adım ${ev.step}', detail: ev.summary));
            case SubagentStartEvent():
              _subagents.add(ActiveSubagent(
                agentId: ev.agentId,
                role: ev.role,
                badge: ev.badge,
                detail: ev.detail,
              ));
              _activeLabel = '${ev.badge}: ${ev.detail ?? ev.role}';
            case SubagentEndEvent():
              final idx = _subagents.indexWhere((a) => a.agentId == ev.agentId);
              if (idx >= 0) {
                final prev = _subagents[idx];
                _subagents[idx] = ActiveSubagent(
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
              _trace.add(AgentStepEntry(
                kind: 'tool',
                title: 'Araç: ${ev.name}',
                detail: jsonEncode(ev.arguments),
              ));
            case ConfirmRequiredEvent():
              _pendingConfirm = ev;
              _activeLabel = '${ev.tool} için onay bekleniyor';
            case ToolResultEvent():
              _trace.add(AgentStepEntry(
                kind: 'result',
                title: '${ev.name} (${ev.durationMs} ms)',
                detail: ev.summary,
                ok: ev.ok,
              ));
            case VerifyEvent():
              _trace.add(AgentStepEntry(
                kind: 'verify',
                title: ev.passed ? 'Melez Vision Doğrulaması Geçti' : 'Doğrulama Uyarısı',
                detail: ev.notes,
                ok: ev.passed,
              ));
            case ArtifactEvent():
              _artifacts.add(ev);
            case TokenEvent():
              _answerBuffer += ev.text;
            case ErrorEvent():
              _trace.add(AgentStepEntry(
                kind: 'error',
                title: 'Hata (${ev.code})',
                detail: ev.message,
                ok: false,
              ));
            case DoneEvent():
              _activeLabel = 'Tamamlandı (${ev.steps} adım)';
            case StartEvent():
              _currentRunId = ev.runId;
              break;
          }
        });
      }
    } finally {
      _clock?.cancel();
      if (_answerBuffer.isNotEmpty && _currentConvId.isNotEmpty) {
        final answer = _answerBuffer;
        _store.appendMessage(ChatMessageItem(
          conversationId: _currentConvId,
          role: 'assistant',
          content: answer,
          meta: {'runId': _currentRunId},
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ));
        unawaited(widget.client.appendMessage(
          convId: _currentConvId,
          role: 'assistant',
          content: answer,
          meta: {'runId': _currentRunId},
        ));
      }
      if (mounted) setState(() => _busy = false);
      _loadMetadata();
    }
  }

  Future<void> _handleConfirm(bool approved) async {
    final req = _pendingConfirm;
    if (req == null) return;
    setState(() => _pendingConfirm = null);
    await widget.client.sendConfirm(confirmId: req.confirmId, approved: approved);
  }

  void _resetSession() {
    if (_busy) return;
    setState(() {
      _tab = 'agent';
      _currentConvId = '';
      _currentRunId = '';
      _lastPrompt = '';
      _activeLabel = '';
      _planSteps.clear();
      _subagents.clear();
      _trace.clear();
      _artifacts.clear();
      _pendingConfirm = null;
      _thinkingBuffer = '';
      _answerBuffer = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 860;
    return Scaffold(
      backgroundColor: MihenkPalette.canvas,
      body: Row(
        children: [
          if (wide) _buildSidebar(),
          Expanded(
            child: Column(
              children: [
                _buildTopBar(),
                Expanded(
                  child: switch (_tab) {
                    'studio' => EbruliStudioView(client: widget.client),
                    'pdf' => PdfWorkspaceView(
                        client: widget.client,
                        onAskAboutDocument: (docId, page) {
                          setState(() {
                            _tab = 'agent';
                            _controller.text = 'Belge $docId (sayfa $page) hakkında özet çıkar.';
                          });
                        },
                      ),
                    'voice' => VoiceModePanel(
                        client: widget.client,
                        onSendToAgent: (spoken) {
                          setState(() {
                            _tab = 'agent';
                            _controller.text = spoken;
                          });
                        },
                      ),
                    _ => Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 820),
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                            children: [
                              if (_lastPrompt.isEmpty) _buildEmptyWelcome(),
                              if (_lastPrompt.isNotEmpty) _buildUserBubble(_lastPrompt),
                              for (final ag in _subagents) SpecialistBadgeRow(agent: ag),
                              if (_planSteps.isNotEmpty) LivePlanChecklistCard(steps: _planSteps),
                              if (_activeLabel.isNotEmpty || _trace.isNotEmpty) _buildLiveActivityFooter(),
                              if (_pendingConfirm != null)
                                ConfirmGateCard(request: _pendingConfirm!, onDecision: _handleConfirm),
                              if (_artifacts.isNotEmpty) _buildArtifactsStrip(),
                              if (_answerBuffer.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 16),
                                  child: RichMessageView(text: _answerBuffer),
                                ),
                              if (!_busy && _answerBuffer.isNotEmpty)
                                FeedbackBar(
                                  runId: _currentRunId,
                                  onSubmit: (rating, note) => widget.client.sendFeedback(
                                    runId: _currentRunId,
                                    rating: rating,
                                    note: note,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  },
                ),
                if (_tab == 'agent') _buildComposer(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar() {
    return Container(
      width: 228,
      decoration: const BoxDecoration(
        color: MihenkPalette.rail,
        border: Border(right: BorderSide(color: MihenkPalette.border)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
              child: OutlinedButton.icon(
                onPressed: _resetSession,
                icon: const Icon(Icons.add, size: 17),
                label: const Text('Yeni Görev'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: MihenkPalette.textPrimary,
                  side: const BorderSide(color: MihenkPalette.border),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: Text(
                'SON GÖREVLER',
                style: TextStyle(
                  color: MihenkPalette.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.7,
                ),
              ),
            ),
            Expanded(
              child: _history.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Text(
                        'Henüz kayıtlı görev yok.',
                        style: TextStyle(color: MihenkPalette.textMuted, fontSize: 12.5),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _history.length,
                      itemBuilder: (_, i) {
                        final run = _history[i];
                        return ListTile(
                          dense: true,
                          title: Text(
                            run.prompt,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: MihenkPalette.textPrimary, fontSize: 13),
                          ),
                          subtitle: Text(
                            '${run.model} · ${run.steps} adım',
                            style: const TextStyle(color: MihenkPalette.textMuted, fontSize: 11),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: const BoxDecoration(
        color: MihenkPalette.canvas,
        border: Border(bottom: BorderSide(color: MihenkPalette.border)),
      ),
      child: Row(
        children: [
          const Text(
            'Mihenk',
            style: TextStyle(
              color: MihenkPalette.textPrimary,
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: MihenkPalette.surfaceHigh,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: MihenkPalette.border),
            ),
            child: const Text(
              'Agentic OS',
              style: TextStyle(color: MihenkPalette.textMuted, fontSize: 11.5),
            ),
          ),
          const SizedBox(width: 16),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'agent', label: Text('Agentic OS', style: TextStyle(fontSize: 12))),
              ButtonSegment(value: 'studio', label: Text('Ebruli Stüdyo', style: TextStyle(fontSize: 12))),
              ButtonSegment(value: 'pdf', label: Text('Belge / PDF', style: TextStyle(fontSize: 12))),
              ButtonSegment(value: 'voice', label: Text('Ses', style: TextStyle(fontSize: 12))),
            ],
            selected: {_tab},
            onSelectionChanged: (sel) => setState(() => _tab = sel.first),
          ),
          const Spacer(),
          if (_toolCount > 0)
            Text(
              '$_toolCount aktif araç',
              style: const TextStyle(color: MihenkPalette.textMuted, fontSize: 12),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyWelcome() {
    return Padding(
      padding: const EdgeInsets.only(top: 64, bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Text(
            'Mihenk Agentic OS hazır.',
            style: TextStyle(
              color: MihenkPalette.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Karmaşık görevlerde plan çıkarır, Ebruli ile görsel üretir, Melez Vision ile denetler ve belge/MCP araçlarını tek akışta yürütür.',
            style: TextStyle(color: MihenkPalette.textMuted, fontSize: 14, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildUserBubble(String text) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 18),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        constraints: const BoxConstraints(maxWidth: 580),
        decoration: BoxDecoration(
          color: MihenkPalette.surfaceHigh,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: MihenkPalette.border),
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: MihenkPalette.textPrimary,
            fontSize: 14.5,
            height: 1.45,
          ),
        ),
      ),
    );
  }

  Widget _buildLiveActivityFooter() {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _traceExpanded = !_traceExpanded),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      _activeLabel.isEmpty ? 'İşlem detayları' : _activeLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: MihenkPalette.textMuted,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (_elapsedSec > 0)
                    Text(
                      _formatElapsed(_elapsedSec),
                      style: const TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: 13,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  const SizedBox(width: 4),
                  Icon(
                    _traceExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                    size: 18,
                    color: MihenkPalette.textMuted,
                  ),
                ],
              ),
            ),
          ),
          if (_traceExpanded)
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: MihenkPalette.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: MihenkPalette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_thinkingBuffer.isNotEmpty) ...[
                    const Text(
                      'Düşünme Akışı',
                      style: TextStyle(color: MihenkPalette.accent, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      _thinkingBuffer,
                      style: const TextStyle(color: MihenkPalette.textMuted, fontSize: 12.5, height: 1.4),
                    ),
                    const Divider(color: MihenkPalette.border, height: 18),
                  ],
                  for (final step in _trace)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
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
                            color: step.ok == false
                                ? MihenkPalette.red
                                : step.ok == true
                                    ? MihenkPalette.green
                                    : MihenkPalette.accent,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  step.title,
                                  style: const TextStyle(
                                    color: MihenkPalette.textPrimary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  step.detail,
                                  style: const TextStyle(color: MihenkPalette.textMuted, fontSize: 12),
                                ),
                              ],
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

  Widget _buildArtifactsStrip() {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: _artifacts.map((art) {
          if (art.kind == 'image' && art.url != null && art.url!.startsWith('http')) {
            return Container(
              width: 240,
              decoration: BoxDecoration(
                color: MihenkPalette.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: MihenkPalette.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Image.network(art.url!, height: 150, width: 240, fit: BoxFit.cover),
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      art.title,
                      style: const TextStyle(color: MihenkPalette.textPrimary, fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            );
          }
          return Chip(
            backgroundColor: MihenkPalette.surfaceHigh,
            side: const BorderSide(color: MihenkPalette.border),
            avatar: const Icon(Icons.description_outlined, size: 17, color: MihenkPalette.gold),
            label: Text('${art.title} (${art.kind})'),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildComposer() {
    final modelLabel = _models.firstWhere((m) => m.$1 == _model, orElse: () => _models.first).$2;
    return SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            padding: const EdgeInsets.fromLTRB(14, 10, 12, 8),
            decoration: BoxDecoration(
              color: MihenkPalette.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: MihenkPalette.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _controller,
                  maxLines: 4,
                  minLines: 1,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _submit(),
                  style: const TextStyle(color: MihenkPalette.textPrimary, fontSize: 14.5),
                  decoration: const InputDecoration(
                    hintText: 'İstediğinizi sorun, araç için @, işlemler için /',
                    hintStyle: TextStyle(color: MihenkPalette.textMuted),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 6),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Görsel veya belge ekle',
                      onPressed: _busy ? null : () {},
                      icon: const Icon(Icons.add, size: 19, color: MihenkPalette.textMuted),
                      visualDensity: VisualDensity.compact,
                    ),
                    PopupMenuButton<String>(
                      initialValue: _model,
                      onSelected: (v) => setState(() => _model = v),
                      color: MihenkPalette.surfaceHigh,
                      itemBuilder: (_) => _models
                          .map((m) => PopupMenuItem<String>(value: m.$1, child: Text(m.$2)))
                          .toList(),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.auto_awesome, size: 15, color: MihenkPalette.accent),
                            const SizedBox(width: 6),
                            Text(
                              modelLabel,
                              style: const TextStyle(
                                color: MihenkPalette.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(width: 3),
                            const Icon(Icons.keyboard_arrow_down, size: 16, color: MihenkPalette.textMuted),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => setState(() => _mode = _mode == 'turbo' ? 'confirm' : 'turbo'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.shield_outlined,
                              size: 15,
                              color: _mode == 'turbo' ? MihenkPalette.gold : MihenkPalette.textMuted,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _mode == 'turbo' ? 'Turbo' : 'Onaylı',
                              style: TextStyle(
                                color: _mode == 'turbo' ? MihenkPalette.gold : MihenkPalette.textMuted,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Kulak sesli giriş',
                      onPressed: _busy ? null : () {},
                      icon: const Icon(Icons.mic_none, size: 19, color: MihenkPalette.textMuted),
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 2),
                    IconButton.filled(
                      tooltip: 'Çalıştır',
                      onPressed: _busy ? null : _submit,
                      style: IconButton.styleFrom(
                        backgroundColor: MihenkPalette.accent,
                        foregroundColor: MihenkPalette.canvas,
                        minimumSize: const Size(34, 34),
                      ),
                      icon: _busy
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(strokeWidth: 2, color: MihenkPalette.canvas),
                            )
                          : const Icon(Icons.arrow_upward, size: 18),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
