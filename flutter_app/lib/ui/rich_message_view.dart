import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../theme/mihenk_theme.dart';
import 'chart_card.dart';
import 'smart_ui_card.dart';

const _latexSymbols = <String, String>{
  r'\alpha': 'α',
  r'\beta': 'β',
  r'\gamma': 'γ',
  r'\delta': 'δ',
  r'\epsilon': 'ε',
  r'\theta': 'θ',
  r'\lambda': 'λ',
  r'\mu': 'μ',
  r'\pi': 'π',
  r'\sigma': 'σ',
  r'\phi': 'φ',
  r'\omega': 'ω',
  r'\Delta': 'Δ',
  r'\Sigma': 'Σ',
  r'\Omega': 'Ω',
  r'\sum': '∑',
  r'\int': '∫',
  r'\prod': '∏',
  r'\pm': '±',
  r'\mp': '∓',
  r'\times': '×',
  r'\cdot': '·',
  r'\div': '÷',
  r'\neq': '≠',
  r'\leq': '≤',
  r'\geq': '≥',
  r'\approx': '≈',
  r'\equiv': '≡',
  r'\infty': '∞',
  r'\in': '∈',
  r'\notin': '∉',
  r'\subset': '⊂',
  r'\cup': '∪',
  r'\cap': '∩',
  r'\to': '→',
  r'\rightarrow': '→',
  r'\leftarrow': '←',
  r'\Rightarrow': '⇒',
  r'\forall': '∀',
  r'\exists': '∃',
  r'\partial': '∂',
  r'\nabla': '∇',
  r'\ldots': '…',
  r'\cdots': '⋯',
};

const _supDigits = {
  '0': '⁰',
  '1': '¹',
  '2': '²',
  '3': '³',
  '4': '⁴',
  '5': '⁵',
  '6': '⁶',
  '7': '⁷',
  '8': '⁸',
  '9': '⁹',
  '+': '⁺',
  '-': '⁻',
  '=': '⁼',
  '(': '⁽',
  ')': '⁾',
  'n': 'ⁿ',
  'i': 'ⁱ',
};

const _subDigits = {
  '0': '₀',
  '1': '₁',
  '2': '₂',
  '3': '₃',
  '4': '₄',
  '5': '₅',
  '6': '₆',
  '7': '₇',
  '8': '₈',
  '9': '₉',
  '+': '₊',
  '-': '₋',
  '=': '₌',
  '(': '₍',
  ')': '₎',
  'a': 'ₐ',
  'e': 'ₑ',
  'i': 'ᵢ',
  'n': 'ₙ',
  'x': 'ₓ',
};

String _mapChars(String input, Map<String, String> table) {
  final sb = StringBuffer();
  for (final ch in input.split('')) {
    sb.write(table[ch] ?? ch);
  }
  return sb.toString();
}

String formatLatexText(String raw) {
  var s = raw.trim();
  _latexSymbols.forEach((cmd, sym) {
    s = s.replaceAll(cmd, sym);
  });
  s = s.replaceAllMapped(RegExp(r'\^\{([^}]+)\}'), (m) => _mapChars(m.group(1)!, _supDigits));
  s = s.replaceAllMapped(RegExp(r'\^([0-9+\-ni])'), (m) => _mapChars(m.group(1)!, _supDigits));
  s = s.replaceAllMapped(RegExp(r'_\{([^}]+)\}'), (m) => _mapChars(m.group(1)!, _subDigits));
  s = s.replaceAllMapped(RegExp(r'_([0-9+\-aeinx])'), (m) => _mapChars(m.group(1)!, _subDigits));
  s = s.replaceAll(r'\left', '').replaceAll(r'\right', '');
  return s;
}

class MathFormulaWidget extends StatelessWidget {
  final String latex;
  final bool block;

