import 'package:flutter/foundation.dart';

/// Loading and failure state for a provider. A failed load never throws, so a
/// saved change is not reported as failed just because a list didn't refresh.
/// Screens show `LoadError` while [loadFailed] is true.
mixin LoadState on ChangeNotifier {
  int _running = 0;
  final _failed = <String, Future<void> Function()>{};

  bool get isLoading => _running > 0;
  bool get loadFailed => _failed.isNotEmpty;

  /// Runs [fetch]. [what] names the list being loaded, so loading one list
  /// doesn't hide that another failed.
  @protected
  Future<void> load(String what, Future<void> Function() fetch) async {
    _running++;
    _failed.remove(what);
    notifyListeners();
    try {
      await fetch();
    } catch (e) {
      debugPrint('Loading $what failed: $e');
      _failed[what] = fetch;
    } finally {
      _running--;
      notifyListeners();
    }
  }

  /// Runs every load that failed again.
  Future<void> retry() async {
    for (final MapEntry(key: what, value: fetch) in _failed.entries.toList()) {
      await load(what, fetch);
    }
  }

  /// For a screen that can't work without this data: turns a failed load into
  /// an error its own loading code can catch.
  void throwIfLoadFailed() {
    if (loadFailed) throw StateError('Could not load ${_failed.keys.join(', ')}');
  }
}
