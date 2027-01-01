import 'dart:typed_data';

class PickedDocument {
  final String name;
  final Uint8List bytes;
  const PickedDocument({required this.name, required this.bytes});
}

bool get supportsNativeFilePicker => false;

Future<PickedDocument?> pickDocumentFile() async => null;
