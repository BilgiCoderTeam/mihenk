import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../theme/mihenk_theme.dart';

const ebruliKrem = Color(0xFFF6F0E4);
const ebruliKremSoluk = Color(0xB8F6F0E4);
const ebruliNokta = Color(0xFFEE5A34);

/// Ebruli adı: noktasız "ı" üzerinde turuncu nokta (`app/src/components/Ebruli.tsx` → `Ad`).
class EbruliWordmark extends StatelessWidget {
  final double size;
  final Color color;

  const EbruliWordmark({
    super.key,
    this.size = 19,
    this.color = ebruliKrem,
  });

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: color,
      fontSize: size,
      height: 1.15,
      fontFamily: MihenkFonts.serif,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.2,
    );
    final dotSize = size * 0.21;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('ebrul', style: style),
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Text('ı', style: style),
            Positioned(
              top: size * 0.08,
              child: Container(
                width: dotSize,
                height: dotSize,
                decoration: const BoxDecoration(
                  color: ebruliNokta,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Hafifçe yüzen `ebru.webp` katmanı (`Yuzen`).
class FloatingEbruLayer extends StatefulWidget {
  final Duration duration;
  const FloatingEbruLayer({
    super.key,
    this.duration = const Duration(milliseconds: 9000),
  });

  @override
  State<FloatingEbruLayer> createState() => _FloatingEbruLayerState();
}

class _FloatingEbruLayerState extends State<FloatingEbruLayer> with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: widget.duration)..repeat(reverse: true);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, child) {
        final v = Curves.easeInOutSine.transform(_anim.value);
        final dx = (v - 0.5) * 18.0;
        final dy = (0.5 - v) * 10.0;
        return Transform.translate(
          offset: Offset(dx, dy),
          child: Transform.scale(scale: 1.16, child: child),
        );
      },
      child: Image.asset(
        'assets/ebru.webp',
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      ),
    );
  }
}

/// Dururken simsiyah, basınca içinden ebru fışkıran düğme (`EbruliTus`).
class EbruliButton extends StatelessWidget {
  final bool active;
  final bool compact;
  final VoidCallback onPressed;

  const EbruliButton({
    super.key,
    required this.active,
    required this.onPressed,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = MihenkTokens.of(context);
    final w = compact ? 38.0 : 90.0;
    final borderColor = active
        ? const Color(0x8CF6F0E4)
        : (t.dark ? const Color(0x33F6F0E4) : const Color(0xFF000000));

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(19),
        child: Container(
          width: w,
          height: 38,
          decoration: BoxDecoration(
            color: const Color(0xFF000000),
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: borderColor, width: 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: AnimatedOpacity(
                  duration: Duration(milliseconds: active ? 420 : 200),
                  curve: Curves.easeOutCubic,
                  opacity: active ? 1.0 : 0.0,
                  child: AnimatedScale(
                    duration: Duration(milliseconds: active ? 420 : 200),
                    curve: Curves.easeOutCubic,
                    scale: active ? 1.0 : 0.25,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const FloatingEbruLayer(duration: Duration(milliseconds: 3600)),
                        Container(color: const Color(0x3D000000)),
                      ],
                    ),
                  ),
                ),
              ),
              if (compact)
                Container(
                  width: 11,
                  height: 11,
                  decoration: const BoxDecoration(
                    color: ebruliNokta,
                    shape: BoxShape.circle,
                  ),
                )
              else
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 1),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: EbruliWordmark(size: 18.5),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CircleRevealClipper extends CustomClipper<Path> {
  final Offset center;
  final double progress;

  _CircleRevealClipper({required this.center, required this.progress});

  @override
  Path getClip(Size size) {
    final maxDx = math.max(center.dx, size.width - center.dx);
    final maxDy = math.max(center.dy, size.height - center.dy);
    final maxR = math.sqrt(maxDx * maxDx + maxDy * maxDy) + 8;
    final r = maxR * progress;
    return Path()..addOval(Rect.fromCircle(center: center, radius: r));
  }

  @override
  bool shouldReclip(covariant _CircleRevealClipper oldClipper) {
    return oldClipper.center != center || oldClipper.progress != progress;
  }
}

/// Yazma kutusunun arkasında düğmeden daire hâlinde yayılan ebru zemini (`EbruliZemin`).
class EbruliComposerBackdrop extends StatefulWidget {
  final bool active;
  final Offset origin;

  const EbruliComposerBackdrop({
    super.key,
    required this.active,
    this.origin = const Offset(88, 74),
  });

  @override
  State<EbruliComposerBackdrop> createState() => _EbruliComposerBackdropState();
}

class _EbruliComposerBackdropState extends State<EbruliComposerBackdrop> with TickerProviderStateMixin {
  late final AnimationController _reveal;
  late final AnimationController _flash;

