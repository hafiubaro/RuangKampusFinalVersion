import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

const letterInBrowser = true;
const letterFileHint =
    'Buka berkas PDF surat resmi di tab baru browser untuk membaca atau mengunduhnya.';

Future<void> openLetterFile(
  Uint8List bytes, {
  required String name,
  required String mime,
}) async {
  final parts = [bytes.toJS].toJS;
  final blob = web.Blob(parts, web.BlobPropertyBag(type: mime));
  final url = web.URL.createObjectURL(blob);
  web.window.open(url, '_blank', 'noopener');
  // Beri tab baru waktu untuk mengakses blob sebelum melepas URL.
  Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
}
