import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens a resource link in the browser. Only http(s) ever leaves the app; javascript:, file:, intent: never do.
Future<void> openLink(BuildContext context, Uri? url) async {
  final messenger = ScaffoldMessenger.of(context);
  final safe = url != null && (url.scheme == 'https' || url.scheme == 'http') && url.host.isNotEmpty;
  if (safe && await launchUrl(url, mode: LaunchMode.externalApplication)) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(safe ? 'Couldn’t open the link. Try again.' : 'This resource has no web link.')),
    );
}