  @override
  void initState() {
    super.initState();
    _reveal = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
      reverseDuration: const Duration(milliseconds: 260),
      value: widget.active ? 1.0 : 0.0,
    );
    _flash = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  @override
  void didUpdateWidget(covariant EbruliComposerBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _reveal.forward(from: 0.0);
      _flash.forward(from: 0.0);
    } else if (!widget.active && oldWidget.active) {
      _reveal.reverse();
    }
  }

  @override
  void dispose() {
    _reveal.dispose();
    _flash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: Listenable.merge([_reveal, _flash]),
        builder: (_, _) {
          final p = Curves.easeOutQuart.transform(_reveal.value);
          if (p <= 0.001) return const SizedBox.shrink();

          final flashT = _flash.value;
          final flashOpacity = flashT < 0.06
              ? (flashT / 0.06)
              : (1.0 - ((flashT - 0.06) / 0.94)).clamp(0.0, 1.0);
          final showRing = widget.active && _flash.isAnimating && flashOpacity > 0.02;

          return Stack(
            fit: StackFit.expand,
            children: [
              ClipPath(
                clipper: _CircleRevealClipper(center: widget.origin, progress: p),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const ColoredBox(color: Color(0xFF000000)),
                    const FloatingEbruLayer(duration: Duration(milliseconds: 9000)),
                    ColoredBox(
                      color: Color.fromRGBO(0, 0, 0, 0.44 * (1.0 - flashOpacity * 0.55)),
                    ),
                    if (flashOpacity > 0.01)
                      ColoredBox(
                        color: const Color(0xFFFFF3DC).withValues(alpha: flashOpacity * 0.22),
                      ),
                  ],
                ),
              ),
              if (showRing)
                Positioned(
                  left: widget.origin.dx - (60 + p * 120),
                  top: widget.origin.dy - (60 + p * 120),
                  child: Container(
                    width: (60 + p * 120) * 2,
                    height: (60 + p * 120) * 2,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: ebruliNokta.withValues(alpha: flashOpacity * 0.85),
                        width: 4.5,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Kutunun çevresine vuran 4 renkli ebru ışığı (`EbruliIsik`).
class EbruliHaloGlow extends StatelessWidget {
  final bool active;
  final double borderRadius;

  const EbruliHaloGlow({
    super.key,
    required this.active,
    this.borderRadius = 20,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedOpacity(
        duration: Duration(milliseconds: active ? 420 : 220),
        curve: Curves.easeOutCubic,
        opacity: active ? 0.82 : 0.0,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(borderRadius),
            boxShadow: const [
              BoxShadow(color: Color(0x99EE5A34), offset: Offset(-14, 0), blurRadius: 34),
              BoxShadow(color: Color(0x991FAABE), offset: Offset(14, 0), blurRadius: 34),
              BoxShadow(color: Color(0x66DEA728), offset: Offset(0, -8), blurRadius: 30),
              BoxShadow(color: Color(0x805B3FBE), offset: Offset(0, 10), blurRadius: 34),
            ],
          ),
        ),
      ),
    );
  }
}

/// Görsel biçim seçici: kare, yatay, dikey dikdörtgen simgeleri (`BicimSec`).
class BicimSelector extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onSelected;

  const BicimSelector({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  static const _options = [
    ('kare', 'Kare', 16.0, 15.0),
    ('yatay', 'Yatay', 17.0, 12.5),
    ('dikey', 'Dikey', 12.5, 17.0),
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final opt in _options)
          InkWell(
            onTap: () => onSelected(opt.$1),
            borderRadius: BorderRadius.circular(11),
            child: Tooltip(
              message: opt.$2,
              child: Container(
                width: 36,
                height: 34,
                margin: const EdgeInsets.only(right: 2),
                decoration: BoxDecoration(
                  color: selected == opt.$1 ? const Color(0x33F6F0E4) : Colors.transparent,
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: Container(
                  width: opt.$3,
                  height: opt.$4,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(
                      color: selected == opt.$1 ? ebruliKrem : ebruliKremSoluk,
                      width: 1.6,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Orijinal sesli sohbet düğmesi simgesi: dört çubuklu dalga (`Waveform`).
class VoiceWaveformIcon extends StatelessWidget {
  final Color color;
  const VoiceWaveformIcon({super.key, required this.color});

  @override
  Widget build(BuildContext context) {
    const heights = [8.0, 15.0, 19.0, 11.0];
    return SizedBox(
      height: 20,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (var i = 0; i < heights.length; i++)
            Container(
              width: 3,
              height: heights[i],
              margin: EdgeInsets.only(right: i == heights.length - 1 ? 0 : 2.5),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
        ],
      ),
    );
  }
}
