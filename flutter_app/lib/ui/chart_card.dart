import 'dart:convert';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../theme/mihenk_theme.dart';

class MihenkChartSpec {
  final String type; // bar | line | pie
  final String title;
  final List<String> labels;
  final List<double> values;

  const MihenkChartSpec({
    required this.type,
    required this.title,
    required this.labels,
    required this.values,
  });

  static MihenkChartSpec? tryParse(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) return null;
      final type = (decoded['type'] ?? decoded['tur'] ?? 'bar').toString().toLowerCase();
      final title = (decoded['title'] ?? decoded['baslik'] ?? 'Grafik').toString();
      final rawLabels = decoded['labels'] ?? decoded['etiketler'] ?? const [];
      final rawValues = decoded['values'] ?? decoded['degerler'] ?? const [];
      if (rawValues is! List || rawValues.isEmpty) return null;
      final values = rawValues.map((e) => (e as num).toDouble()).toList();
      final labels = rawLabels is List
          ? rawLabels.map((e) => e.toString()).toList()
          : List.generate(values.length, (i) => '${i + 1}');
      while (labels.length < values.length) {
        labels.add('${labels.length + 1}');
      }
      return MihenkChartSpec(
        type: type == 'line' || type == 'pie' ? type : 'bar',
        title: title,
        labels: labels.take(values.length).toList(),
        values: values,
      );
    } catch (_) {
      return null;
    }
  }
}

const _chartColors = [
  Color(0xFFE30613),
  Color(0xFF111214),
  Color(0xFF15803D),
  Color(0xFFB45309),
  Color(0xFF2563EB),
  Color(0xFF686660),
];

class MihenkChartCard extends StatelessWidget {
  final MihenkChartSpec spec;
  const MihenkChartCard({super.key, required this.spec});

  @override
  Widget build(BuildContext context) {
    final t = MihenkTokens.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            spec.title,
            style: TextStyle(color: t.text, fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 180,
            width: double.infinity,
            child: CustomPaint(
              painter: switch (spec.type) {
                'line' => _LineChartPainter(spec.values, t.border, t.accent),
                'pie' => _PieChartPainter(spec.values, t.surface),
                _ => _BarChartPainter(spec.values, t.border),
              },
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: List.generate(spec.labels.length, (i) {
              final color = _chartColors[i % _chartColors.length];
              final val = spec.values[i];
              final valText = val == val.roundToDouble() ? val.toInt().toString() : val.toStringAsFixed(1);
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${spec.labels[i]}: $valText',
                    style: TextStyle(color: t.muted, fontSize: 11.5),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _BarChartPainter extends CustomPainter {
  final List<double> values;
  final Color gridColor;
  _BarChartPainter(this.values, this.gridColor);

  @override
  void paint(Canvas canvas, Size size) {
    final maxVal = values.fold<double>(0.0001, (a, b) => math.max(a, b.abs()));
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (int i = 0; i <= 3; i++) {
      final y = size.height * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final slot = size.width / math.max(1, values.length);
    final barW = slot * 0.56;
    for (int i = 0; i < values.length; i++) {
      final ratio = (values[i].abs() / maxVal).clamp(0.0, 1.0);
      final h = ratio * (size.height - 10);
      final left = i * slot + (slot - barW) / 2;
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(left, size.height - h, barW, h),
        topLeft: const Radius.circular(5),
        topRight: const Radius.circular(5),
      );
      canvas.drawRRect(rect, Paint()..color = _chartColors[i % _chartColors.length]);
    }
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) => oldDelegate.values != values;
}

class _LineChartPainter extends CustomPainter {
  final List<double> values;
  final Color gridColor;
  final Color lineColor;
  _LineChartPainter(this.values, this.gridColor, this.lineColor);

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (int i = 0; i <= 3; i++) {
      final y = size.height * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    if (values.isEmpty) return;

    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final span = math.max(0.0001, maxV - minV);
    final stepX = values.length > 1 ? (size.width - 16) / (values.length - 1) : 0.0;

    final path = Path();
    final pts = <Offset>[];
    for (int i = 0; i < values.length; i++) {
      final x = 8 + i * stepX;
      final y = size.height - 12 - ((values[i] - minV) / span) * (size.height - 24);
      pts.add(Offset(x, y));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    final dotPaint = Paint()..color = lineColor;
    for (final pt in pts) {
      canvas.drawCircle(pt, 4, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter oldDelegate) => oldDelegate.values != values;
}

class _PieChartPainter extends CustomPainter {
  final List<double> values;
  final Color holeColor;
  _PieChartPainter(this.values, this.holeColor);

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<double>(0.0, (a, b) => a + math.max(0.0, b));
    if (total <= 0) return;
    final radius = math.min(size.width, size.height) * 0.42;
    final rect = Rect.fromCircle(center: Offset(size.width / 2, size.height / 2), radius: radius);
    double start = -math.pi / 2;
    for (int i = 0; i < values.length; i++) {
      final sweep = (math.max(0.0, values[i]) / total) * math.pi * 2;
      canvas.drawArc(
        rect,
        start,
        sweep,
        true,
        Paint()..color = _chartColors[i % _chartColors.length],
      );
      start += sweep;
    }
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      radius * 0.45,
      Paint()..color = holeColor,
    );
  }

  @override
  bool shouldRepaint(covariant _PieChartPainter oldDelegate) => oldDelegate.values != values;
}
