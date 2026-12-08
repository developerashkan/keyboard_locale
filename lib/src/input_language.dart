import 'package:flutter/widgets.dart';

/// A keyboard (input) language: a keyboard layout, an input method, or one
/// language of a multilingual on-screen keyboard.
@immutable
class InputLanguage {
  /// Creates an input language. [languageTag] is a BCP-47 tag such as `fa-IR`.
  const InputLanguage({required this.languageTag, this.displayName, this.id});

  /// Builds an input language from the map the native side sends, or returns
  /// null if the map holds no language (an emoji or dictation keyboard).
  static InputLanguage? fromMap(Object? map) {
    if (map is! Map) return null;
    final tag = normalizeLanguageTag(map['tag'] as String?);
    if (tag == null) return null;
    return InputLanguage(languageTag: tag, displayName: map['name'] as String?, id: map['id'] as String?);
  }

  /// The BCP-47 language tag, such as `en-US`, `fa`, `zh-Hans` or `ar-SA`.
  /// It is `und` when the platform names an input source but not its language.
  final String languageTag;

  /// A name the user would recognise, such as `Persian` or `Hebrew - QWERTY`,
  /// in the system's language. Null when the platform gives none.
  final String? displayName;

  /// The platform's own identifier for this input source: an input source ID
  /// on macOS, a keyboard layout handle on Windows, an IBus engine or GNOME
  /// source on Linux. Pass it back unchanged; don't parse it.
  final String? id;

  /// The primary language subtag, lower case: `fa` for `fa-IR`.
  String get languageCode => languageTag.split('-').first.toLowerCase();

  /// The [Locale] for [languageTag].
  Locale get locale => localeFromLanguageTag(languageTag);

  /// Whether text in this language runs right to left.
  bool get isRtl => isRtlLanguageTag(languageTag);

  /// The text direction for this language.
  TextDirection get textDirection => isRtl ? TextDirection.rtl : TextDirection.ltr;

  /// The map form used on the platform channel.
  Map<String, Object?> toMap() => {'tag': languageTag, 'name': displayName, 'id': id};

  @override
  bool operator ==(Object other) =>
      other is InputLanguage && other.languageTag == languageTag && other.displayName == displayName && other.id == id;

  @override
  int get hashCode => Object.hash(languageTag, displayName, id);

  @override
  String toString() => 'InputLanguage($languageTag${displayName == null ? '' : ', $displayName'})';
}

const _rtlLanguages = {
  'ar', 'arc', 'ckb', 'dv', 'fa', 'he', 'iw', 'ks', 'ku-arab', 'mzn', 'nqo', 'pnb', 'ps', 'sd', 'syr', 'ug', //
  'ur', 'yi', 'glk', 'lrc', 'bal', 'azb', 'prs', 'pes',
};
const _rtlScripts = {'arab', 'hebr', 'thaa', 'syrc', 'nkoo', 'adlm', 'rohg', 'mand', 'samr'};
const _ltrScripts = {'latn', 'cyrl', 'deva', 'hans', 'hant', 'jpan', 'kore', 'grek', 'armn', 'geor', 'thai'};

/// Whether [languageTag] names a language written right to left. A script
/// subtag wins over the language: `ku-Arab` is RTL, `az-Latn` is not.
bool isRtlLanguageTag(String languageTag) {
  final parts = languageTag.toLowerCase().replaceAll('_', '-').split('-');
  for (final part in parts.skip(1)) {
    if (part.length == 4) {
      if (_rtlScripts.contains(part)) return true;
      if (_ltrScripts.contains(part)) return false;
    }
  }
  return _rtlLanguages.contains(parts.first);
}

/// Turns what the platforms report (`en_US`, `zh-Hans-CN`, `fa`) into a
/// BCP-47 tag, or null for input modes that are not languages.
String? normalizeLanguageTag(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim().replaceAll('_', '-');
  if (trimmed.isEmpty) return null;
  final lower = trimmed.toLowerCase();
  if (lower == 'emoji' || lower == 'dictation' || lower == 'mul' || lower.startsWith('handwriting')) return null;
  final parts = trimmed.split('-').where((p) => p.isNotEmpty).toList();
  final out = <String>[];
  for (var i = 0; i < parts.length; i++) {
    final p = parts[i];
    if (i == 0) {
      out.add(_legacyLanguage[p.toLowerCase()] ?? p.toLowerCase());
    } else if (p.length == 4 && RegExp(r'^[A-Za-z]{4}$').hasMatch(p)) {
      out.add(p[0].toUpperCase() + p.substring(1).toLowerCase());
    } else if (p.length == 2 || RegExp(r'^\d{3}$').hasMatch(p)) {
      out.add(p.toUpperCase());
    } else {
      out.add(p.toLowerCase());
    }
  }
  return out.join('-');
}

const _legacyLanguage = {'iw': 'he', 'in': 'id', 'ji': 'yi', 'pes': 'fa'};

/// Parses a BCP-47 tag into a [Locale].
Locale localeFromLanguageTag(String languageTag) {
  final parts = languageTag.split('-');
  String? script;
  String? country;
  for (final p in parts.skip(1)) {
    if (p.length == 4 && script == null && country == null) {
      script = p;
    } else if ((p.length == 2 || p.length == 3) && country == null) {
      country = p;
    }
  }
  return Locale.fromSubtags(languageCode: parts.first, scriptCode: script, countryCode: country);
}

/// Picks the input language in [candidates] that best fits [languageTag]:
/// the same tag, then the same language and region (or script), then the same
/// language. Returns null when no candidate has the language.
InputLanguage? bestInputLanguageMatch(String languageTag, Iterable<InputLanguage> candidates) {
  final wanted = normalizeLanguageTag(languageTag);
  if (wanted == null) return null;
  final wantedLower = wanted.toLowerCase();
  final wantedParts = wantedLower.split('-');
  InputLanguage? best;
  var bestScore = 0;
  for (final c in candidates) {
    final tag = c.languageTag.toLowerCase();
    final parts = tag.split('-');
    if (parts.first != wantedParts.first) continue;
    var score = 1;
    if (tag == wantedLower) {
      score = 4;
    } else if (wantedParts.length > 1 && parts.skip(1).any(wantedParts.skip(1).contains)) {
      score = 3;
    } else if (parts.length == 1) {
      score = 2; // a plain "fa" keyboard beats "fa-AF" when "fa-IR" was asked for
    }
    if (score > bestScore) {
      best = c;
      bestScore = score;
    }
  }
  return best;
}
