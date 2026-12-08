import 'package:flutter/services.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'capabilities.dart';
import 'input_language.dart';

/// The interface each platform implementation of `keyboard_language` provides.
///
/// Apps use `KeyboardLanguage`; implement this only to add or replace a
/// platform (or to fake one in tests).
abstract class KeyboardLanguagePlatform extends PlatformInterface {
  /// Constructs a platform implementation.
  KeyboardLanguagePlatform() : super(token: _token);

  static final Object _token = Object();

  static KeyboardLanguagePlatform _instance = MethodChannelKeyboardLanguage();

  /// The implementation in use.
  static KeyboardLanguagePlatform get instance => _instance;

  /// Sets the implementation. Platform packages and tests call this.
  static set instance(KeyboardLanguagePlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  /// The active keyboard language, or null if unknown.
  Future<InputLanguage?> current();

  /// Emits the keyboard language each time it changes.
  Stream<InputLanguage?> changes();

  /// The keyboards the user has enabled.
  Future<List<InputLanguage>> available();

  /// Activates the input source with this [InputLanguage.id] (desktop) or
  /// language tag (iOS). Returns true if it took effect.
  Future<bool> select(InputLanguage language);

  /// Undoes [select]: restores the input source that was active before the
  /// first select (desktop) or stops overriding the keyboard (iOS).
  Future<void> reset();

  /// What this platform supports.
  Future<KeyboardLanguageCapabilities> capabilities();
}

/// The implementation that talks to native code over platform channels
/// (Android, iOS, macOS, Windows).
class MethodChannelKeyboardLanguage extends KeyboardLanguagePlatform {
  /// The method channel.
  static const methodChannel = MethodChannel('keyboard_language');

  /// The event channel that reports changes.
  static const eventChannel = EventChannel('keyboard_language/changes');

  Stream<InputLanguage?>? _changes;

  @override
  Future<InputLanguage?> current() async => InputLanguage.fromMap(await methodChannel.invokeMethod<Object?>('current'));

  @override
  Stream<InputLanguage?> changes() =>
      _changes ??= eventChannel.receiveBroadcastStream().map(InputLanguage.fromMap).asBroadcastStream();

  @override
  Future<List<InputLanguage>> available() async {
    final list = await methodChannel.invokeListMethod<Object?>('available') ?? const [];
    return list.map(InputLanguage.fromMap).whereType<InputLanguage>().toList();
  }

  @override
  Future<bool> select(InputLanguage language) async =>
      await methodChannel.invokeMethod<bool>('select', language.toMap()) ?? false;

  @override
  Future<void> reset() => methodChannel.invokeMethod<void>('reset');

  @override
  Future<KeyboardLanguageCapabilities> capabilities() async {
    final map = await methodChannel.invokeMapMethod<Object?, Object?>('capabilities');
    return map == null ? KeyboardLanguageCapabilities.none : KeyboardLanguageCapabilities.fromMap(map);
  }
}
