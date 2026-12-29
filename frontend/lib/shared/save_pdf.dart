import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../features/reports/download_helper_stub.dart'
    if (dart.library.html) '../features/reports/download_helper_web.dart';

/// Replaced in tests, which have no browser to download with.
final savePdfProvider = Provider((_) => savePdf);

/// Downloads the PDF in a browser. On a phone it opens the share sheet, where the
/// file can be saved or sent.
Future<void> savePdf(Uint8List bytes, String filename) async {
  if (kIsWeb) {
    saveBytesWeb(bytes, filename);
    return;
  }
  await SharePlus.instance.share(ShareParams(
    files: [XFile.fromData(bytes, mimeType: 'application/pdf', name: filename)],
    fileNameOverrides: [filename],
  ));
}
