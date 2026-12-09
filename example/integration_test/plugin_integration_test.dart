// Runs against the real native code on each platform.
//
// CI enables a second keyboard (Persian or Arabic) first and passes it as
// KL_SECOND, so the switch tests are strict there. Run locally without it and
// the switch tests are skipped unless a second keyboard happens to be enabled.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:keyboard_locale/keyboard_locale.dart';
import 'package:keyboard_locale_example/main.dart';

const second = String.fromEnvironment('KL_SECOND');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('reports capabilities that match the platform', (tester) async {
    final caps = await KeyboardLanguage.capabilities();
    debugPrint('capabilities: $caps');
    if (kIsWeb) {
      expect(caps.switching, KeyboardSwitching.none);
    } else if (Platform.isAndroid) {
      expect(caps.switching, KeyboardSwitching.hint);
      expect(caps.canRead, isTrue);
    } else if (Platform.isIOS) {
      expect(
        caps.switching,
        KeyboardSwitching.focusedField,
        reason: 'FlutterTextInputView override installed',
      );
    } else if (Platform.isWindows || Platform.isMacOS) {
      expect(caps.switching, KeyboardSwitching.system);
      expect(caps.canRead && caps.canListen && caps.canListAvailable, isTrue);
    }
  });

  testWidgets('reads the current keyboard and the enabled ones', (
    tester,
  ) async {
    if (!kIsWeb && (Platform.isIOS || Platform.isAndroid)) {
      // Mobile keyboards report their language once they have been shown,
      // and Gboard registers its languages on first use.
      await _focusPlainField(tester);
    }
    final available = await KeyboardLanguage.available();
    final current = await KeyboardLanguage.current;
    debugPrint('current: $current');
    debugPrint('available: $available');
    if (!kIsWeb && (Platform.isWindows || Platform.isMacOS)) {
      expect(current, isNotNull);
      expect(available, isNotEmpty);
      expect(available.map((l) => l.id), contains(current!.id));
    }
    if (!kIsWeb && (Platform.isIOS || Platform.isAndroid)) {
      expect(current, isNotNull);
      expect(available, isNotEmpty);
    }
    for (final l in available) {
      expect(l.languageTag, isNotEmpty);
      expect(l.locale.languageCode, l.languageCode);
    }
  });

  testWidgets('switches the system keyboard and restores it (desktop)', (
    tester,
  ) async {
    final caps = await KeyboardLanguage.capabilities();
    if (caps.switching != KeyboardSwitching.system) return;
    final before = (await KeyboardLanguage.current)!;
    final available = await KeyboardLanguage.available();
    final other = second.isNotEmpty
        ? bestInputLanguageMatch(second, available)
        : available
              .where((l) => l.languageCode != before.languageCode)
              .firstOrNull;
    if (second.isNotEmpty) {
      expect(other, isNotNull, reason: '$second keyboard was enabled by CI');
    }
    if (other == null) {
      markTestSkipped('only one keyboard is enabled');
      return;
    }

    final changes = <InputLanguage?>[];
    final sub = KeyboardLanguage.onChanged.listen(changes.add);
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      await KeyboardLanguage.request(other.languageTag),
      KeyboardLanguageRequestResult.switched,
    );
    expect((await KeyboardLanguage.current)?.languageCode, other.languageCode);

    await KeyboardLanguage.reset();
    expect((await KeyboardLanguage.current)?.id, before.id);

    await tester.pump(const Duration(milliseconds: 500));
    await sub.cancel();
    debugPrint('changes: $changes');
    expect(changes.map((l) => l?.languageCode), contains(other.languageCode));
  });

  testWidgets(
    'a KeyboardLanguageField switches on focus and restores on blur',
    (tester) async {
      final caps = await KeyboardLanguage.capabilities();
      final available = await KeyboardLanguage.available();
      final target = second.isNotEmpty ? second : 'fa';
      final match = bestInputLanguageMatch(target, available);
      final canSwitch =
          caps.switching == KeyboardSwitching.system ||
          caps.switching == KeyboardSwitching.focusedField;
      if (!canSwitch || match == null) {
        if (second.isNotEmpty && canSwitch) {
          fail('$second keyboard was enabled by CI but is not listed');
        }
        markTestSkipped('no $target keyboard, or this platform cannot switch');
        return;
      }
      // The keyboard of a field without a language: the user's own.
      await _focusPlainField(tester);
      final before = await KeyboardLanguage.current;
      debugPrint('plain field, keyboard: $before');

      final field = find.byKey(Key('field-${match.languageCode}'));
      expect(
        field,
        findsOneWidget,
        reason: 'the example has a ${match.languageCode} field',
      );

      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      await tester.tap(field);
      await _settle(tester);
      final during = await KeyboardLanguage.current;
      debugPrint('focused ${match.languageCode} field, keyboard: $during');
      expect(during?.languageCode, match.languageCode);

      // Back to the plain field: the user's keyboard must come back.
      await _tapPlainField(tester);
      await _settle(tester);
      await _settle(tester);
      final after = await KeyboardLanguage.current;
      debugPrint('back in the plain field, keyboard: $after');
      expect(after?.languageCode, before?.languageCode);
      if (caps.switching == KeyboardSwitching.system) {
        expect(after?.id, before?.id);
      }
    },
  );
}

// The note field is below the fold on a phone; scroll to it first.
Future<void> _tapPlainField(WidgetTester tester) async {
  final field = find.byKey(const Key('field-auto'));
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.tap(field);
}

Future<void> _focusPlainField(WidgetTester tester) async {
  await tester.pumpWidget(const ExampleApp());
  await tester.pumpAndSettle();
  await _tapPlainField(tester);
  await _settle(tester);
  await _settle(tester);
}

// Lets native focus, the keyboard and the platform channels catch up.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 800)),
  );
  await tester.pump();
}
