import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme/app_theme.dart';

/// Opens [url] in a new browser tab, or says so if that is not possible.
Future<void> openWebsite(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.of(context);
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );
  } catch (_) {
    // Reported below, like a launch that returns false.
  }
  if (!opened) {
    messenger.showSnackBar(SnackBar(
      content: Text('Could not open $url'),
      backgroundColor: AppColors.danger,
    ));
  }
}
