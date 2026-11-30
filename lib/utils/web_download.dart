import 'dart:typed_data';

import 'web_download_stub.dart'
    if (dart.library.js_interop) 'web_download_web.dart' as impl;

void downloadBytes(Uint8List bytes, String filename, String mimeType) =>
    impl.downloadBytes(bytes, filename, mimeType);

void triggerWebPrint() => impl.triggerWebPrint();

String currentOrigin() => impl.currentOrigin();
