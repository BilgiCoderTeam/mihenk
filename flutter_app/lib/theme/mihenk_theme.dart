import 'package:material_ui/material_ui.dart';

class MihenkFonts {
  static const sans = 'Barlow';
  static const serif = 'Newsreader';
  static const mono = 'IBM Plex Mono';
}

/// Orijinal `mihenkai.com.tr` / React Native `app/src/theme.ts` tasarım belirteçleri.
class MihenkTokens {
  final bool dark;
  final Color bg;
  final Color side;
  final Color surface;
  final Color surface2;
  final Color hover;
  final Color border;
  final Color strong;
  final Color text;
  final Color body;
  final Color muted;
  final Color faint;
  final Color accent;
  final Color accentPressed;
  final Color accentSoft;
  final Color accentText;
  final Color userBubble;
  final Color userText;
  final Color ok;
  final Color busy;
  final Color danger;
  final Color codeBg;

  const MihenkTokens({
    required this.dark,
    required this.bg,
    required this.side,
    required this.surface,
    required this.surface2,
    required this.hover,
    required this.border,
    required this.strong,
    required this.text,
    required this.body,
    required this.muted,
    required this.faint,
    required this.accent,
    required this.accentPressed,
    required this.accentSoft,
    required this.accentText,
    required this.userBubble,
    required this.userText,
    required this.ok,
    required this.busy,
    required this.danger,
    required this.codeBg,
  });

  static const light = MihenkTokens(
    dark: false,
    bg: Color(0xFFF4F3F0),
    side: Color(0xFFECEAE4),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFECEAE4),
    hover: Color(0x0D111214),
    border: Color(0xFFE5E3DD),
    strong: Color(0xFF111214),
    text: Color(0xFF111214),
    body: Color(0xFF111214),
    muted: Color(0xFF5B5A55),
    faint: Color(0xFF686660),
    accent: Color(0xFFE30613),
    accentPressed: Color(0xFFC20510),
    accentSoft: Color(0x14E30613),
    accentText: Color(0xFFFFFFFF),
    userBubble: Color(0xFFECEAE4),
    userText: Color(0xFF111214),
    ok: Color(0xFF15803D),
    busy: Color(0xFFB45309),
    danger: Color(0xFFE30613),
    codeBg: Color(0xFFECEAE4),
  );

  static const darkTokens = MihenkTokens(
    dark: true,
    bg: Color(0xFF0C0D0F),
    side: Color(0xFF131417),
    surface: Color(0xFF17181B),
    surface2: Color(0xFF1F2024),
    hover: Color(0x0FF4F3F0),
    border: Color(0xFF2B2C30),
    strong: Color(0xFFF4F3F0),
    text: Color(0xFFF4F3F0),
    body: Color(0xFFE5E3DD),
    muted: Color(0xFFA6A39D),
    faint: Color(0xFF8E8B84),
    accent: Color(0xFFE30613),
    accentPressed: Color(0xFFC20510),
    accentSoft: Color(0x24E30613),
    accentText: Color(0xFFFFFFFF),
    userBubble: Color(0xFF1F2024),
    userText: Color(0xFFF4F3F0),
    ok: Color(0xFF22C55E),
    busy: Color(0xFFF59E0B),
    danger: Color(0xFFFF4D57),
    codeBg: Color(0xFF1F2024),
  );

  static MihenkTokens of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkTokens : light;
  }
}

ThemeData buildMihenkThemeData(MihenkTokens t) {
  return ThemeData(
    useMaterial3: true,
    brightness: t.dark ? Brightness.dark : Brightness.light,
    fontFamily: MihenkFonts.sans,
    scaffoldBackgroundColor: t.bg,
    dividerColor: t.border,
    colorScheme: ColorScheme(
      brightness: t.dark ? Brightness.dark : Brightness.light,
      primary: t.accent,
      onPrimary: t.accentText,
      secondary: t.strong,
      onSecondary: t.surface,
      error: t.danger,
      onError: const Color(0xFFFFFFFF),
      surface: t.surface,
      onSurface: t.text,
    ),
    textTheme: ThemeData(brightness: t.dark ? Brightness.dark : Brightness.light).textTheme.apply(
          bodyColor: t.body,
          displayColor: t.text,
        ),
  );
}
