import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

extension CacheFor on Ref {
  /// Keep an autoDispose provider's data for [duration] after its last listener leaves, so switching tabs shows
  /// the last result instantly instead of a spinner and a fresh round trip. Invalidation still refetches at once.
  void cacheFor(Duration duration) {
    final link = keepAlive();
    Timer? timer;
    onCancel(() => timer = Timer(duration, link.close));
    onResume(() => timer?.cancel());
    onDispose(() => timer?.cancel());
  }
}
