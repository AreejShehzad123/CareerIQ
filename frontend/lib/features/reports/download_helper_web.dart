// Web implementation: saves the PDF bytes as a download using a Blob + anchor.
import 'dart:html' as html;
import 'dart:typed_data';

void saveBytesWeb(List<int> bytes, String filename) {
  final blob = html.Blob([Uint8List.fromList(bytes)], 'application/pdf');
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)
    ..download = filename
    ..style.display = 'none';
  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  html.Url.revokeObjectUrl(url);
}
