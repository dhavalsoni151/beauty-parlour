import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../models/brand.dart';
import '../utils/logo_image.dart';
import 'demo_mode.dart';

enum HomeIconState { added, possible, unsupported }

/// The parlour's logo outside the app: on reminders, on the home screen widget,
/// and as an icon on the home screen. The Android side is in LogoShortcut.kt.
class ParlourIcon {
  ParlourIcon._();
  static final instance = ParlourIcon._();

  static const _channel = MethodChannel('beauty_parlour/phone');

  /// The last change, so that two quick ones are saved in their order.
  Future<void> _work = Future.value();

  Future<File> _file() async =>
      File('${(await getApplicationSupportDirectory()).path}/parlour_logo.png'); // also in TodayWidget.kt

  /// Where the logo is for Android to read, or null when it has no such place.
  /// The file is only there while the parlour has a logo.
  Future<String?> logoPath() async {
    try {
      return (await _file()).path;
    } catch (_) {
      return null;
    }
  }

  /// Shows the logo and name of [brand] from now on. A failure only leaves the
  /// old ones, so it is not shown to the user.
  Future<void> update(Brand brand) => _work = _work.then((_) async {
        try {
          final logo = await _logoOf(brand);
          final file = await _file();
          if (logo == null) {
            if (await file.exists()) await file.delete();
          } else if (!await file.exists() || !listEquals(await file.readAsBytes(), logo)) {
            // Android may read it at any moment, so it is never half written.
            final next = File('${file.path}.new');
            await next.writeAsBytes(logo, flush: true);
            await next.rename(file.path);
          }
          if (await state() != HomeIconState.added) return;
          await _channel.invokeMethod<bool>('updateShortcut', await _shortcut(brand, logo));
        } on MissingPluginException {
          // Not on a phone.
        } catch (e) {
          debugPrint('Updating the logo outside the app failed: $e');
        }
      });

  /// Whether the home screen has the parlour's icon, or can have it.
  Future<HomeIconState> state() async {
    if (demoMode.value) return HomeIconState.unsupported;
    try {
      final state = await _channel.invokeMethod<String>('shortcutState');
      return HomeIconState.values.asNameMap()[state] ?? HomeIconState.unsupported;
    } catch (_) {
      return HomeIconState.unsupported;
    }
  }

  /// Android then asks the user whether to add it. Returns false when this
  /// phone can't.
  Future<bool> add(Brand brand) async =>
      await _channel.invokeMethod<bool>(
          'addShortcut', await _shortcut(brand, await _logoOf(brand))) ??
      false;

  Future<Map<String, Object?>> _shortcut(Brand brand, Uint8List? logo) async =>
      {'name': brand.name, 'icon': logo == null ? null : await homeIcon(logo)};

  Future<Uint8List?> _logoOf(Brand brand) async {
    final asset = brand.logoAsset;
    if (brand.logo != null || asset == null) return brand.logo;
    return Uint8List.sublistView(await rootBundle.load(asset));
  }
}
