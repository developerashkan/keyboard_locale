@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:keyboard_language/keyboard_language.dart' hide KeyboardLanguageLinux;
import 'package:keyboard_language/src/linux.dart';
import 'package:keyboard_language/src/linux_sources.dart';

/// A fake shell: maps "cmd args" to output; anything else fails.
class FakeShell {
  FakeShell(this.outputs);
  final Map<String, String> outputs;
  final calls = <String>[];

  Future<String?> call(String exe, List<String> args) async {
    final key = [exe, ...args].join(' ');
    calls.add(key);
    if (key.startsWith('ibus engine ') && outputs.containsKey('ibus engine')) {
      outputs['ibus engine'] = args[1];
      return '';
    }
    return outputs[key];
  }
}

void main() {
  group('parsing', () {
    test('IBus engine names', () {
      expect(languageOfIbusEngine('xkb:ir::fas'), 'fa-IR');
      expect(languageOfIbusEngine('xkb:us::eng'), 'en-US');
      expect(languageOfIbusEngine('xkb:ara::ara'), 'ar');
      expect(languageOfIbusEngine('xkb:il::heb'), 'he-IL');
      expect(languageOfIbusEngine('xkb:ca:eng:eng'), 'en');
      expect(languageOfIbusEngine('m17n:fa:isiri'), 'fa');
      expect(languageOfIbusEngine('mozc-jp'), 'ja');
      expect(languageOfIbusEngine('hangul'), 'ko');
      expect(languageOfIbusEngine('libpinyin'), 'zh-CN');
      expect(languageOfIbusEngine('something-new'), 'und');
    });

    test('GNOME sources', () {
      final sources = parseGnomeSources(
        "[('xkb', 'us'), ('xkb', 'ir'), ('ibus', 'mozc-jp'), ('xkb', 'de+nodeadkeys')]",
      );
      expect(sources.map((s) => '${s.type}:${s.name}'), ['xkb:us', 'xkb:ir', 'ibus:mozc-jp', 'xkb:de+nodeadkeys']);
      expect(sources.map(languageOfGnomeSource), ['en-US', 'fa-IR', 'ja', 'de-DE']);
      expect(parseGnomeSources('@a(ss) []'), isEmpty);
    });

    test('GNOME source to IBus engine', () {
      const engines = ['xkb:us::eng', 'xkb:ir::fas', 'xkb:de:nodeadkeys:ger'];
      expect(ibusEngineForGnomeSource((type: 'xkb', name: 'ir'), engines), 'xkb:ir::fas');
      expect(ibusEngineForGnomeSource((type: 'xkb', name: 'de+nodeadkeys'), engines), 'xkb:de:nodeadkeys:ger');
      expect(ibusEngineForGnomeSource((type: 'ibus', name: 'mozc-jp'), engines), 'mozc-jp');
      expect(ibusEngineForGnomeSource((type: 'xkb', name: 'fr'), engines), isNull);
    });

    test('IBus engine lists', () {
      expect(parseIbusEngineList("engine_order: []\npreload-engines: ['xkb:us::eng', 'xkb:ir::fas']\n"), [
        'xkb:us::eng',
        'xkb:ir::fas',
      ]);
      expect(parseIbusEngineList("['xkb:us::eng', 'hangul']"), ['xkb:us::eng', 'hangul']);
    });
  });

  group('KeyboardLanguageLinux', () {
    test('GNOME: reads the most recent source and lists all, cannot switch', () async {
      final shell = FakeShell({
        'gsettings get org.gnome.desktop.input-sources sources': "[('xkb', 'us'), ('xkb', 'ir')]",
        'gsettings get org.gnome.desktop.input-sources mru-sources': "[('xkb', 'ir'), ('xkb', 'us')]",
      });
      final linux = KeyboardLanguageLinux(run: shell.call, desktop: 'ubuntu:GNOME');
      expect((await linux.current())?.languageTag, 'fa-IR');
      expect((await linux.available()).map((l) => l.languageTag), ['en-US', 'fa-IR']);
      final caps = await linux.capabilities();
      expect(caps.backend, 'gnome');
      expect(caps.switching, KeyboardSwitching.none);
      expect(await linux.select(const InputLanguage(languageTag: 'en-US', id: 'xkb:us')), isFalse);
    });

    test('IBus: reads, lists, switches and restores', () async {
      final shell = FakeShell({
        'ibus engine': 'xkb:us::eng',
        'ibus read-config': "preload-engines: ['xkb:us::eng', 'xkb:ara::ara']",
      });
      final linux = KeyboardLanguageLinux(run: shell.call, desktop: 'XFCE');
      expect((await linux.capabilities()).switching, KeyboardSwitching.system);
      expect((await linux.current())?.languageTag, 'en-US');
      final available = await linux.available();
      expect(available.map((l) => l.id), ['xkb:us::eng', 'xkb:ara::ara']);

      KeyboardLanguagePlatform.instance = linux;
      KeyboardLanguage.debugReset();
      expect(await KeyboardLanguage.request('ar'), KeyboardLanguageRequestResult.switched);
      expect((await linux.current())?.languageTag, 'ar');
      await KeyboardLanguage.reset();
      expect((await linux.current())?.languageTag, 'en-US');
    });

    test('IBus: reports switches by polling', () async {
      final shell = FakeShell({'ibus engine': 'xkb:us::eng'});
      final linux = KeyboardLanguageLinux(
        run: shell.call,
        desktop: 'KDE',
        pollInterval: const Duration(milliseconds: 10),
      );
      final seen = <String?>[];
      final sub = linux.changes().listen((l) => seen.add(l?.languageTag));
      await Future<void>.delayed(const Duration(milliseconds: 40));
      shell.outputs['ibus engine'] = 'xkb:il::heb';
      await Future<void>.delayed(const Duration(milliseconds: 40));
      await sub.cancel();
      expect(seen, ['en-US', 'he-IL']);
    });

    test('nothing installed: reports nothing', () async {
      final linux = KeyboardLanguageLinux(run: FakeShell({}).call, desktop: '');
      expect(await linux.capabilities(), KeyboardLanguageCapabilities.none);
      expect(await linux.current(), isNull);
      expect(await linux.available(), isEmpty);
    });
  });
}
