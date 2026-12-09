# keyboard_locale

**Give each Flutter text field its own keyboard language.** Tap the Persian field and the Persian keyboard comes up; tap the email field and it's English again. This plugin also reads the active keyboard language and reports when the user switches it, so a field can turn right-to-left when the keyboard is Arabic, Persian or Hebrew. It has native code for Android, iOS, Windows, macOS and Linux.

[![pub package](https://img.shields.io/pub/v/keyboard_locale.svg)](https://pub.dev/packages/keyboard_locale)
[![CI](https://github.com/developerashkan/keyboard_locale/actions/workflows/ci.yml/badge.svg)](https://github.com/developerashkan/keyboard_locale/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-171717.svg)](LICENSE)

![A bilingual form on Windows. Focusing the Persian field switches the keyboard to Persian and the status line turns to "fa-IR, right to left"; focusing the English field switches back.](https://raw.githubusercontent.com/developerashkan/keyboard_locale/main/doc/hero.gif)

*The example app on Windows, typed with real keystrokes. The Persian field gets Persian letters from the same keys that type English in the next field, and the note field turns right to left while the keyboard is Persian.*

## The problem

Flutter has no API for the keyboard language. Two of its most upvoted text-input issues are about this, and both have been open for years:

- [flutter/flutter#25841](https://github.com/flutter/flutter/issues/25841), *Add a way to detect keyboard language* (2018). People need it to make a field right-to-left when the user types Arabic, whatever the app's locale is.
- [flutter/flutter#99606](https://github.com/flutter/flutter/issues/99606), *Ability to change the keyboard language programmatically* (2022). Vocabulary apps, bilingual forms and kiosks need each field to open with the right keyboard.

Native apps can do both. `keyboard_locale` brings both to Flutter.

## Quick start

```sh
flutter pub add keyboard_locale
```

**A field with its own keyboard language**

```dart
import 'package:keyboard_locale/keyboard_locale.dart';

KeyboardLanguageField(
  language: 'fa',
  builder: (context, hintLocales) => TextField(
    hintLocales: hintLocales, // Android reads the language from here
  ),
)
```

While the field has focus, the keyboard is Persian. When focus leaves, the user's own keyboard comes back. Moving straight from one language field to another switches once and doesn't restore in between.

**A field that follows the keyboard's direction**

```dart
KeyboardLanguageDirectionality(
  child: TextField(), // right to left while the keyboard is Arabic, Persian, Hebrew, Urdu, …
)
```

**Read and watch**

```dart
final lang = await KeyboardLanguage.current;
print(lang?.languageTag);   // fa-IR, en-US, ar, zh-Hans …
print(lang?.isRtl);         // true
print(lang?.displayName);   // Persian

KeyboardLanguage.onChanged.listen((lang) => print('now typing in ${lang?.languageTag}'));

final enabled = await KeyboardLanguage.available(); // the user's keyboards
```

**Switch from code**

```dart
final result = await KeyboardLanguage.request('ar');
switch (result) {
  case KeyboardLanguageRequestResult.switched:     // done
  case KeyboardLanguageRequestResult.useHint:      // Android: set TextField.hintLocales
  case KeyboardLanguageRequestResult.notAvailable: // the user has no Arabic keyboard enabled
  case KeyboardLanguageRequestResult.unsupported:  // web
}
await KeyboardLanguage.reset(); // give the user their keyboard back
```

`request` picks the closest keyboard the user has: `fa-IR` matches a `fa-IR` keyboard first, then `fa`, then any `fa-*`.

## What each platform can do

| | Read | Watch | List enabled | Switch | How |
|---|:-:|:-:|:-:|:-:|---|
| **Android** | ✅ | ✅ | ✅ | ✅ on focus | `InputMethodManager` subtype; switching through [`EditorInfo.hintLocales`](https://developer.android.com/reference/android/view/inputmethod/EditorInfo#hintLocales) |
| **iOS** | ✅ after a field has focus | ✅ | ✅ | ✅ Flutter fields | `UITextInputMode`; switching by giving Flutter's text view a `textInputMode` |
| **Windows** | ✅ | ✅ | ✅ | ✅ system | `GetKeyboardLayout`, `WM_INPUTLANGCHANGE`, `ActivateKeyboardLayout` |
| **macOS** | ✅ | ✅ | ✅ | ✅ system | Text Input Sources: `TISCopyCurrentKeyboardInputSource`, `TISSelectInputSource` |
| **Linux, IBus** | ✅ | ✅ polled | ✅ | ✅ system | `ibus engine` |
| **Linux, GNOME** | ✅ | ✅ polled | ✅ | ❌ | `org.gnome.desktop.input-sources`; GNOME has no public API to switch |
| **Web** | ❌ | ❌ | ❌ | ❌ | Browsers don't expose the keyboard language |

`await KeyboardLanguage.capabilities()` tells your code the same thing at run time.

Only keyboards the user has enabled can be selected. No platform lets an app install a keyboard.

## How switching works

- **Android.** An app can't switch the keyboard, but a text field can tell the keyboard which languages it expects, through `EditorInfo.hintLocales` (API 24+). Flutter passes `TextField.hintLocales` there since 3.32, and `KeyboardLanguageField` fills it in. Gboard and most other keyboards switch to the hinted language when the field gets focus; keyboards that ignore the hint keep their language.
- **iOS.** UIKit shows the keyboard named by the focused view's `textInputMode`, if the user has that keyboard enabled. This is the documented way for a native app to choose a keyboard per text view. Flutter's text view doesn't override it, so the plugin adds an override to Flutter's `FlutterTextInputView` class that returns the requested mode, and reloads the keyboard. Tapping the globe key still works and wins until the next focus.
- **Windows and macOS.** The plugin activates the keyboard layout or input source, as the language bar or input menu would, and remembers the previous one for `reset()`.
- **Linux.** With IBus outside GNOME, `ibus engine <name>`.

## Limitations

- **iOS:** the language is known only once a text field has had focus. The switch applies to Flutter text fields, not to platform views such as a WebView.
- **Android:** the system doesn't announce subtype changes, so they are found by watching the input method settings, with a one-second check as a backstop. Some keyboards report one subtype for all their languages; then the language can't be told apart. A keyboard that has never been set up (Gboard on a fresh emulator, for example) reports no language at all.
- **Linux:** GNOME, Fcitx and KDE without IBus can't be switched from an app. Changes are polled.
- **Web:** no browser API exists. `KeyboardLanguageDirectionality` keeps the ambient direction there; if you need direction on the web, decide it from the text, for example with `Bidi.detectRtlDirectionality` from `package:intl`.

## Tested on CI

Every push runs [CI](.github/workflows/ci.yml) on real platforms. These are integration tests against the native code, not mocks:

- **Windows:** enables a Persian keyboard, switches to it from Dart, checks `WM_INPUTLANGCHANGE` reaches `onChanged`, focuses the example's Persian field, then restores.
- **macOS:** the same with a Persian input source.
- **iOS simulator:** enables an Arabic keyboard, focuses the example's Arabic field and checks that the keyboard UIKit actually shows is Arabic. It saves screenshots as an artifact.
- **Linux:** starts IBus with English and Persian engines and switches between them.
- **Android emulator:** reads and lists the keyboard's subtypes.
- **Web** builds with dart2js and wasm. The oldest supported Flutter, 3.35, builds the Android example.

## Example

[`example/`](example) is a bilingual form: a Persian name, an English name, an Arabic address and a note that follows the keyboard's direction. It also lists your keyboards and shows each change as it happens.

## License

MIT