  const MathFormulaWidget({
    super.key,
    required this.latex,
    this.block = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = MihenkTokens.of(context);
    final content = _buildFormula(t, latex.trim());
    if (!block) return content;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      width: double.infinity,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: t.border),
      ),
      child: Center(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: content,
        ),
      ),
    );
  }

  Widget _buildFormula(MihenkTokens t, String expr) {
    final fracMatch = RegExp(r'^(.*?)\\frac\{([^{}]+)\}\{([^{}]+)\}(.*)$', dotAll: true).firstMatch(expr);
    if (fracMatch != null) {
      final before = fracMatch.group(1)!.trim();
      final num = fracMatch.group(2)!.trim();
      final den = fracMatch.group(3)!.trim();
      final after = fracMatch.group(4)!.trim();
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (before.isNotEmpty) ...[
            _buildFormula(t, before),
            const SizedBox(width: 4),
          ],
          IntrinsicWidth(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: _buildFormula(t, num),
                ),
                Container(height: 1.2, color: t.text),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: _buildFormula(t, den),
                ),
              ],
            ),
          ),
          if (after.isNotEmpty) ...[
            const SizedBox(width: 4),
            _buildFormula(t, after),
          ],
        ],
      );
    }

    final sqrtMatch = RegExp(r'^(.*?)\\sqrt\{([^{}]+)\}(.*)$', dotAll: true).firstMatch(expr);
    if (sqrtMatch != null) {
      final before = sqrtMatch.group(1)!.trim();
      final inner = sqrtMatch.group(2)!.trim();
      final after = sqrtMatch.group(3)!.trim();
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (before.isNotEmpty) ...[
            _buildFormula(t, before),
            const SizedBox(width: 3),
          ],
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '√',
                style: TextStyle(color: t.accent, fontSize: 18, height: 1.0),
              ),
              Container(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: t.accent, width: 1.2)),
                ),
                padding: const EdgeInsets.fromLTRB(3, 1, 3, 0),
                child: _buildFormula(t, inner),
              ),
            ],
          ),
          if (after.isNotEmpty) ...[
            const SizedBox(width: 3),
            _buildFormula(t, after),
          ],
        ],
      );
    }

    return Text(
      formatLatexText(expr),
      style: TextStyle(
        color: block ? t.accent : t.accent,
        fontSize: block ? 16 : 14.5,
        fontStyle: FontStyle.italic,
        fontWeight: FontWeight.w500,
        height: 1.35,
      ),
    );
  }
}

class RichMessageView extends StatelessWidget {
  final String text;
  final bool isStreaming;
  const RichMessageView({super.key, required this.text, this.isStreaming = false});

  @override
  Widget build(BuildContext context) {
    final blocks = _parseBlocks(text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: blocks.map((b) => _renderBlock(context, b)).toList(),
    );
  }

