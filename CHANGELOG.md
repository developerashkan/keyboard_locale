## 0.1.0

First release.

- `KeyboardLanguage.current`, `onChanged` and `available()` read and watch the keyboard language on Android, iOS, Windows, macOS and Linux (IBus and GNOME).
- `KeyboardLanguage.request(tag)` and `reset()` switch the keyboard: the system input source on Windows, macOS and Linux with IBus; Flutter's text fields on iOS; `TextField.hintLocales` on Android.
- `KeyboardLanguageField` gives a text field its own keyboard language while it has focus.
- `KeyboardLanguageDirectionality` and `KeyboardLanguageBuilder` follow the keyboard, for right-to-left input regardless of the app's locale.
- `KeyboardLanguage.capabilities()` reports what the current platform supports. On the web everything reports unknown.
