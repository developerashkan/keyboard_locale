import 'package:flutter/foundation.dart';

/// How a platform can change the keyboard language.
enum KeyboardSwitching {
  /// It can't. (Web, and Linux without IBus.)
  none,

  /// Android: the app can't switch the keyboard, but a text field can ask the
  /// keyboard for a language through `TextField.hintLocales` when it gets
  /// focus. Gboard and most other keyboards follow the hint.
  hint,

  /// iOS: Flutter's text fields report the requested language as their
  /// preferred keyboard, and the system shows that keyboard if the user has it
  /// enabled. Only affects text input in this app.
  focusedField,

  /// Windows, macOS and Linux with IBus: the app switches the system input
  /// source.
  system,
}

/// What `KeyboardLanguage` can do on the current platform.
@immutable
class KeyboardLanguageCapabilities {
  /// Creates a capability set.
  const KeyboardLanguageCapabilities({
    required this.canRead,
    required this.canListen,
    required this.canListAvailable,
    required this.switching,
    this.backend,
  });

  /// Parses the map the native side sends.
  factory KeyboardLanguageCapabilities.fromMap(Map<Object?, Object?> map) => KeyboardLanguageCapabilities(
    canRead: map['read'] == true,
    canListen: map['listen'] == true,
    canListAvailable: map['available'] == true,
    switching: KeyboardSwitching.values.firstWhere(
      (s) => s.name == map['switching'],
      orElse: () => KeyboardSwitching.none,
    ),
    backend: map['backend'] as String?,
  );

  /// A platform where nothing is possible.
  static const none = KeyboardLanguageCapabilities(
    canRead: false,
    canListen: false,
    canListAvailable: false,
    switching: KeyboardSwitching.none,
  );

  /// `KeyboardLanguage.current` returns the active keyboard language.
  final bool canRead;

  /// `KeyboardLanguage.onChanged` reports when the user switches.
  final bool canListen;

  /// `KeyboardLanguage.available()` lists the user's enabled keyboards.
  final bool canListAvailable;

  /// How the keyboard language can be changed from the app.
  final KeyboardSwitching switching;

  /// The system service in use, for diagnostics: `ibus`, `gnome`, `tis`,
  /// `imm`, `uikit`, `win32`.
  final String? backend;

  @override
  bool operator ==(Object other) =>
      other is KeyboardLanguageCapabilities &&
      other.canRead == canRead &&
      other.canListen == canListen &&
      other.canListAvailable == canListAvailable &&
      other.switching == switching &&
      other.backend == backend;

  @override
  int get hashCode => Object.hash(canRead, canListen, canListAvailable, switching, backend);

  @override
  String toString() =>
      'KeyboardLanguageCapabilities(read: $canRead, listen: $canListen, available: $canListAvailable, '
      'switching: ${switching.name}${backend == null ? '' : ', backend: $backend'})';
}

/// The outcome of `KeyboardLanguage.request`.
enum KeyboardLanguageRequestResult {
  /// The keyboard language was changed (Windows, macOS, Linux), or will be
  /// used by the focused and next focused Flutter text field (iOS).
  switched,

  /// Android: the app can't switch the keyboard itself. Pass
  /// `KeyboardLanguage.hintLocales(tag)` to the text field's `hintLocales`
  /// (or use `KeyboardLanguageField`, which does it) and the keyboard switches
  /// when the field gets focus.
  useHint,

  /// The user has no keyboard for this language enabled.
  notAvailable,

  /// This platform can't change the keyboard language.
  unsupported,
}
