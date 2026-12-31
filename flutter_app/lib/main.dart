import 'package:material_ui/material_ui.dart';
import 'services/mihenk_client.dart';
import 'ui/agent_workspace.dart';

void main() {
  runApp(const MihenkApp());
}

class MihenkApp extends StatelessWidget {
  final MihenkClient? client;
  const MihenkApp({super.key, this.client});

  @override
  Widget build(BuildContext context) {
    final activeClient = client ??
        MihenkClient(
          baseUrl: const String.fromEnvironment('MIHENK_API_BASE', defaultValue: 'http://127.0.0.1:8099'),
          deviceId: '11111111-1111-4111-8111-111111111111',
        );
    return MaterialApp(
      title: 'Mihenk Agentic OS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: MihenkPalette.canvas,
        colorScheme: const ColorScheme.dark(
          surface: MihenkPalette.surface,
          primary: MihenkPalette.accent,
          secondary: MihenkPalette.gold,
          error: Color(0xFFEF6B6B),
          onSurface: MihenkPalette.textPrimary,
        ),
      ),
      home: AgentWorkspacePage(client: activeClient),
    );
  }
}
