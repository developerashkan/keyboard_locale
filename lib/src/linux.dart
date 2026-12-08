import 'dart:async';
import 'dart:io';

import 'capabilities.dart';
import 'input_language.dart';
import 'linux_sources.dart';
import 'platform_interface.dart';

/// Runs a command and returns its standard output, or null if it failed or
/// isn't installed.
typedef LinuxCommandRunner = Future<String?> Function(String executable, List<String> arguments);

Future<String?> _run(String executable, List<String> arguments) async {
  try {
    final r = await Process.run(executable, arguments);
    return r.exitCode == 0 ? (r.stdout as String).trim() : null;
  } on ProcessException {
    return null;
  }
}

/// The Linux implementation.
///
/// - **GNOME** (`org.gnome.desktop.input-sources`): reads the active source
///   and the user's sources. GNOME has no public API to switch the source, so
///   switching is not supported.
/// - **IBus** on other desktops: reads, lists and switches IBus engines.
/// - Anything else (Fcitx, KDE without IBus, plain XKB): nothing is reported.
///
/// Changes are found by polling, because neither GNOME nor IBus offers a
/// change signal that works without a D-Bus client.
class KeyboardLanguageLinux extends KeyboardLanguagePlatform {
  /// Creates the Linux implementation. [run] and [desktop] are for tests.
  KeyboardLanguageLinux({
    LinuxCommandRunner? run,
    String? desktop,
    this.pollInterval = const Duration(milliseconds: 700),
  }) : _runCommand = run ?? _run,
       _desktop = desktop ?? Platform.environment['XDG_CURRENT_DESKTOP'] ?? '';

  /// Registers this class as the implementation. Called by Flutter.
  static void registerWith() => KeyboardLanguagePlatform.instance = KeyboardLanguageLinux();

  final LinuxCommandRunner _runCommand;
  final String _desktop;

  /// How often [changes] checks for a new keyboard language.
  final Duration pollInterval;

  Future<String>? _backend;
  String? _previousEngine;
  StreamController<InputLanguage?>? _controller;
  Future<void> Function()? _check;

  Future<String> _detect() => _backend ??= () async {
    final sources = await _runCommand('gsettings', ['get', 'org.gnome.desktop.input-sources', 'sources']);
    if (_desktop.toUpperCase().contains('GNOME') && sources != null && parseGnomeSources(sources).isNotEmpty) {
      return 'gnome';
    }
    if (await _runCommand('ibus', ['engine']) != null) return 'ibus';
    return 'none';
  }();

  InputLanguage _fromGnome(GnomeSource s) =>
      InputLanguage(languageTag: languageOfGnomeSource(s), displayName: s.name, id: '${s.type}:${s.name}');

  InputLanguage _fromEngine(String e) => InputLanguage(languageTag: languageOfIbusEngine(e), displayName: e, id: e);

  @override
  Future<InputLanguage?> current() async {
    switch (await _detect()) {
      case 'gnome':
        final mru = await _runCommand('gsettings', ['get', 'org.gnome.desktop.input-sources', 'mru-sources']);
        var list = mru == null ? const <GnomeSource>[] : parseGnomeSources(mru);
        if (list.isEmpty) {
          final all = await _runCommand('gsettings', ['get', 'org.gnome.desktop.input-sources', 'sources']);
          list = all == null ? const [] : parseGnomeSources(all);
        }
        return list.isEmpty ? null : _fromGnome(list.first);
      case 'ibus':
        final engine = await _runCommand('ibus', ['engine']);
        return engine == null || engine.isEmpty ? null : _fromEngine(engine);
      default:
        return null;
    }
  }

  @override
  Stream<InputLanguage?> changes() {
    final c = _controller ??= () {
      Timer? timer;
      InputLanguage? last;
      var first = true;
      late final StreamController<InputLanguage?> ctrl;
      Future<void> tick() async {
        final now = await current();
        if (first || now != last) {
          first = false;
          last = now;
          if (!ctrl.isClosed && ctrl.hasListener) ctrl.add(now);
        }
      }

      _check = tick;
      ctrl = StreamController<InputLanguage?>.broadcast(
        onListen: () {
          first = true;
          tick();
          timer = Timer.periodic(pollInterval, (_) => tick());
        },
        onCancel: () => timer?.cancel(),
      );
      return ctrl;
    }();
    return c.stream;
  }

  @override
  Future<List<InputLanguage>> available() async {
    switch (await _detect()) {
      case 'gnome':
        final all = await _runCommand('gsettings', ['get', 'org.gnome.desktop.input-sources', 'sources']);
        return all == null ? const [] : parseGnomeSources(all).map(_fromGnome).toList();
      case 'ibus':
        var out = await _runCommand('ibus', ['read-config']);
        var engines = out == null ? const <String>[] : parseIbusEngineList(out);
        if (engines.isEmpty) {
          out = await _runCommand('gsettings', ['get', 'org.freedesktop.ibus.general', 'preload-engines']);
          engines = out == null ? const [] : parseIbusEngineList(out);
        }
        return engines.map(_fromEngine).toList();
      default:
        return const [];
    }
  }

  // Reports a switch made from code at once instead of at the next poll.
  Future<void> _checkNow() async {
    if (_controller?.hasListener ?? false) await _check?.call();
  }

  @override
  Future<bool> select(InputLanguage language) async {
    if (await _detect() != 'ibus' || language.id == null) return false;
    _previousEngine ??= await _runCommand('ibus', ['engine']);
    if (await _runCommand('ibus', ['engine', language.id!]) == null) return false;
    final switched = await _runCommand('ibus', ['engine']) == language.id;
    await _checkNow();
    return switched;
  }

  @override
  Future<void> reset() async {
    final previous = _previousEngine;
    _previousEngine = null;
    if (previous != null && previous.isNotEmpty && await _detect() == 'ibus') {
      await _runCommand('ibus', ['engine', previous]);
      await _checkNow();
    }
  }

  @override
  Future<KeyboardLanguageCapabilities> capabilities() async {
    final backend = await _detect();
    if (backend == 'none') return KeyboardLanguageCapabilities.none;
    return KeyboardLanguageCapabilities(
      canRead: true,
      canListen: true,
      canListAvailable: true,
      switching: backend == 'ibus' ? KeyboardSwitching.system : KeyboardSwitching.none,
      backend: backend,
    );
  }
}