  List<_MdBlock> _parseBlocks(String raw) {
    final lines = raw.replaceAll('\r\n', '\n').split('\n');
    final out = <_MdBlock>[];
    int i = 0;

    while (i < lines.length) {
      final line = lines[i];
      final trimmed = line.trim();

      if (trimmed.isEmpty) {
        i++;
        continue;
      }

      if (trimmed.startsWith('```')) {
        final lang = trimmed.substring(3).trim().toLowerCase();
        final buf = <String>[];
        i++;
        var closed = false;
        while (i < lines.length) {
          if (lines[i].trim().startsWith('```')) {
            closed = true;
            i++;
            break;
          }
          buf.add(lines[i]);
          i++;
        }
        final body = buf.join('\n');
        if (lang == 'smart-ui' || lang == 'smartui' || lang == 'smart_ui') {
          out.add(_MdBlock.smartUi(body, streaming: isStreaming && !closed));
          continue;
        }
        if (lang == 'grafik' || lang == 'chart') {
          final spec = MihenkChartSpec.tryParse(body);
          if (spec != null) {
            out.add(_MdBlock.chart(spec));
            continue;
          }
        }
        out.add(_MdBlock.code(lang, body));
        continue;
      }

      if (trimmed.startsWith(r'$$') || trimmed.startsWith(r'\[')) {
        final isDollar = trimmed.startsWith(r'$$');
        final endTok = isDollar ? r'$$' : r'\]';
        final first = trimmed.substring(2);
        if (first.contains(endTok)) {
          final expr = first.replaceAll(endTok, '').trim();
          out.add(_MdBlock.math(expr));
          i++;
          continue;
        }
        final buf = <String>[if (first.isNotEmpty) first];
        i++;
        while (i < lines.length) {
          final t = lines[i].trim();
          if (t.contains(endTok)) {
            final part = t.replaceAll(endTok, '').trim();
            if (part.isNotEmpty) buf.add(part);
            i++;
            break;
          }
          buf.add(lines[i]);
          i++;
        }
        out.add(_MdBlock.math(buf.join(' ').trim()));
        continue;
      }

      if (trimmed.startsWith('|') && i + 1 < lines.length && lines[i + 1].contains('---')) {
        final rows = <List<String>>[];
        while (i < lines.length && lines[i].trim().startsWith('|')) {
          final rLine = lines[i].trim();
          if (!RegExp(r'^\|[\s\-:|]+\|$').hasMatch(rLine)) {
            final cells = rLine
                .substring(1, rLine.endsWith('|') ? rLine.length - 1 : rLine.length)
                .split('|')
                .map((c) => c.trim())
                .toList();
            rows.add(cells);
          }
          i++;
        }
        if (rows.isNotEmpty) out.add(_MdBlock.table(rows));
        continue;
      }

      final heading = RegExp(r'^(#{1,3})\s+(.*)$').firstMatch(trimmed);
      if (heading != null) {
        out.add(_MdBlock.heading(heading.group(1)!.length, heading.group(2)!));
        i++;
        continue;
      }

      if (trimmed.startsWith('> ')) {
        out.add(_MdBlock.quote(trimmed.substring(2)));
        i++;
        continue;
      }

      final bullet = RegExp(r'^[-*]\s+(.*)$').firstMatch(trimmed);
      if (bullet != null) {
        out.add(_MdBlock.listItem('•', bullet.group(1)!));
        i++;
        continue;
      }

      final numbered = RegExp(r'^(\d+\.)\s+(.*)$').firstMatch(trimmed);
      if (numbered != null) {
        out.add(_MdBlock.listItem(numbered.group(1)!, numbered.group(2)!));
        i++;
        continue;
      }

      out.add(_MdBlock.paragraph(trimmed));
      i++;
    }

    return out;
  }

