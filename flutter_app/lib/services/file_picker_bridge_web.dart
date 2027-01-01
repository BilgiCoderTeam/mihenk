import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

class PickedDocument {
  final String name;
  final Uint8List bytes;
  const PickedDocument({required this.name, required this.bytes});
}

bool get supportsNativeFilePicker => true;

Future<PickedDocument?> pickDocumentFile() {
  final completer = Completer<PickedDocument?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = '.pdf,.docx,.pptx,.xlsx,.xls,.odt,.odp,.csv,.rtf,.txt,.md,.html';

  void finish(PickedDocument? doc) {
    if (!completer.isCompleted) completer.complete(doc);
  }

  input.onchange = ((web.Event _) {
    final files = input.files;
    if (files == null || files.length == 0) {
      finish(null);
      return;
    }
    final file = files.item(0);
    if (file == null) {
      finish(null);
      return;
    }
    final reader = web.FileReader();
    reader.onload = ((web.Event _) {
      final result = reader.result;
      if (result != null) {
        final buf = (result as JSArrayBuffer).toDart;
        finish(PickedDocument(name: file.name, bytes: buf.asUint8List()));
      } else {
        finish(null);
      }
    }).toJS;
    reader.onerror = ((web.Event _) => finish(null)).toJS;
    reader.readAsArrayBuffer(file);
  }).toJS;

  input.oncancel = ((web.Event _) => finish(null)).toJS;
  input.click();
  return completer.future;
}
