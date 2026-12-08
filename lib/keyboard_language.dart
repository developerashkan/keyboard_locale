/// Read, watch and switch the keyboard (input) language from Flutter, and give
/// each text field its own keyboard language.
library;

export 'src/capabilities.dart';
export 'src/input_language.dart'
    show InputLanguage, bestInputLanguageMatch, isRtlLanguageTag, localeFromLanguageTag, normalizeLanguageTag;
export 'src/keyboard_language.dart';
export 'src/linux_stub.dart' if (dart.library.io) 'src/linux.dart';
export 'src/platform_interface.dart';
export 'src/widgets.dart';
