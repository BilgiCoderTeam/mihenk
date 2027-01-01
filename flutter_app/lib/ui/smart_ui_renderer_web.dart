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
  width: 100%;
  max-width: 100%;
  background: var(--surface);
  color: var(--text);
  font-family: var(--font-sans);
  line-height: 1.5;
  -webkit-font-smoothing: antialiased;
  overflow-x: hidden;
}
img, svg, canvas, video, table {
  max-width: 100%;
}
#mihenk-smart-root {
  padding: 14px;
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
  var fitting = false;
  function fitAndReport() {
    if (fitting) return;
    fitting = true;
    try {
      var body = document.body;
      var docEl = document.documentElement;
      if (!body || !docEl) return;
      // Önce ölçeği sıfırla ve gerçek içerik genişliğini ölç
      body.style.transform = "";
      body.style.transformOrigin = "";
      body.style.width = "";
      var vw = docEl.clientWidth || window.innerWidth || 0;
      var sw = Math.max(body.scrollWidth, docEl.scrollWidth);
      var scale = 1;
      if (vw > 40 && sw > vw + 2) {
        scale = Math.max(0.45, vw / sw);
        body.style.width = sw + "px";
        body.style.transformOrigin = "top left";
        body.style.transform = "scale(" + scale + ")";
      }
      var rawH = Math.max(body.scrollHeight, body.offsetHeight, docEl.scrollHeight);
      var h = Math.ceil(rawH * scale);
      if (h > 0) {
        window.parent.postMessage({ type: "mihenk-smart-ui-height", id: fid, height: h }, "*");
      }
    } catch (_) {}
    setTimeout(function() { fitting = false; }, 50);
  }
  window.addEventListener("error", function(ev) {
    try {
      var box = document.createElement("div");
      box.className = "mihenk-err";
      box.textContent = "Arayüz betik uyarısı: " + (ev.message || "bilinmeyen hata");
      (document.getElementById("mihenk-smart-root") || document.body).appendChild(box);
      fitAndReport();
    } catch (_) {}
  });
  if (typeof ResizeObserver !== "undefined") {
    var ro = new ResizeObserver(function() { fitAndReport(); });
    window.addEventListener("DOMContentLoaded", function() {
      if (document.body) ro.observe(document.body);
      fitAndReport();
    });
  }
  window.addEventListener("resize", fitAndReport);
  window.addEventListener("load", function() {
    fitAndReport();
    setTimeout(fitAndReport, 120);
    setTimeout(fitAndReport, 450);
  });
  setTimeout(fitAndReport, 60);
})();
</script>''';

  var trimmed = rawHtml.trim();
  // Yarım kalmış/kapanmamış bir HTML etiketi (<div ...) varsa temizle ki enjekte edilen betik metne düşmesin.
  final lastLt = trimmed.lastIndexOf('<');
  final lastGt = trimmed.lastIndexOf('>');
  if (lastLt > lastGt) {
    trimmed = trimmed.substring(0, lastLt).trimRight();
  }
  final lower = trimmed.toLowerCase();
  if (lower.contains('<html') || lower.contains('<!doctype')) {
    var doc = trimmed;
    final headOpen = RegExp(r'<head[^>]*>', caseSensitive: false);
    if (headOpen.hasMatch(doc)) {
      doc = doc.replaceFirstMapped(headOpen, (m) => '${m.group(0)}\n$themeCss\n$bridgeScript');
    } else {
      final htmlOpen = RegExp(r'<html[^>]*>', caseSensitive: false);
      if (htmlOpen.hasMatch(doc)) {
        doc = doc.replaceFirstMapped(htmlOpen, (m) => '${m.group(0)}\n<head>$themeCss\n$bridgeScript</head>');
      } else {
        doc = '<head>$themeCss\n$bridgeScript</head>\n$doc';
      }
    }
    return doc;
  }

  return '''<!DOCTYPE html>
<html lang="tr">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
$themeCss
$bridgeScript
</head>
<body>
<div id="mihenk-smart-root">
$trimmed
</div>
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
