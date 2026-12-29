import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

/// Opens the share sheet on a phone. Browsers rarely have one, so on the web the
/// text is copied, ready to paste.
Future<void> shareText(BuildContext context, String text) async {
  final messenger = ScaffoldMessenger.of(context);
  if (!kIsWeb) {
    await SharePlus.instance.share(ShareParams(text: text));
    return;
  }
  try {
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(const SnackBar(content: Text('Copied. Paste it anywhere to share.')));
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('Your browser did not allow copying.')));
  }
}
