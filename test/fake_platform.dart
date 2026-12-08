import 'dart:async';

import 'package:keyboard_language/keyboard_language.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class FakePlatform extends KeyboardLanguagePlatform with MockPlatformInterfaceMixin {
  FakePlatform({this.switching = KeyboardSwitching.system, List<InputLanguage>? enabled, InputLanguage? current})
    : enabled = enabled ?? const [en, fa, ar],
      _current = current ?? en;

  static const en = InputLanguage(languageTag: 'en-US', displayName: 'English', id: 'en');
  static const fa = InputLanguage(languageTag: 'fa-IR', displayName: 'Persian', id: 'fa');
  static const ar = InputLanguage(languageTag: 'ar', displayName: 'Arabic', id: 'ar');

  final KeyboardSwitching switching;
  final List<InputLanguage> enabled;
  InputLanguage? _current;
  InputLanguage? _saved;
  final calls = <String>[];
  final _changes = StreamController<InputLanguage?>.broadcast();

  void userSwitches(InputLanguage? l) {
    _current = l;
    _changes.add(l);
  }

  @override
  Future<InputLanguage?> current() async => _current;

  @override
  Stream<InputLanguage?> changes() => _changes.stream;

  @override
  Future<List<InputLanguage>> available() async => enabled;

  @override
  Future<bool> select(InputLanguage language) async {
    calls.add('select ${language.id}');
    _saved ??= _current;
    userSwitches(language);
    return true;
  }

  @override
  Future<void> reset() async {
    calls.add('reset');
    if (_saved != null) userSwitches(_saved);
    _saved = null;
  }

  @override
  Future<KeyboardLanguageCapabilities> capabilities() async =>
      KeyboardLanguageCapabilities(canRead: true, canListen: true, canListAvailable: true, switching: switching);
}
