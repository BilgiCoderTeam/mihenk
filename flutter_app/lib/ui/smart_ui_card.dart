import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../theme/mihenk_theme.dart';
import 'smart_ui_renderer.dart';

String extractSmartUiTitle(String html) {
  final titleMatch = RegExp(r'<title[^>]*>(.*?)</title>', caseSensitive: false, dotAll: true).firstMatch(html);
  if (titleMatch != null) {
    final cleaned = titleMatch.group(1)!.replaceAll(RegExp(r'<[^>]+>'), '').trim();
    if (cleaned.isNotEmpty) return cleaned;
  }
  final hMatch = RegExp(r'<h[1-3][^>]*>(.*?)</h[1-3]>', caseSensitive: false, dotAll: true).firstMatch(html);
  if (hMatch != null) {
    final cleaned = hMatch.group(1)!.replaceAll(RegExp(r'<[^>]+>'), '').trim();
    if (cleaned.isNotEmpty && cleaned.length <= 64) return cleaned;
  }
  return 'Canlı Arayüz';
}

class SmartUiCard extends StatefulWidget {
  final String html;
  final bool streaming;

  const SmartUiCard({
    super.key,
    required this.html,
    this.streaming = false,
  });

  @override
  State<SmartUiCard> createState() => _SmartUiCardState();
}

class _SmartUiCardState extends State<SmartUiCard> {
  bool _showCode = false;
  bool _copied = false;

  Future<void> _copyHtml() async {
    await Clipboard.setData(ClipboardData(text: widget.html));
    if (!mounted) return;
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  void _openFullscreen(MihenkTokens t, String title) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: t.surface,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: t.border),
        ),
        child: SizedBox(
          width: 1020,
          height: MediaQuery.of(ctx).size.height * 0.85,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(color: t.accent, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: t.text, fontSize: 14.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Kapat',
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: Icon(Icons.close, size: 20, color: t.muted),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: t.border),
              Expanded(
                child: SmartUiCanvas(
                  html: widget.html,
                  tokens: t,
                  expandFullHeight: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = MihenkTokens.of(context);
    if (widget.streaming) {
      final lineCount = widget.html.isEmpty ? 0 : widget.html.split('\n').length;
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: t.border),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: t.accent,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Smart UI hazırlanıyor…',
                    style: TextStyle(color: t.text, fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    lineCount > 0 ? '$lineCount satır arayüz kodu yazılıyor' : 'Tasarım oluşturuluyor',
                    style: TextStyle(color: t.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final title = extractSmartUiTitle(widget.html);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
        boxShadow: [
          if (!t.dark)
            const BoxShadow(
              color: Color(0x0A111214),
              blurRadius: 16,
              offset: Offset(0, 4),
            ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
            decoration: BoxDecoration(
              color: t.surface2.withValues(alpha: t.dark ? 0.7 : 0.65),
              border: Border(bottom: BorderSide(color: t.border)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: t.accentSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(color: t.accent, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Smart UI',
                        style: TextStyle(
                          color: t.accent,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _showCode = !_showCode),
                  style: TextButton.styleFrom(
                    foregroundColor: t.muted,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    _showCode ? 'Önizleme' : 'Kod',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: _copied ? 'Kopyalandı' : 'HTML kopyala',
                  onPressed: _copyHtml,
                  icon: Icon(
                    _copied ? Icons.check : Icons.copy_outlined,
                    size: 16,
                    color: _copied ? t.ok : t.muted,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Tam ekran',
                  onPressed: () => _openFullscreen(t, title),
                  icon: Icon(Icons.open_in_full, size: 15, color: t.muted),
                ),
              ],
            ),
          ),
          if (_showCode)
            Container(
              color: t.codeBg,
              constraints: const BoxConstraints(maxHeight: 360),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(14),
                child: SelectableText(
                  widget.html,
                  style: TextStyle(
                    color: t.text,
                    fontFamily: MihenkFonts.mono,
                    fontSize: 12,
                    height: 1.48,
                  ),
                ),
              ),
            )
          else
            SmartUiCanvas(html: widget.html, tokens: t),
        ],
      ),
    );
  }
}
