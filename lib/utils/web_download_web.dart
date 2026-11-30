import 'dart:convert';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

void downloadBytes(Uint8List bytes, String filename, String mimeType) {
  final dataUrl = 'data:$mimeType;base64,${base64Encode(bytes)}';
  final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
  anchor.href = dataUrl;
  anchor.download = filename;
  anchor.style.display = 'none';
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
}

void triggerWebPrint() {
  web.window.print();
}

String currentOrigin() => web.window.location.origin;