  Widget _renderBlock(BuildContext context, _MdBlock b) {
    final t = MihenkTokens.of(context);
    switch (b.kind) {
      case _MdKind.heading:
        final size = b.level == 1 ? 20.0 : b.level == 2 ? 17.5 : 15.5;
        return Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 4),
          child: Text(
            b.text,
            style: TextStyle(
              color: t.text,
              fontSize: size,
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
        );
      case _MdKind.code:
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: t.codeBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: t.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 6, 4),
                child: Row(
                  children: [
                    Text(
                      b.lang.isEmpty ? 'kod' : b.lang,
                      style: TextStyle(color: t.muted, fontSize: 11.5),
                    ),
                    const Spacer(),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Kopyala',
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: b.text));
                      },
                      icon: Icon(Icons.copy_outlined, size: 15, color: t.muted),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: t.border),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(12),
                child: SelectableText(
                  b.text,
                  style: TextStyle(
                    color: t.text,
                    fontFamily: 'monospace',
                    fontSize: 12.5,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        );
      case _MdKind.chart:
        return MihenkChartCard(spec: b.chart!);
      case _MdKind.smartUi:
        return SmartUiCard(html: b.text, streaming: b.streaming);
      case _MdKind.math:
        return MathFormulaWidget(latex: b.text, block: true);
      case _MdKind.quote:
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.fromLTRB(12, 6, 10, 6),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: t.accent, width: 3)),
            color: t.surface,
          ),
          child: _buildInline(t, b.text),
        );
      case _MdKind.listItem:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 22,
                child: Text(
                  b.marker,
                  style: TextStyle(
                    color: t.accent,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(child: _buildInline(t, b.text)),
            ],
          ),
        );
      case _MdKind.table:
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              border: Border.all(color: t.border),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Table(
              defaultColumnWidth: const IntrinsicColumnWidth(),
              border: TableBorder.symmetric(
                inside: BorderSide(color: t.border, width: 0.8),
              ),
              children: List.generate(b.rows.length, (r) {
                final isHead = r == 0;
                return TableRow(
                  decoration: BoxDecoration(
                    color: isHead ? t.surface2 : t.surface,
                  ),
                  children: b.rows[r].map((cell) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      child: Text(
                        cell,
                        style: TextStyle(
                          color: t.text,
                          fontSize: 12.5,
                          fontWeight: isHead ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    );
                  }).toList(),
                );
              }),
            ),
          ),
        );
      case _MdKind.paragraph:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: _buildInline(t, b.text),
        );
    }
  }

  Widget _buildInline(MihenkTokens t, String text) {
    final pattern = RegExp(
      r'(\*\*(.+?)\*\*|`([^`]+)`|\$([^$]+)\$|\\\((.+?)\\\)|\*([^*]+)\*)',
    );
    final spans = <InlineSpan>[];
    int cursor = 0;

    for (final m in pattern.allMatches(text)) {
      if (m.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, m.start)));
      }
      if (m.group(2) != null) {
        spans.add(TextSpan(
          text: m.group(2),
          style: TextStyle(fontWeight: FontWeight.w700, color: t.text),
        ));
      } else if (m.group(3) != null) {
        spans.add(TextSpan(
          text: ' ${m.group(3)} ',
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 13,
            backgroundColor: t.surface2,
            color: t.accent,
          ),
        ));
      } else if (m.group(4) != null || m.group(5) != null) {
        final expr = (m.group(4) ?? m.group(5))!;
        if (expr.contains(r'\frac') || expr.contains(r'\sqrt')) {
          spans.add(WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: MathFormulaWidget(latex: expr),
          ));
        } else {
          spans.add(TextSpan(
            text: formatLatexText(expr),
            style: TextStyle(
              color: t.accent,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w500,
            ),
          ));
        }
      } else if (m.group(6) != null) {
        spans.add(TextSpan(
          text: m.group(6),
          style: TextStyle(fontStyle: FontStyle.italic),
        ));
      }
      cursor = m.end;
    }

    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }

    return SelectableText.rich(
      TextSpan(
        style: TextStyle(color: t.text, fontSize: 14.5, height: 1.52),
        children: spans,
      ),
    );
  }
}

enum _MdKind { heading, paragraph, code, math, chart, smartUi, quote, listItem, table }

class _MdBlock {
  final _MdKind kind;
  final String text;
  final String lang;
  final String marker;
  final int level;
  final MihenkChartSpec? chart;
  final List<List<String>> rows;
  final bool streaming;

  const _MdBlock._({
    required this.kind,
    this.text = '',
    this.lang = '',
    this.marker = '',
    this.level = 1,
    this.chart,
    this.rows = const [],
    this.streaming = false,
  });

  factory _MdBlock.heading(int level, String text) =>
      _MdBlock._(kind: _MdKind.heading, level: level, text: text);
  factory _MdBlock.paragraph(String text) =>
      _MdBlock._(kind: _MdKind.paragraph, text: text);
  factory _MdBlock.code(String lang, String text) =>
      _MdBlock._(kind: _MdKind.code, lang: lang, text: text);
  factory _MdBlock.math(String text) =>
      _MdBlock._(kind: _MdKind.math, text: text);
  factory _MdBlock.chart(MihenkChartSpec spec) =>
      _MdBlock._(kind: _MdKind.chart, chart: spec);
  factory _MdBlock.smartUi(String html, {bool streaming = false}) =>
      _MdBlock._(kind: _MdKind.smartUi, text: html, streaming: streaming);
  factory _MdBlock.quote(String text) =>
      _MdBlock._(kind: _MdKind.quote, text: text);
  factory _MdBlock.listItem(String marker, String text) =>
      _MdBlock._(kind: _MdKind.listItem, marker: marker, text: text);
  factory _MdBlock.table(List<List<String>> rows) =>
      _MdBlock._(kind: _MdKind.table, rows: rows);
}
