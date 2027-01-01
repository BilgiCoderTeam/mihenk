import 'dart:js_interop';
import 'dart:ui_web' as ui_web;
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;
import '../theme/mihenk_theme.dart';

String _hex(Color c) {
  final r = (c.r * 255).round().toRadixString(16).padLeft(2, '0');
  final g = (c.g * 255).round().toRadixString(16).padLeft(2, '0');
  final b = (c.b * 255).round().toRadixString(16).padLeft(2, '0');
  return '#$r$g$b';
}

String buildSmartUiDocument({
  required String rawHtml,
  required MihenkTokens tokens,
  required String frameId,
}) {
  final themeCss = '''
<style id="mihenk-smart-ui-tokens">
:root {
  --bg: ${_hex(tokens.bg)};
  --surface: ${_hex(tokens.surface)};
  --surface2: ${_hex(tokens.surface2)};
  --border: ${_hex(tokens.border)};
  --text: ${_hex(tokens.text)};
  --muted: ${_hex(tokens.muted)};
  --faint: ${_hex(tokens.faint)};
  --accent: ${_hex(tokens.accent)};
  --accent-text: ${_hex(tokens.accentText)};
  --ok: ${_hex(tokens.ok)};
  --danger: ${_hex(tokens.danger)};
  --font-sans: "Barlow", -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
  --font-serif: "Newsreader", Georgia, serif;
  --font-mono: "IBM Plex Mono", ui-monospace, SFMono-Regular, Menlo, monospace;
  color-scheme: ${tokens.dark ? 'dark' : 'light'};
}
*, *::before, *::after { box-sizing: border-box; }
html, body {
  margin: 0;
  padding: 0;
  background: var(--surface);
  color: var(--text);
  font-family: var(--font-sans);
  line-height: 1.5;
  -webkit-font-smoothing: antialiased;
  overflow-x: auto;
}
#mihenk-smart-root {
  padding: 16px;
  width: 100%;
}
.mihenk-err {
  margin-top: 10px;
  padding: 8px 10px;
  border-radius: 8px;
  background: rgba(227, 6, 19, 0.08);
  border: 1px solid rgba(227, 6, 19, 0.25);
  color: var(--danger);
  font-size: 12px;
  font-family: var(--font-mono);
}
</style>''';

  final bridgeScript = '''
<script>
(function() {
  var fid = "$frameId";
  function postHeight() {
    try {
      var h = Math.max(
        document.body ? document.body.scrollHeight : 0,
        document.documentElement ? document.documentElement.scrollHeight : 0
      );
      if (h > 0) {
        window.parent.postMessage({ type: "mihenk-smart-ui-height", id: fid, height: h }, "*");
      }
    } catch (_) {}
  }
  window.addEventListener("error", function(ev) {
    try {
      var box = document.createElement("div");
      box.className = "mihenk-err";
      box.textContent = "Arayüz betik uyarısı: " + (ev.message || "bilinmeyen hata");
      (document.getElementById("mihenk-smart-root") || document.body).appendChild(box);
      postHeight();
    } catch (_) {}
  });
  if (typeof ResizeObserver !== "undefined") {
    var ro = new ResizeObserver(function() { postHeight(); });
    window.addEventListener("DOMContentLoaded", function() {
      if (document.body) ro.observe(document.body);
      postHeight();
    });
  }
  window.addEventListener("load", function() {
    postHeight();
    setTimeout(postHeight, 120);
    setTimeout(postHeight, 450);
  });
  setTimeout(postHeight, 60);
})();
</script>''';

  final trimmed = rawHtml.trim();
  final lower = trimmed.toLowerCase();
  if (lower.contains('<html') || lower.contains('<!doctype')) {
    var doc = trimmed;
    final headOpen = RegExp(r'<head[^>]*>', caseSensitive: false);
    if (headOpen.hasMatch(doc)) {
      doc = doc.replaceFirstMapped(headOpen, (m) => '${m.group(0)}\n$themeCss');
    } else {
      doc = '$themeCss\n$doc';
    }
    final bodyClose = RegExp(r'</body>', caseSensitive: false);
    if (bodyClose.hasMatch(doc)) {
      doc = doc.replaceFirst(bodyClose, '$bridgeScript\n</body>');
    } else {
      doc = '$doc\n$bridgeScript';
    }
    return doc;
  }

  return '''<!DOCTYPE html>
<html lang="tr">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
$themeCss
</head>
<body>
<div id="mihenk-smart-root">
$trimmed
</div>
$bridgeScript
</body>
</html>''';
}

class SmartUiCanvas extends StatefulWidget {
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
  State<SmartUiCanvas> createState() => _SmartUiCanvasState();
}

class _SmartUiCanvasState extends State<SmartUiCanvas> {
  static int _seq = 0;
  late String _viewId;
  web.HTMLIFrameElement? _iframe;
  double _height = 240;
  JSFunction? _msgListener;

  @override
  void initState() {
    super.initState();
    _registerFrame();
    _attachMessageListener();
  }

  void _registerFrame() {
    _viewId = 'mihenk-smart-ui-${++_seq}';
    final iframe = web.HTMLIFrameElement()
      ..style.border = '0'
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.display = 'block'
      ..style.backgroundColor = 'transparent'
      ..setAttribute('sandbox', 'allow-scripts')
      ..setAttribute('referrerpolicy', 'no-referrer')
      ..srcdoc = buildSmartUiDocument(
        rawHtml: widget.html,
        tokens: widget.tokens,
        frameId: _viewId,
      ).toJS;
    _iframe = iframe;
    ui_web.platformViewRegistry.registerViewFactory(_viewId, (int _) => iframe);
  }

  void _attachMessageListener() {
    _msgListener = ((web.MessageEvent ev) {
      final raw = ev.data.dartify();
      if (raw is Map) {
        if (raw['type'] == 'mihenk-smart-ui-height' && raw['id'] == _viewId) {
          final h = (raw['height'] as num?)?.toDouble();
          if (h != null && mounted) {
            final clamped = h.clamp(120.0, 760.0);
            if ((clamped - _height).abs() > 2) {
              setState(() => _height = clamped);
            }
          }
        }
      }
    }).toJS;
    web.window.addEventListener('message', _msgListener);
  }

  @override
  void didUpdateWidget(covariant SmartUiCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.html != widget.html || oldWidget.tokens.dark != widget.tokens.dark) {
      _iframe?.srcdoc = buildSmartUiDocument(
        rawHtml: widget.html,
        tokens: widget.tokens,
        frameId: _viewId,
      ).toJS;
    }
  }

  @override
  void dispose() {
    if (_msgListener != null) {
      web.window.removeEventListener('message', _msgListener);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.expandFullHeight) {
      return SizedBox.expand(child: HtmlElementView(viewType: _viewId));
    }
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      height: _height,
      width: double.infinity,
      child: HtmlElementView(viewType: _viewId),
    );
  }
}
