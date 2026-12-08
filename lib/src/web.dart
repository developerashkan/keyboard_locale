import 'package:flutter_web_plugins/flutter_web_plugins.dart';

import 'capabilities.dart';
import 'input_language.dart';
import 'platform_interface.dart';

/// The web implementation.
///
/// Browsers don't tell a page which keyboard language is active, and can't
/// switch it, so everything here reports "unknown". The API is the same as on
/// other platforms, so shared code needs no `kIsWeb` checks.
/// `KeyboardLanguageDirectionality` keeps the ambient direction on the web.
class KeyboardLanguageWeb extends KeyboardLanguagePlatform {
  /// Registers this class as the implementation. Called by Flutter.
  static void registerWith(Registrar registrar) => KeyboardLanguagePlatform.instance = KeyboardLanguageWeb();

  @override
  Future<InputLanguage?> current() async => null;

  @override
  Stream<InputLanguage?> changes() => const Stream.empty();

  @override
  Future<List<InputLanguage>> available() async => const [];

  @override
  Future<bool> select(InputLanguage language) async => false;

  @override
  Future<void> reset() async {}

  @override
  Future<KeyboardLanguageCapabilities> capabilities() async => const KeyboardLanguageCapabilities(
    canRead: false,
    canListen: false,
    canListAvailable: false,
    switching: KeyboardSwitching.none,
    backend: 'web',
  );
}
