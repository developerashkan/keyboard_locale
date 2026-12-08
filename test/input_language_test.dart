import 'dart:ui';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyboard_language/keyboard_language.dart';

void main() {
  group('normalizeLanguageTag', () {
    test('turns platform spellings into BCP-47', () {
      expect(normalizeLanguageTag('en_US'), 'en-US');
      expect(normalizeLanguageTag('FA-ir'), 'fa-IR');
      expect(normalizeLanguageTag('zh-hans-cn'), 'zh-Hans-CN');
      expect(normalizeLanguageTag('es-419'), 'es-419');
      expect(normalizeLanguageTag(' ar '), 'ar');
    });

    test('maps legacy codes', () {
      expect(normalizeLanguageTag('iw-IL'), 'he-IL');
      expect(normalizeLanguageTag('in'), 'id');
    });

    test('drops keyboards that are not a language', () {
      expect(normalizeLanguageTag('emoji'), isNull);
      expect(normalizeLanguageTag('dictation'), isNull);
      expect(normalizeLanguageTag(''), isNull);
      expect(normalizeLanguageTag(null), isNull);
    });
  });

  group('isRtlLanguageTag', () {
    test('right-to-left languages', () {
      for (final tag in ['ar', 'fa-IR', 'he', 'iw', 'ur-PK', 'ps', 'ckb', 'yi', 'dv', 'ug', 'sd']) {
        expect(isRtlLanguageTag(tag), isTrue, reason: tag);
      }
    });

    test('left-to-right languages', () {
      for (final tag in ['en-US', 'de', 'ja', 'zh-Hans', 'ru', 'hi', 'tr', 'und']) {
        expect(isRtlLanguageTag(tag), isFalse, reason: tag);
      }
    });

    test('a script subtag wins', () {
      expect(isRtlLanguageTag('ku-Arab'), isTrue);
      expect(isRtlLanguageTag('pa-Arab-PK'), isTrue);
      expect(isRtlLanguageTag('az-Latn'), isFalse);
      expect(isRtlLanguageTag('uz-Arab'), isTrue);
    });
  });

  test('InputLanguage exposes locale and direction', () {
    const l = InputLanguage(languageTag: 'fa-IR', displayName: 'Persian', id: 'x');
    expect(l.languageCode, 'fa');
    expect(l.locale, const Locale('fa', 'IR'));
    expect(l.isRtl, isTrue);
    expect(l.textDirection, TextDirection.rtl);
    expect(
      localeFromLanguageTag('zh-Hant-TW'),
      const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant', countryCode: 'TW'),
    );
  });

  test('InputLanguage.fromMap round-trips and skips non-languages', () {
    const l = InputLanguage(languageTag: 'ar-SA', displayName: 'Arabic', id: '1');
    expect(InputLanguage.fromMap(l.toMap()), l);
    expect(InputLanguage.fromMap({'tag': 'en_GB', 'name': null, 'id': null})?.languageTag, 'en-GB');
    expect(InputLanguage.fromMap({'tag': 'emoji'}), isNull);
    expect(InputLanguage.fromMap(null), isNull);
    expect(InputLanguage.fromMap('fa'), isNull);
  });

  group('bestInputLanguageMatch', () {
    const enUS = InputLanguage(languageTag: 'en-US', id: 'us');
    const enGB = InputLanguage(languageTag: 'en-GB', id: 'gb');
    const faAF = InputLanguage(languageTag: 'fa-AF', id: 'af');
    const fa = InputLanguage(languageTag: 'fa', id: 'fa');
    const zhHans = InputLanguage(languageTag: 'zh-Hans', id: 'hans');
    const zhHant = InputLanguage(languageTag: 'zh-Hant', id: 'hant');
    const all = [enUS, enGB, faAF, fa, zhHans, zhHant];

    test('prefers the exact tag', () {
      expect(bestInputLanguageMatch('en-GB', all), enGB);
      expect(bestInputLanguageMatch('en_gb', all), enGB);
    });

    test('falls back to the plain language, then any region', () {
      expect(bestInputLanguageMatch('fa-IR', all), fa);
      expect(bestInputLanguageMatch('fa', all), fa);
      expect(bestInputLanguageMatch('en', all), enUS);
      expect(bestInputLanguageMatch('fa-IR', [faAF]), faAF);
    });

    test('matches a script', () {
      expect(bestInputLanguageMatch('zh-Hant-TW', all), zhHant);
    });

    test('returns null without the language', () {
      expect(bestInputLanguageMatch('ar', all), isNull);
      expect(bestInputLanguageMatch('emoji', all), isNull);
    });

    test('treats legacy codes as the same language', () {
      expect(bestInputLanguageMatch('iw', [const InputLanguage(languageTag: 'he-IL')])?.languageTag, 'he-IL');
    });
  });

  test('hintLocales', () {
    expect(KeyboardLanguage.hintLocales('fa'), [const Locale('fa')]);
    expect(KeyboardLanguage.hintLocales('en_US'), [const Locale('en', 'US')]);
    expect(KeyboardLanguage.hintLocales('emoji'), isEmpty);
  });
}
