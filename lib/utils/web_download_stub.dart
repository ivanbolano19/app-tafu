import 'dart:typed_data';

void downloadBytes(Uint8List bytes, String filename, String mimeType) {
  // No-op on non-web platforms.
}

void triggerWebPrint() {
  // No-op on non-web platforms.
}

String currentOrigin() => 'http://127.0.0.1:4180';
