import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyboard_language/keyboard_language.dart';

import 'fake_platform.dart';

void main() {
  late FakePlatform fake;

  void use(FakePlatform platform) {
    fake = platform;
    KeyboardLanguagePlatform.instance = platform;
    KeyboardLanguage.debugReset();
  }

  setUp(() => use(FakePlatform()));

  group('request', () {
    test('switches to the best matching keyboard', () async {
      expect(await KeyboardLanguage.request('fa'), KeyboardLanguageRequestResult.switched);
      expect(fake.calls, ['select fa']);
      expect((await KeyboardLanguage.current)?.languageTag, 'fa-IR');
    });

    test('reports a language with no keyboard', () async {
      expect(await KeyboardLanguage.request('ja'), KeyboardLanguageRequestResult.notAvailable);
      expect(fake.calls, isEmpty);
    });

    test('tells Android callers to use the hint', () async {
      use(FakePlatform(switching: KeyboardSwitching.hint));
      expect(await KeyboardLanguage.request('fa'), KeyboardLanguageRequestResult.useHint);
      expect(await KeyboardLanguage.request('ja'), KeyboardLanguageRequestResult.notAvailable);
      expect(fake.calls, isEmpty);
    });

    test('trusts the hint when Android lists no subtypes', () async {
      use(FakePlatform(switching: KeyboardSwitching.hint, enabled: const []));
      expect(await KeyboardLanguage.request('ja'), KeyboardLanguageRequestResult.useHint);
    });

    test('is unsupported where switching is impossible', () async {
      use(FakePlatform(switching: KeyboardSwitching.none));
      expect(await KeyboardLanguage.request('fa'), KeyboardLanguageRequestResult.unsupported);
    });

    test('works the same for the iOS focused-field mode', () async {
      use(FakePlatform(switching: KeyboardSwitching.focusedField));
      expect(await KeyboardLanguage.request('ar-SA'), KeyboardLanguageRequestResult.switched);
      expect(fake.calls, ['select ar']);
    });
  });

  test('onChanged drops repeats', () async {
    final seen = <String?>[];
    final sub = KeyboardLanguage.onChanged.listen((l) => seen.add(l?.languageTag));
    fake.userSwitches(FakePlatform.fa);
    fake.userSwitches(FakePlatform.fa);
    fake.userSwitches(FakePlatform.en);
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    expect(seen, ['fa-IR', 'en-US']);
  });

  group('KeyboardLanguageField', () {
    Widget app() => MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            KeyboardLanguageField(
              language: 'fa',
              builder: (context, hints) => TextField(key: const Key('fa'), hintLocales: hints),
            ),
            KeyboardLanguageField(
              language: 'ar',
              builder: (context, hints) => TextField(key: const Key('ar'), hintLocales: hints),
            ),
            const TextField(key: Key('plain')),
          ],
        ),
      ),
    );

    testWidgets('passes hintLocales to the field', (tester) async {
      await tester.pumpWidget(app());
      final field = tester.widget<TextField>(find.byKey(const Key('fa')));
      expect(field.hintLocales, [const Locale('fa')]);
    });

    testWidgets('switches on focus, and resets once focus leaves all fields', (tester) async {
      await tester.pumpWidget(app());
      await tester.tap(find.byKey(const Key('fa')));
      await tester.pumpAndSettle();
      expect(fake.calls, ['select fa']);

      await tester.tap(find.byKey(const Key('ar')));
      await tester.pumpAndSettle();
      expect(fake.calls, ['select fa', 'select ar'], reason: 'no reset between two language fields');

      await tester.tap(find.byKey(const Key('plain')));
      await tester.pumpAndSettle();
      expect(fake.calls, ['select fa', 'select ar', 'reset']);
      expect((await KeyboardLanguage.current)?.languageTag, 'en-US');
    });

    testWidgets('reports the request result', (tester) async {
      final results = <KeyboardLanguageRequestResult>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: KeyboardLanguageField(
              language: 'ja',
              onRequest: results.add,
              builder: (context, hints) => const TextField(key: Key('ja')),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('ja')));
      await tester.pumpAndSettle();
      expect(results, [KeyboardLanguageRequestResult.notAvailable]);
    });

    testWidgets('resets when removed while focused', (tester) async {
      await tester.pumpWidget(app());
      await tester.tap(find.byKey(const Key('fa')));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pumpAndSettle();
      expect(fake.calls.last, 'reset');
    });
  });

  testWidgets('KeyboardLanguageDirectionality follows the keyboard', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: KeyboardLanguageDirectionality(child: TextField(key: Key('t'))),
        ),
      ),
    );
    await tester.pumpAndSettle();
    TextDirection dir() => Directionality.of(tester.element(find.byKey(const Key('t'))));
    expect(dir(), TextDirection.ltr);

    fake.userSwitches(FakePlatform.fa);
    await tester.pumpAndSettle();
    expect(dir(), TextDirection.rtl);

    fake.userSwitches(null);
    await tester.pumpAndSettle();
    expect(dir(), TextDirection.ltr, reason: 'unknown keeps the ambient direction');
  });

  testWidgets('KeyboardLanguageBuilder starts from the current language', (tester) async {
    use(FakePlatform(current: FakePlatform.ar));
    await tester.pumpWidget(
      MaterialApp(home: KeyboardLanguageBuilder(builder: (context, l) => Text(l?.languageTag ?? '-'))),
    );
    await tester.pumpAndSettle();
    expect(find.text('ar'), findsOneWidget);
  });
}
