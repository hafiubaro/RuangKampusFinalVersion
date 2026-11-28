import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

const letterInBrowser = false;
const letterFileHint =
    'Simpan berkas surat ke perangkat, lalu buka dengan pembaca PDF.';

Future<void> openLetterFile(
  Uint8List bytes, {
  required String name,
  required String mime,
}) async {
  await FilePicker.saveFile(fileName: name, bytes: bytes, mimeType: mime);
}
