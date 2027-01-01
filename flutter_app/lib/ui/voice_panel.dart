import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../theme/mihenk_theme.dart';
import '../services/mihenk_client.dart';

class VoiceModePanel extends StatefulWidget {
  final MihenkClient client;
  final void Function(String text)? onSendToAgent;

  const VoiceModePanel({
    super.key,
    required this.client,
    this.onSendToAgent,
  });

  @override
  State<VoiceModePanel> createState() => _VoiceModePanelState();
}

class _VoiceModePanelState extends State<VoiceModePanel> with SingleTickerProviderStateMixin {
  late final AnimationController _waveCtrl;
  final _ttsCtrl = TextEditingController();
  final _sttBase64Ctrl = TextEditingController();
  String _transcript = '';
  String? _status;
  bool _busy = false;
  bool _active = false;

  @override
  void initState() {
    super.initState();
    _waveCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))
      ..repeat();
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    _ttsCtrl.dispose();
    _sttBase64Ctrl.dispose();
    super.dispose();
  }

  Future<void> _speak() async {
    final text = _ttsCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _busy = true;
      _active = true;
      _status = 'Ahenk TTS seslendiriyor...';
    });
    final res = await widget.client.synthesizeSpeech(text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _active = false;
      _status = res.ok
          ? 'Ses hazır (ID: ${res.clipId}, ${res.durationSec.toStringAsFixed(1)} sn)'
          : (res.error ?? 'TTS hatası.');
    });
  }

  Future<void> _transcribe() async {
    final b64 = _sttBase64Ctrl.text.trim();
    if (b64.isEmpty) return;
    setState(() {
      _busy = true;
      _active = true;
      _status = 'Whisper STT çözümlüyor...';
    });
    final res = await widget.client.transcribeAudioBase64(b64);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _active = false;
      if (res.ok) {
        _transcript = res.text;
        _status = 'Ses metne çevrildi.';
      } else {
        _status = res.error ?? 'STT hatası.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = MihenkTokens.of(context);
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            children: [
              Row(
                children: [
                  Icon(Icons.graphic_eq, color: Color(0xFF6FA8FF), size: 22),
                  SizedBox(width: 8),
                  Text(
                    'Türkçe Ses Stüdyosu (STT + Ahenk TTS)',
                    style: TextStyle(color: Color(0xFFF0F2F6), fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                height: 110,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: t.border),
                ),
                child: AnimatedBuilder(
                  animation: _waveCtrl,
                  builder: (_, _) => CustomPaint(
                    painter: _WaveformPainter(
                      phase: _waveCtrl.value * math.pi * 2,
                      active: _active,
                      activeColor: t.accent,
                      idleColor: t.border,
                    ),
                    size: const Size(double.infinity, 90),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _ttsCtrl,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: 'Ahenk TTS ile Seslendir',
                  hintText: 'Türkçe metin yazın...',
                  filled: true,
                  fillColor: t.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _speak,
                  style: FilledButton.styleFrom(
                    backgroundColor: t.accent,
                    foregroundColor: t.accentText,
                  ),
                  icon: const Icon(Icons.volume_up_outlined, size: 17),
                  label: const Text('Seslendir'),
                ),
              ),
              const Divider(height: 28, color: Color(0xFF282C36)),
              TextField(
                controller: _sttBase64Ctrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Ses Kaydı (base64, Whisper STT)',
                  hintText: 'm4a/wav base64 verisi...',
                  filled: true,
                  fillColor: t.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  FilledButton.icon(
                    onPressed: _busy ? null : _transcribe,
                    style: FilledButton.styleFrom(
                      backgroundColor: t.accent,
                      foregroundColor: t.accentText,
                    ),
                    icon: const Icon(Icons.mic_none_outlined, size: 17),
                    label: const Text('Metne Çevir'),
                  ),
                  const SizedBox(width: 10),
                  if (_transcript.isNotEmpty && widget.onSendToAgent != null)
                    OutlinedButton.icon(
                      onPressed: () => widget.onSendToAgent!(_transcript),
                      icon: const Icon(Icons.send_outlined, size: 16),
                      label: const Text('Agentic OS\'a Gönder'),
                    ),
                ],
              ),
              if (_transcript.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: t.border),
                  ),
                  child: SelectableText(
                    _transcript,
                    style: TextStyle(color: Color(0xFFF0F2F6), fontSize: 13.5),
                  ),
                ),
              ],
              if (_status != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_status!, style: TextStyle(color: Color(0xFF8C93A3), fontSize: 12.5)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WaveformPainter extends CustomPainter {
  final double phase;
  final bool active;
  final Color activeColor;
  final Color idleColor;
  _WaveformPainter({required this.phase, required this.active, required this.activeColor, required this.idleColor});

  @override
  void paint(Canvas canvas, Size size) {
    const bars = 28;
    final slot = size.width / bars;
    final paint = Paint()
      ..color = active ? activeColor : idleColor
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < bars; i++) {
      final x = i * slot + slot / 2;
      final wave = active
          ? (0.25 + 0.7 * (0.5 + 0.5 * math.sin(phase + i * 0.45)))
          : (0.14 + 0.1 * (0.5 + 0.5 * math.sin(phase * 0.5 + i * 0.4)));
      final half = wave * size.height * 0.42;
      final cy = size.height / 2;
      canvas.drawLine(Offset(x, cy - half), Offset(x, cy + half), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.active != active;
}
