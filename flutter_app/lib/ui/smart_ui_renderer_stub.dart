import 'package:material_ui/material_ui.dart';
import '../theme/mihenk_theme.dart';

class SmartUiCanvas extends StatelessWidget {
  final String html;
  final MihenkTokens tokens;
  final bool expandFullHeight;

  const SmartUiCanvas({
    super.key,
    required this.html,
    required this.tokens,
    this.expandFullHeight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      color: tokens.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.web_asset_outlined, size: 16, color: tokens.accent),
              const SizedBox(width: 8),
              Text(
                'Smart UI (HTML/CSS önizlemesi web sürümünde canlı çalışır)',
                style: TextStyle(color: tokens.muted, fontSize: 12.5),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            constraints: BoxConstraints(maxHeight: expandFullHeight ? 520 : 220),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: tokens.codeBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: tokens.border),
            ),
            child: SingleChildScrollView(
              child: SelectableText(
                html,
                style: TextStyle(
                  color: tokens.text,
                  fontFamily: MihenkFonts.mono,
                  fontSize: 11.5,
                  height: 1.45,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
