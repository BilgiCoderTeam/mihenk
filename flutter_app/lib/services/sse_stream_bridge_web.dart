import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

bool get supportsFetchSseStream => true;

Stream<String> postFetchSseLines({
  required String url,
  required Map<String, String> headers,
  required String body,
}) async* {
  final hdrs = web.Headers();
  headers.forEach((k, v) => hdrs.append(k, v));

  final init = web.RequestInit(
    method: 'POST',
    headers: hdrs,
    body: body.toJS,
    cache: 'no-store',
  );

  final resp = await web.window.fetch(url.toJS, init).toDart;
  if (!resp.ok) {
    final errText = (await resp.text().toDart).toDart;
    throw Exception('HTTP ${resp.status}: $errText');
  }

  final readable = resp.body;
  if (readable == null) {
    final full = (await resp.text().toDart).toDart;
    for (final line in const LineSplitter().convert(full)) {
      yield line;
    }
    return;
  }

  final reader = readable.getReader() as web.ReadableStreamDefaultReader;
  final utf8Decoder = const Utf8Decoder(allowMalformed: true);
  var pending = '';

  try {
    while (true) {
      final result = await reader.read().toDart;
      if (result.done) break;
      final val = result.value;
      if (val != null) {
        final chunkBytes = (val as JSUint8Array).toDart;
        pending += utf8Decoder.convert(Uint8List.fromList(chunkBytes));
        while (true) {
          final nl = pending.indexOf('\n');
          if (nl < 0) break;
          var line = pending.substring(0, nl);
          pending = pending.substring(nl + 1);
          if (line.endsWith('\r')) {
            line = line.substring(0, line.length - 1);
          }
          yield line;
        }
      }
    }
    if (pending.isNotEmpty) {
      yield pending.endsWith('\r') ? pending.substring(0, pending.length - 1) : pending;
    }
  } finally {
    try {
      reader.releaseLock();
    } catch (_) {}
  }
}
