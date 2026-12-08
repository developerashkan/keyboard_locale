import 'dart:async';

import 'package:flutter/widgets.dart';

import 'capabilities.dart';
import 'input_language.dart';
import 'platform_interface.dart';

/// Reads, watches and switches the keyboard (input) language.
///
/// ```dart
/// final lang = await KeyboardLanguage.current;  // fa-IR, en-US, ar …
/// KeyboardLanguage.onChanged.listen((lang) => print(lang?.languageTag));
/// await KeyboardLanguage.request('fa');         // switch to Persian
/// ```
///
/// To give one text field its own keyboard language, use
/// `KeyboardLanguageField`.
abstract final class KeyboardLanguage {
  static KeyboardLanguagePlatform get _platform => KeyboardLanguagePlatform.instance;

  static KeyboardLanguageCapabilities? _capabilities;

  /// The active keyboard language, or null when the platform can't tell.
  ///
  /// On iOS the language is known once a text field has had focus; on web it
  /// is always null, because browsers don't expose it.
  static Future<InputLanguage?> get current => _platform.current();

  /// Emits the keyboard language each time the user switches it.
  static Stream<InputLanguage?> get onChanged => _platform.changes().distinct();

  /// The keyboards the user has enabled, in system order.
  static Future<List<InputLanguage>> available() => _platform.available();

  /// What this platform supports. The result is cached.
  static Future<KeyboardLanguageCapabilities> capabilities() async => _capabilities ??= await _platform.capabilities();

  /// Asks for the keyboard in [languageTag] (`fa`, `ar-SA`, `en`): the best
  /// matching keyboard the user has enabled.
  ///
  /// - Windows, macOS, Linux (IBus): switches the system input source.
  /// - iOS: the focused Flutter text field, and the next ones, show that
  ///   keyboard until [reset].
  /// - Android: returns [KeyboardLanguageRequestResult.useHint]; set
  ///   `TextField.hintLocales` to [hintLocales] instead.
  /// - Web: returns [KeyboardLanguageRequestResult.unsupported].
  static Future<KeyboardLanguageRequestResult> request(String languageTag) async {
    final caps = await capabilities();
    switch (caps.switching) {
      case KeyboardSwitching.none:
        return KeyboardLanguageRequestResult.unsupported;
      case KeyboardSwitching.hint:
        if (caps.canListAvailable) {
          final enabled = await available();
          if (enabled.isNotEmpty && bestInputLanguageMatch(languageTag, enabled) == null) {
            return KeyboardLanguageRequestResult.notAvailable;
          }
        }
        return KeyboardLanguageRequestResult.useHint;
      case KeyboardSwitching.focusedField:
      case KeyboardSwitching.system:
        final match = bestInputLanguageMatch(languageTag, await available());
        if (match == null) return KeyboardLanguageRequestResult.notAvailable;
        return await _platform.select(match)
            ? KeyboardLanguageRequestResult.switched
            : KeyboardLanguageRequestResult.notAvailable;
    }
  }

  /// Undoes [request]: restores the keyboard the user had before the first
  /// request (desktop), or stops choosing the keyboard for text fields (iOS).
  static Future<void> reset() => _platform.reset();

  /// The value for `TextField.hintLocales` that asks Android keyboards for
  /// [languageTag]. Other platforms ignore it.
  static List<Locale> hintLocales(String languageTag) {
    final tag = normalizeLanguageTag(languageTag);
    return tag == null ? const [] : [localeFromLanguageTag(tag)];
  }

  /// Clears the cached [capabilities]. For tests.
  @visibleForTesting
  static void debugReset() => _capabilities = null;
}
