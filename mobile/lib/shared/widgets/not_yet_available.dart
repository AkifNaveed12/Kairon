import 'package:flutter/material.dart';

/// shortcut: stands in for actions whose backend or screen isn't built yet; delete each call as the feature lands.
void showNotYetAvailable(BuildContext context, String what) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$what isn’t available yet.')));
}
