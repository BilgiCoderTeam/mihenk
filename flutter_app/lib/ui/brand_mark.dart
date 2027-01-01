import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../theme/mihenk_theme.dart';

/// Orijinal `app/src/components/BrandMark.tsx` işareti: üzerinde kırmızı sürtme izleri olan mihenk taşı.
class BrandMark extends StatefulWidget {
  final double size;
  final bool pulse;

  const BrandMark({super.key, this.size = 40, this.pulse = false});

  @override
  State<BrandMark> createState() => _BrandMarkState();
}

class _BrandMarkState extends State<BrandMark> with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  late final Animation<double> _scale;

  static const _streaks = [
    (0.30, -0.02),
    (0.44, 0.04),
    (0.22, 0.10),
  ];

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
    _scale = Tween<double>(begin: 1.0, end: 0.88).animate(
      CurvedAnimation(parent: _anim, curve: Curves.easeInOut),
    );
    if (widget.pulse) _anim.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant BrandMark oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pulse && !_anim.isAnimating) {
      _anim.repeat(reverse: true);
    } else if (!widget.pulse && _anim.isAnimating) {
      _anim.stop();
      _anim.value = 0;
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = MihenkTokens.of(context);
    final w = widget.size;
    final h = widget.size * 0.8;
    final bar = math.max(2.0, w * 0.075);
    final gap = w * 0.15;

    return Semantics(
      label: 'Mihenk',
      child: SizedBox(
        width: w,
        height: w,
        child: Center(
          child: AnimatedBuilder(
            animation: _scale,
            builder: (_, child) => Transform.rotate(
              angle: -10 * math.pi / 180,
              child: Transform.scale(scale: widget.pulse ? _scale.value : 1.0, child: child),
            ),
            child: Container(
              width: w,
              height: h,
              decoration: BoxDecoration(
                color: t.text,
                borderRadius: BorderRadius.circular(h * 0.46),
              ),
              child: Stack(
                children: [
                  for (var i = 0; i < _streaks.length; i++)
                    Positioned(
                      left: w / 2 + w * _streaks[i].$2 - (w * _streaks[i].$1) / 2,
                      top: h / 2 + (i - 1) * gap - bar / 2 + h * 0.02,
                      child: Container(
                        width: w * _streaks[i].$1,
                        height: bar,
                        decoration: BoxDecoration(
                          color: t.accent,
                          borderRadius: BorderRadius.circular(bar / 2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
