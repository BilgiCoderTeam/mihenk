import 'package:material_ui/material_ui.dart';
import 'services/mihenk_client.dart';
import 'theme/mihenk_theme.dart';
import 'ui/agent_workspace.dart';

void main() {
  runApp(const MihenkApp());
}

class MihenkApp extends StatefulWidget {
  final MihenkClient? client;
  final ThemeMode initialThemeMode;

  const MihenkApp({
    super.key,
    this.client,
    this.initialThemeMode = ThemeMode.light,
  });

  @override
  State<MihenkApp> createState() => _MihenkAppState();
}

class _MihenkAppState extends State<MihenkApp> {
  late ThemeMode _themeMode;

  @override
  void initState() {
    super.initState();
    _themeMode = widget.initialThemeMode;
  }

  void _toggleTheme() {
    setState(() {
      _themeMode = _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeClient = widget.client ??
        MihenkClient(
          baseUrl: const String.fromEnvironment('MIHENK_API_BASE', defaultValue: 'https://mihenkai.com.tr'),
          deviceId: '11111111-1111-4111-8111-111111111111',
        );
    return MaterialApp(
      title: 'Mihenk',
      debugShowCheckedModeBanner: false,
      theme: buildMihenkThemeData(MihenkTokens.light),
      darkTheme: buildMihenkThemeData(MihenkTokens.darkTokens),
      themeMode: _themeMode,
      home: AgentWorkspacePage(
        client: activeClient,
        isDark: _themeMode == ThemeMode.dark,
        onToggleTheme: _toggleTheme,
      ),
    );
  }
}
