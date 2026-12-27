import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';

/// Asks Android to check a fingerprint, or a face where the phone allows it.
/// The app never sees the fingerprint, only whether it matched.
class Fingerprint {
  const Fingerprint();

  /// Replaced in tests.
  static Fingerprint instance = const Fingerprint();

  /// Whether this phone has one saved that apps can use.
  Future<bool> isReady() async {
    try {
      return (await LocalAuthentication().getAvailableBiometrics()).isNotEmpty;
    } catch (e) {
      debugPrint('Looking for a fingerprint failed: $e');
      return false;
    }
  }

  /// Whether it matched. Also false when the user chose the PIN instead, or the
  /// phone refused after too many tries.
  Future<bool> check({required String reason, required String cancel}) async {
    try {
      return await LocalAuthentication().authenticate(
        localizedReason: reason,
        biometricOnly: true,
        authMessages: [AndroidAuthMessages(signInTitle: reason, signInHint: '', cancelButton: cancel)],
      );
    } catch (e) {
      debugPrint('Checking a fingerprint failed: $e');
      return false;
    }
  }
}
