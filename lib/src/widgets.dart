import 'dart:async';

import 'package:flutter/widgets.dart';

import 'capabilities.dart';
import 'input_language.dart';
import 'keyboard_language.dart';

/// Builds a text field that has its own keyboard language.
///
/// While any text field inside it has focus, the keyboard is switched to
/// [language]; when focus leaves, the user's keyboard comes back.
///
/// ```dart
/// KeyboardLanguageField(
///   language: 'fa',
///   builder: (context, hintLocales) => TextField(hintLocales: hintLocales),
/// )
/// ```
///
/// Pass `hintLocales` to the text field: Android uses it, because there the
/// keyboard reads the language from the field when it gets focus. The other
/// platforms are switched from native code.
class KeyboardLanguageField extends StatefulWidget {
  /// Creates a field with its own keyboard language.
  const KeyboardLanguageField({
    super.key,
    required this.language,
    required this.builder,
    this.resetOnBlur = true,
    this.onRequest,
  });

  /// The BCP-47 language tag to type in: `fa`, `ar`, `en-US`, `ja`.
  final String language;

  /// Builds the text field. Give `hintLocales` to its `hintLocales`.
  final Widget Function(BuildContext context, List<Locale> hintLocales) builder;

  /// Whether to restore the user's keyboard when focus leaves the field.
  final bool resetOnBlur;

  /// Called with the result of each request, for example to tell the user
  /// to enable a keyboard when the result is
  /// [KeyboardLanguageRequestResult.notAvailable].
  final ValueChanged<KeyboardLanguageRequestResult>? onRequest;

  @override
  State<KeyboardLanguageField> createState() => _KeyboardLanguageFieldState();
}

class _KeyboardLanguageFieldState extends State<KeyboardLanguageField> {
  // How many KeyboardLanguageFields hold focus. Moving from one field to the
  // next blurs the first before focusing the second, so the reset waits a
  // turn of the event loop and is skipped if another field took focus.
  static int _focused = 0;
  bool _hasFocus = false;

  Future<void> _onFocusChange(bool hasFocus) async {
    if (hasFocus == _hasFocus) return;
    _hasFocus = hasFocus;
    if (hasFocus) {
      _focused++;
      final result = await KeyboardLanguage.request(widget.language);
      widget.onRequest?.call(result);
    } else {
      _focused--;
      if (widget.resetOnBlur) {
        Timer.run(() {
          if (_focused == 0) unawaited(KeyboardLanguage.reset());
        });
      }
    }
  }

  @override
  void dispose() {
    if (_hasFocus) {
      _hasFocus = false;
      _focused--;
      if (widget.resetOnBlur && _focused == 0) unawaited(KeyboardLanguage.reset());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: _onFocusChange,
    child: widget.builder(context, KeyboardLanguage.hintLocales(widget.language)),
  );
}

/// Rebuilds when the keyboard language changes.
///
/// `language` is null until it is known, and stays null on platforms that
/// can't read it (web).
class KeyboardLanguageBuilder extends StatefulWidget {
  /// Creates a builder.
  const KeyboardLanguageBuilder({super.key, required this.builder});

  /// Builds the widget for the current keyboard language.
  final Widget Function(BuildContext context, InputLanguage? language) builder;

  @override
  State<KeyboardLanguageBuilder> createState() => _KeyboardLanguageBuilderState();
}

class _KeyboardLanguageBuilderState extends State<KeyboardLanguageBuilder> {
  InputLanguage? _language;
  StreamSubscription<InputLanguage?>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = KeyboardLanguage.onChanged.listen(_set, onError: (Object _) {});
    KeyboardLanguage.current.then((l) {
      if (_language == null) _set(l);
    }, onError: (Object _) {});
  }

  void _set(InputLanguage? language) {
    if (mounted && language != _language) setState(() => _language = language);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _language);
}

/// Sets the text direction of [child] from the keyboard language: right to
/// left while the user types with an Arabic, Persian, Hebrew or Urdu keyboard,
/// left to right otherwise. Until the language is known (and on web), the
/// ambient direction is kept.
///
/// This is what flutter/flutter#25841 asks for: a field that follows the
/// keyboard, not the app's locale.
class KeyboardLanguageDirectionality extends StatelessWidget {
  /// Wraps [child] in a [Directionality] that follows the keyboard.
  const KeyboardLanguageDirectionality({super.key, required this.child});

  /// The widget whose direction follows the keyboard, usually a text field.
  final Widget child;

  @override
  Widget build(BuildContext context) => KeyboardLanguageBuilder(
    builder: (context, language) =>
        Directionality(textDirection: language?.textDirection ?? Directionality.of(context), child: child),
  );
}
