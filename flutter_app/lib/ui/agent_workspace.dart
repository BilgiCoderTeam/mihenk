import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../contract/events.dart';
import '../services/file_picker_bridge.dart';
import '../services/local_store.dart';
import '../services/mihenk_client.dart';
import '../theme/mihenk_theme.dart';
import 'brand_mark.dart';
import 'ebruli_effects.dart';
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
            agent.badge.toLowerCase().contains('ebruli')
                ? Icons.auto_awesome
                : agent.badge.toLowerCase() == 'web'
                    ? Icons.public
                    : Icons.hub_outlined,
            size: 16,
            color: t.accent,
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
              border: Border.all(color: t.accent.withValues(alpha: 0.45)),
            ),
            child: Text(
              agent.badge,
              style: TextStyle(color: t.accent, fontSize: 12, fontWeight: FontWeight.w600),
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
              style: TextStyle(color: t.text, fontFamily: MihenkFonts.mono, fontSize: 12),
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
  final bool isEbruli;
  final List<AttachedDocument> attachedDocs;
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
    this.isEbruli = false,
    this.attachedDocs = const [],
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
  final _composerKey = GlobalKey();
  final _ebruliBtnKey = GlobalKey();
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _focusNode = FocusNode();
  final _store = LocalConversationStore();

  final List<_RenderedTurn> _turns = [];
  final List<AttachedDocument> _attachedDocs = [];
  final List<AttachedDocument> _liveAttachedDocs = [];
  final List<AgentStepEntry> _liveTrace = [];
  final List<PlanStepItem> _livePlanSteps = [];
  final List<ActiveSubagent> _liveSubagents = [];
  final List<ArtifactEvent> _liveArtifacts = [];
  List<RunSummary> _history = const [];

  ConfirmRequiredEvent? _pendingConfirm;
  Offset _ebruliOrigin = const Offset(92, 76);
  String _livePrompt = '';
  String _activeLabel = '';
  String _thinkingBuffer = '';
  String _answerBuffer = '';
  String _currentRunId = '';
  String _currentConvId = '';
  String _model = 'magibu-melez';
  String _mode = 'confirm'; // confirm | turbo
  String _bicim = 'kare';
  String? _docNotice;
  bool _docNoticeError = false;
  bool _uploadingDoc = false;
  bool _sidebarOpen = true;
  bool _webSearch = true;
  bool _ebruliMode = false;
  bool _traceExpanded = false;
  bool _focused = false;
  bool _busy = false;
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
    _controller.addListener(() {
      if (mounted) setState(() {});
    });
    _focusNode.addListener(() {
      if (mounted) setState(() => _focused = _focusNode.hasFocus);
    });
    _loadMetadata();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _controller.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final max = _scrollController.position.maxScrollExtent;
      _scrollController.animateTo(
        max,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _pickAndAttachDocument() async {
    if (_uploadingDoc) return;
    if (!supportsNativeFilePicker) {
      _openPdfSheet();
      return;
    }
    final picked = await pickDocumentFile();
    if (picked == null || !mounted) return;
    setState(() {
      _uploadingDoc = true;
      _docNoticeError = false;
      _docNotice = '${picked.name} yükleniyor…';
    });
    final res = await widget.client.uploadPdfBytes(bytes: picked.bytes, filename: picked.name);
    if (!mounted) return;
    setState(() {
      _uploadingDoc = false;
      if (res.ok && res.docId.isNotEmpty) {
        final doc = AttachedDocument(
          docId: res.docId,
          filename: res.filename.isNotEmpty ? res.filename : picked.name,
          pageCount: res.pageCount > 0 ? res.pageCount : 1,
        );
        if (!_attachedDocs.any((d) => d.docId == doc.docId)) {
          _attachedDocs.add(doc);
        }
        _docNotice = null;
        _docNoticeError = false;
      } else {
        _docNotice = res.error ?? 'Belge yüklenemedi.';
        _docNoticeError = true;
      }
    });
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

  void _toggleEbruli() {
    final compBox = _composerKey.currentContext?.findRenderObject() as RenderBox?;
    final btnBox = _ebruliBtnKey.currentContext?.findRenderObject() as RenderBox?;
    if (compBox != null && btnBox != null && compBox.hasSize && btnBox.hasSize) {
      final btnGlobal = btnBox.localToGlobal(Offset(btnBox.size.width / 2, btnBox.size.height / 2));
      final local = compBox.globalToLocal(btnGlobal);
      _ebruliOrigin = local;
    }
    setState(() => _ebruliMode = !_ebruliMode);
  }

  Future<void> _loadMetadata() async {
    try {
      final runs = await widget.client.fetchRuns();
      await _store.syncFromServer(widget.client);
      if (mounted) setState(() => _history = runs);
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

    final docsForTurn = List<AttachedDocument>.of(_attachedDocs);
    final attachmentIds = docsForTurn.map((d) => d.docId).toList();

    setState(() {
      _busy = true;
      _livePrompt = text;
      _liveAttachedDocs
        ..clear()
        ..addAll(docsForTurn);
      _attachedDocs.clear();
      _docNotice = null;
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
    _scrollToBottom();

    final historyPayload = _turns
        .where((t) => !t.isEbruli && t.answer.isNotEmpty)
        .map((t) => {'prompt': t.prompt, 'response': t.answer})
        .toList();

    try {
      await for (final ev in widget.client.streamRun(
        text: text,
        model: _model,
        agentic: true,
        mode: _mode,
        attachments: attachmentIds,
        history: historyPayload,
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
      var recovered = false;
      if (_currentRunId.isNotEmpty) {
        for (var attempt = 0; attempt < 8; attempt++) {
          if (!mounted) break;
          final detail = await widget.client.fetchRunDetail(_currentRunId);
          if (detail != null && detail.response.isNotEmpty && detail.status != 'running') {
            _answerBuffer = detail.response;
            recovered = true;
            break;
          }
          await Future<void>.delayed(const Duration(seconds: 2));
        }
      }
      if (!recovered && mounted && _answerBuffer.isEmpty) {
        _answerBuffer = 'Bağlantı kesildi: $e';
      }
    } finally {
      _clock?.cancel();
      if (mounted) {
        final turn = _RenderedTurn(
          prompt: _livePrompt,
          answer: _answerBuffer,
          runId: _currentRunId,
          attachedDocs: List.of(_liveAttachedDocs),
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
          _liveAttachedDocs.clear();
        });
        _scrollToBottom();
        _loadMetadata();
      }
    }
  }

  Future<void> _submitEbruli(String prompt) async {
    setState(() {
      _busy = true;
      _livePrompt = prompt;
      _activeLabel = 'Ebruli çiziyor…';
    });
    _startClock();
    try {
      final res = await widget.client.directEbruli(istek: prompt, bicim: _bicim);
      if (!mounted) return;
      final answer = res.ok
          ? (res.caption?.isNotEmpty == true ? res.caption! : '')
          : (res.error ?? 'Görsel üretilemedi.');
      setState(() {
        _turns.add(_RenderedTurn(
          prompt: prompt,
          answer: answer,
          imageDataUrl: res.imageDataUrl,
          isEbruli: true,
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
      _liveAttachedDocs.clear();
      _attachedDocs.clear();
      _docNotice = null;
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

  void _openVoiceSheet() {
    _openToolSheet(
      VoiceModePanel(
        client: widget.client,
        onSendToAgent: (spoken) {
          Navigator.of(context).pop();
          _controller.text = spoken;
        },
      ),
      title: 'Sesli sohbet',
    );
  }

  void _openPdfSheet([AttachedDocument? initialDoc]) {
    _openToolSheet(
      PdfWorkspaceView(
        client: widget.client,
        initialDoc: initialDoc,
        onDocumentReady: (doc) {
          if (!mounted) return;
          setState(() {
            if (!_attachedDocs.any((d) => d.docId == doc.docId)) {
              _attachedDocs.add(doc);
            }
          });
        },
        onAskAboutDocument: (docId, page) {
          Navigator.of(context).pop();
          if (!_attachedDocs.any((d) => d.docId == docId)) {
            setState(() {
              _attachedDocs.add(AttachedDocument(docId: docId, filename: 'Belge ($docId)', pageCount: page));
            });
          }
          if (_controller.text.trim().isEmpty) {
            _controller.text = 'Bu belgeyi özetle ve önemli noktaları çıkar.';
          }
          _focusNode.requestFocus();
        },
      ),
      title: 'Belge / PDF',
    );
  }

  void _openEditSheet() {
    _openToolSheet(EbruliStudioView(client: widget.client), title: 'Ebruli-Edit Stüdyo');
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
          if (wide)
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: _sidebarOpen ? 256 : 0,
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.centerLeft,
                  minWidth: 256,
                  maxWidth: 256,
                  child: _buildSidebar(t),
                ),
              ),
            ),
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
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 768),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildComposer(t, wide),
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

  Widget _buildSidebarToggleIcon(MihenkTokens t) {
    return Container(
      width: 17,
      height: 14,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3.5),
        border: Border.all(color: t.muted, width: 1.5),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          width: 1.5,
          margin: const EdgeInsets.only(left: 3.6),
          color: t.muted,
        ),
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
                    style: TextStyle(color: t.text, fontSize: 16.5, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  _newChat();
                  if (inDrawer) Navigator.of(context).pop();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: t.border),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.edit_outlined, size: 16, color: t.text),
                      const SizedBox(width: 8),
                      Text('Yeni sohbet', style: TextStyle(color: t.text, fontSize: 13.5, fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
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
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      child: Text(
                        'Henüz sohbet yok.',
                        style: TextStyle(color: t.muted, fontSize: 12.5),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      children: [
                        for (final c in convs)
                          Container(
                            margin: const EdgeInsets.only(bottom: 2),
                            decoration: BoxDecoration(
                              color: c.id == _currentConvId ? t.surface : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              border: c.id == _currentConvId ? Border.all(color: t.border) : null,
                            ),
                            child: ListTile(
                              dense: true,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              title: Text(
                                c.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: t.text,
                                  fontSize: 13,
                                  fontWeight: c.id == _currentConvId ? FontWeight.w600 : FontWeight.w400,
                                ),
                              ),
                              subtitle: Text(_modelLabel(c.model), style: TextStyle(color: t.faint, fontSize: 11)),
                              onTap: () async {
                                if (inDrawer) Navigator.of(context).pop();
                                await _store.loadMessagesFromServer(widget.client, c.id);
                                if (!mounted) return;
                                final msgs = _store.listMessages(c.id);
                                final loaded = <_RenderedTurn>[];
                                for (var i = 0; i < msgs.length; i++) {
                                  if (msgs[i].role == 'user') {
                                    final userText = msgs[i].content;
                                    final ans = (i + 1 < msgs.length && msgs[i + 1].role == 'assistant')
                                        ? msgs[++i].content
                                        : '';
                                    loaded.add(_RenderedTurn(prompt: userText, answer: ans));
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
                              subtitle: Text(_modelLabel(r.model), style: TextStyle(color: t.faint, fontSize: 11)),
                            ),
                      ],
                    ),
            ),
            Divider(height: 1, color: t.border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Column(
                children: [
                  ListTile(
                    dense: true,
                    leading: Icon(Icons.picture_as_pdf_outlined, size: 18, color: t.muted),
                    title: Text('Belge / PDF', style: TextStyle(color: t.text, fontSize: 13)),
                    onTap: () {
                      if (inDrawer) Navigator.of(context).pop();
                      _openPdfSheet();
                    },
                  ),
                  ListTile(
                    dense: true,
                    leading: Icon(Icons.auto_awesome_outlined, size: 18, color: t.muted),
                    title: Text('Ebruli-Edit Stüdyo', style: TextStyle(color: t.text, fontSize: 13)),
                    onTap: () {
                      if (inDrawer) Navigator.of(context).pop();
                      _openEditSheet();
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
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: isEmpty
            ? null
            : BoxDecoration(
                color: t.bg.withValues(alpha: 0.94),
                border: Border(bottom: BorderSide(color: t.border.withValues(alpha: 0.7))),
              ),
        child: Row(
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(9),
              onTap: () {
                if (wide) {
                  setState(() => _sidebarOpen = !_sidebarOpen);
                } else {
                  _scaffoldKey.currentState?.openDrawer();
                }
              },
              child: Tooltip(
                message: wide ? (_sidebarOpen ? 'Kenar çubuğunu gizle' : 'Kenar çubuğunu göster') : 'Sohbetler',
                child: SizedBox(
                  width: 34,
                  height: 34,
                  child: Center(child: _buildSidebarToggleIcon(t)),
                ),
              ),
            ),
            const SizedBox(width: 8),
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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 768),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 14,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.center,
                children: [
                  BrandMark(size: wide ? 38 : 40),
                  Text(
                    _greeting(),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: t.text,
                      fontFamily: MihenkFonts.serif,
                      fontSize: wide ? 38 : 27,
                      fontWeight: FontWeight.w400,
                      letterSpacing: -0.8,
                      height: 1.24,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 26),
              _buildComposer(t, wide),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChatBody(MihenkTokens t) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: ListView(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          children: [
            for (final turn in _turns) ...[
              _buildUserBubble(t, turn.prompt, docs: turn.attachedDocs),
              for (final ag in turn.subagents) SpecialistBadgeRow(agent: ag),
              if (turn.planSteps.isNotEmpty) LivePlanChecklistCard(steps: turn.planSteps),
              if (turn.imageDataUrl != null) _buildInlineImage(t, turn.imageDataUrl!),
              if (turn.artifacts.isNotEmpty) _buildArtifactsStrip(t, turn.artifacts),
              if (turn.answer.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: RichMessageView(text: turn.answer),
                ),
              if (!turn.isEbruli)
                FeedbackBar(
                  runId: turn.runId,
                  onSubmit: (rating, note) => widget.client.sendFeedback(
                    runId: turn.runId,
                    rating: rating,
                    note: note,
                  ),
                ),
              const SizedBox(height: 22),
            ],
            if (_livePrompt.isNotEmpty) ...[
              _buildUserBubble(t, _livePrompt, docs: _liveAttachedDocs),
              for (final ag in _liveSubagents) SpecialistBadgeRow(agent: ag),
              if (_livePlanSteps.isNotEmpty) LivePlanChecklistCard(steps: _livePlanSteps),
              if (_activeLabel.isNotEmpty || _liveTrace.isNotEmpty) _buildLiveActivityFooter(t),
              if (_pendingConfirm != null)
                ConfirmGateCard(request: _pendingConfirm!, onDecision: _handleConfirm),
              if (_liveArtifacts.isNotEmpty) _buildArtifactsStrip(t, _liveArtifacts),
              if (_answerBuffer.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: RichMessageView(text: _answerBuffer, isStreaming: true),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildUserBubble(MihenkTokens t, String text, {List<AttachedDocument> docs = const []}) {
    return Align(
      alignment: Alignment.centerRight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (docs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.end,
                children: [
                  for (final d in docs)
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => _openPdfSheet(d),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: t.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: t.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.description_outlined, size: 14, color: t.accent),
                            const SizedBox(width: 6),
                            Text(
                              d.filename,
                              style: TextStyle(color: t.text, fontSize: 12, fontWeight: FontWeight.w500),
                            ),
                            if (d.pageCount > 1) ...[
                              const SizedBox(width: 4),
                              Text(
                                '· ${d.pageCount} s.',
                                style: TextStyle(color: t.faint, fontSize: 11),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            constraints: const BoxConstraints(maxWidth: 560),
            decoration: BoxDecoration(
              color: t.userBubble,
              borderRadius: BorderRadius.circular(18),
            ),
            child: SelectableText(
              text,
              style: TextStyle(color: t.userText, fontSize: 15, height: 1.45),
            ),
          ),
        ],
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
        color: const Color(0xFF000000),
        borderRadius: BorderRadius.circular(14),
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

  Widget _buildComposer(MihenkTokens t, bool wide) {
    final screenW = MediaQuery.of(context).size.width;
    final compact = screenW < 420;
    final hasText = _controller.text.trim().isNotEmpty;
    final radius = wide ? 20.0 : 24.0;
    final borderColor = _ebruliMode
        ? const Color(0x99000000)
        : (_focused ? t.faint : t.border);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: EbruliHaloGlow(active: _ebruliMode, borderRadius: radius),
        ),
        AnimatedContainer(
          key: _composerKey,
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: _ebruliMode ? const Color(0xFF000000) : t.surface,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: borderColor, width: 1),
            boxShadow: [
              if (!_ebruliMode && !t.dark)
                const BoxShadow(
                  color: Color(0x12111214),
                  blurRadius: 22,
                  offset: Offset(0, 6),
                ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned.fill(
                child: EbruliComposerBackdrop(
                  active: _ebruliMode,
                  origin: _ebruliOrigin,
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(compact ? 10 : 12, 12, compact ? 10 : 12, 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!_ebruliMode && (_attachedDocs.isNotEmpty || _uploadingDoc || _docNotice != null))
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              for (final doc in _attachedDocs)
                                Container(
                                  padding: const EdgeInsets.fromLTRB(10, 5, 6, 5),
                                  decoration: BoxDecoration(
                                    color: t.surface2,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: t.border),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      InkWell(
                                        onTap: () => _openPdfSheet(doc),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.description_outlined, size: 14, color: t.accent),
                                            const SizedBox(width: 6),
                                            ConstrainedBox(
                                              constraints: const BoxConstraints(maxWidth: 180),
                                              child: Text(
                                                doc.filename,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(color: t.text, fontSize: 12.5, fontWeight: FontWeight.w500),
                                              ),
                                            ),
                                            if (doc.pageCount > 1) ...[
                                              const SizedBox(width: 4),
                                              Text(
                                                '${doc.pageCount} s.',
                                                style: TextStyle(color: t.faint, fontSize: 11.5),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      InkWell(
                                        borderRadius: BorderRadius.circular(999),
                                        onTap: () => setState(() => _attachedDocs.removeWhere((d) => d.docId == doc.docId)),
                                        child: Padding(
                                          padding: const EdgeInsets.all(2),
                                          child: Icon(Icons.close, size: 14, color: t.muted),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (_uploadingDoc || _docNotice != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: _docNoticeError ? t.accentSoft : t.surface2,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: _docNoticeError ? t.danger.withValues(alpha: 0.4) : t.border,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (_uploadingDoc) ...[
                                        SizedBox(
                                          width: 12,
                                          height: 12,
                                          child: CircularProgressIndicator(strokeWidth: 1.8, color: t.accent),
                                        ),
                                        const SizedBox(width: 6),
                                      ],
                                      Text(
                                        _docNotice ?? 'Yükleniyor…',
                                        style: TextStyle(
                                          color: _docNoticeError ? t.danger : t.muted,
                                          fontSize: 12,
                                        ),
                                      ),
                                      if (_docNoticeError) ...[
                                        const SizedBox(width: 4),
                                        InkWell(
                                          onTap: () => setState(() => _docNotice = null),
                                          child: Icon(Icons.close, size: 13, color: t.danger),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    TextField(
                      controller: _controller,
                      focusNode: _focusNode,
                      minLines: 1,
                      maxLines: 5,
                      onSubmitted: (_) => _submit(),
                      cursorColor: _ebruliMode ? ebruliNokta : t.accent,
                      style: TextStyle(
                        color: _ebruliMode ? ebruliKrem : t.text,
                        fontSize: 16,
                        height: 1.5,
                      ),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        isDense: true,
                        hintText: _ebruliMode ? 'Çizilecek şeyi yazın…' : 'Bir şey sorun…',
                        hintStyle: TextStyle(
                          color: _ebruliMode ? ebruliKremSoluk : t.faint,
                          fontSize: 16,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        if (_ebruliMode)
                          InkWell(
                            borderRadius: BorderRadius.circular(19),
                            onTap: _toggleEbruli,
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: const Color(0x59F6F0E4), width: 1),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(Icons.close, size: 20, color: ebruliKrem),
                            ),
                          )
                        else
                          PopupMenuButton<String>(
                            tooltip: 'Ekle',
                            color: t.surface,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(color: t.border),
                            ),
                            onSelected: (v) {
                              if (v == 'attach') {
                                _pickAndAttachDocument();
                              } else if (v == 'pdf') {
                                _openPdfSheet(_attachedDocs.isNotEmpty ? _attachedDocs.last : null);
                              } else if (v == 'edit') {
                                _openEditSheet();
                              } else if (v == 'voice') {
                                _openVoiceSheet();
                              } else if (v == 'mode') {
                                setState(() => _mode = _mode == 'confirm' ? 'turbo' : 'confirm');
                              }
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'attach',
                                child: Row(
                                  children: [
                                    Icon(Icons.upload_file_outlined, size: 18, color: t.accent),
                                    const SizedBox(width: 10),
                                    const Text('Belge yükle'),
                                  ],
                                ),
                              ),
                              PopupMenuItem(
                                value: 'pdf',
                                child: Row(
                                  children: [
                                    Icon(Icons.picture_as_pdf_outlined, size: 18, color: t.muted),
                                    const SizedBox(width: 10),
                                    const Text('Belge çalışma alanı'),
                                  ],
                                ),
                              ),
                              PopupMenuItem(
                                value: 'edit',
                                child: Row(
                                  children: [
                                    Icon(Icons.auto_awesome_outlined, size: 18, color: t.muted),
                                    const SizedBox(width: 10),
                                    const Text('Ebruli-Edit Stüdyo'),
                                  ],
                                ),
                              ),
                              PopupMenuItem(
                                value: 'voice',
                                child: Row(
                                  children: [
                                    Icon(Icons.mic_none, size: 18, color: t.muted),
                                    const SizedBox(width: 10),
                                    const Text('Sesli sohbet'),
                                  ],
                                ),
                              ),
                              PopupMenuItem(
                                value: 'mode',
                                child: Row(
                                  children: [
                                    Icon(Icons.bolt_outlined, size: 18, color: t.muted),
                                    const SizedBox(width: 10),
                                    Text(_mode == 'confirm' ? 'Kip: Onaylı (Turboya geç)' : 'Kip: Turbo (Onaylıya geç)'),
                                  ],
                                ),
                              ),
                            ],
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: t.border, width: 1),
                              ),
                              alignment: Alignment.center,
                              child: Icon(Icons.add, size: 22, color: t.text),
                            ),
                          ),
                        const SizedBox(width: 8),
                        Container(
                          key: _ebruliBtnKey,
                          child: EbruliButton(
                            active: _ebruliMode,
                            compact: compact,
                            onPressed: _toggleEbruli,
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (_ebruliMode)
                          BicimSelector(
                            selected: _bicim,
                            onSelected: (b) => setState(() => _bicim = b),
                          )
                        else ...[
                          Flexible(
                            child: PopupMenuButton<String>(
                              tooltip: 'Model seç',
                              color: t.surface,
                              onSelected: (v) => setState(() => _model = v),
                              itemBuilder: (_) => [
                                for (final m in _models)
                                  PopupMenuItem(
                                    value: m.$1,
                                    child: Row(
                                      children: [
                                        Expanded(child: Text(m.$2)),
                                        if (_model == m.$1)
                                          Icon(Icons.check, size: 16, color: t.accent),
                                      ],
                                    ),
                                  ),
                              ],
                              child: Container(
                                height: 36,
                                padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12),
                                decoration: BoxDecoration(
                                  color: t.surface2,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        _modelLabel(_model),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: t.text,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(Icons.keyboard_arrow_down, size: 16, color: t.muted),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (!compact) ...[
                            const SizedBox(width: 4),
                            InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () => setState(() => _webSearch = !_webSearch),
                              child: Container(
                                height: 36,
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                decoration: BoxDecoration(
                                  color: _webSearch ? t.accentSoft : Colors.transparent,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.language,
                                      size: 16,
                                      color: _webSearch ? t.accent : t.muted,
                                    ),
                                    if (screenW >= 540) ...[
                                      const SizedBox(width: 4),
                                      Text(
                                        'Web',
                                        style: TextStyle(
                                          color: _webSearch ? t.accent : t.muted,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                        const Spacer(),
                        if (!_busy)
                          IconButton(
                            onPressed: _openVoiceSheet,
                            tooltip: 'Sesle yaz',
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.mic_none,
                              size: 21,
                              color: _ebruliMode ? ebruliKremSoluk : t.muted,
                            ),
                          ),
                        const SizedBox(width: 2),
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(19),
                            onTap: _busy
                                ? null
                                : (!_ebruliMode && !hasText)
                                    ? _openVoiceSheet
                                    : _submit,
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _busy
                                    ? t.text
                                    : _ebruliMode
                                        ? (hasText ? ebruliNokta : const Color(0x29F6F0E4))
                                        : t.accent,
                              ),
                              alignment: Alignment.center,
                              child: _busy
                                  ? Icon(Icons.stop, size: 16, color: t.bg)
                                  : (!_ebruliMode && !hasText)
                                      ? VoiceWaveformIcon(color: t.accentText)
                                      : Icon(
                                          Icons.arrow_upward,
                                          size: 20,
                                          color: _ebruliMode
                                              ? (hasText ? const Color(0xFF1A0A04) : ebruliKremSoluk)
                                              : t.accentText,
                                        ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
