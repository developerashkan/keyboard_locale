// Pure parsing for the Linux implementation, kept apart so it can be tested
// on any platform.

/// XKB layout code to language, for the common layouts.
const xkbLayoutLanguage = <String, String>{
  'us': 'en-US', 'gb': 'en-GB', 'au': 'en-AU', 'ca': 'fr-CA', 'ie': 'en-IE', 'nz': 'en-NZ', 'za': 'en-ZA', //
  'ir': 'fa-IR', 'af': 'ps-AF', 'ara': 'ar', 'eg': 'ar-EG', 'iq': 'ar-IQ', 'ma': 'ar-MA', 'sy': 'ar-SY',
  'il': 'he-IL', 'pk': 'ur-PK', 'de': 'de-DE', 'at': 'de-AT', 'ch': 'de-CH', 'fr': 'fr-FR', 'be': 'fr-BE',
  'es': 'es-ES', 'latam': 'es-419', 'pt': 'pt-PT', 'br': 'pt-BR', 'it': 'it-IT', 'nl': 'nl-NL', 'se': 'sv-SE',
  'no': 'nb-NO', 'dk': 'da-DK', 'fi': 'fi-FI', 'is': 'is-IS', 'pl': 'pl-PL', 'cz': 'cs-CZ', 'sk': 'sk-SK',
  'hu': 'hu-HU', 'ro': 'ro-RO', 'bg': 'bg-BG', 'rs': 'sr-RS', 'hr': 'hr-HR', 'si': 'sl-SI', 'ba': 'bs-BA',
  'mk': 'mk-MK', 'al': 'sq-AL', 'gr': 'el-GR', 'tr': 'tr-TR', 'ru': 'ru-RU', 'ua': 'uk-UA', 'by': 'be-BY',
  'kz': 'kk-KZ', 'uz': 'uz-UZ', 'az': 'az-AZ', 'ge': 'ka-GE', 'am': 'hy-AM', 'lt': 'lt-LT', 'lv': 'lv-LV',
  'ee': 'et-EE', 'in': 'hi-IN', 'bd': 'bn-BD', 'lk': 'si-LK', 'np': 'ne-NP', 'th': 'th-TH', 'vn': 'vi-VN',
  'kh': 'km-KH', 'la': 'lo-LA', 'mm': 'my-MM', 'cn': 'zh-CN', 'tw': 'zh-TW', 'jp': 'ja-JP', 'kr': 'ko-KR',
  'mn': 'mn-MN', 'et': 'am-ET', 'ke': 'sw-KE', 'ng': 'en-NG', 'id': 'id-ID', 'my': 'ms-MY', 'ph': 'fil-PH',
  'mt': 'mt-MT', 'epo': 'eo', 'tj': 'tg-TJ', 'tm': 'tk-TM', 'kg': 'ky-KG', 'mv': 'dv-MV',
};

/// ISO 639-2 (as IBus `xkb:` engines use) to ISO 639-1.
const _iso6392 = <String, String>{
  'eng': 'en', 'fas': 'fa', 'per': 'fa', 'ara': 'ar', 'heb': 'he', 'urd': 'ur', 'pus': 'ps', 'ger': 'de', //
  'deu': 'de', 'fra': 'fr', 'fre': 'fr', 'spa': 'es', 'por': 'pt', 'ita': 'it', 'nld': 'nl', 'dut': 'nl',
  'swe': 'sv', 'nor': 'nb', 'nob': 'nb', 'dan': 'da', 'fin': 'fi', 'pol': 'pl', 'ces': 'cs', 'cze': 'cs',
  'slk': 'sk', 'hun': 'hu', 'ron': 'ro', 'rum': 'ro', 'bul': 'bg', 'srp': 'sr', 'hrv': 'hr', 'slv': 'sl',
  'ell': 'el', 'gre': 'el', 'tur': 'tr', 'rus': 'ru', 'ukr': 'uk', 'bel': 'be', 'kaz': 'kk', 'kat': 'ka',
  'geo': 'ka', 'hye': 'hy', 'arm': 'hy', 'lit': 'lt', 'lav': 'lv', 'est': 'et', 'hin': 'hi', 'ben': 'bn',
  'tha': 'th', 'vie': 'vi', 'zho': 'zh', 'chi': 'zh', 'jpn': 'ja', 'kor': 'ko', 'ind': 'id', 'msa': 'ms',
  'isl': 'is', 'ice': 'is', 'mkd': 'mk', 'sqi': 'sq', 'aze': 'az', 'uzb': 'uz', 'mon': 'mn', 'cat': 'ca',
};

/// Input-method engines whose name says the language.
const _engineLanguage = <String, String>{
  'pinyin': 'zh-CN', 'libpinyin': 'zh-CN', 'rime': 'zh', 'chewing': 'zh-TW', 'cangjie': 'zh-TW', //
  'anthy': 'ja', 'mozc-jp': 'ja', 'mozc-on': 'ja', 'kkc': 'ja', 'skk': 'ja', 'hangul': 'ko', 'unikey': 'vi',
  'bamboo': 'vi', 'Bamboo': 'vi', 'Unikey': 'vi',
};

/// The language of an IBus engine name such as `xkb:ir::fas`, `xkb:us::eng`,
/// `m17n:fa:isiri`, `pinyin` or `mozc-jp`. Returns `und` when unknown.
String languageOfIbusEngine(String engine) {
  final parts = engine.split(':');
  if (parts.first == 'xkb' && parts.length >= 2) {
    final layout = parts[1];
    final variant = parts.length > 2 ? parts[2] : '';
    final lang = parts.length > 3 ? parts[3].split(',').first : '';
    final fromLayout = xkbLayoutLanguage[layout];
    final fromCode = _iso6392[lang] ?? (lang.length == 2 ? lang : null);
    if (fromLayout != null && (fromCode == null || fromLayout.startsWith(fromCode))) return fromLayout;
    if (fromCode != null) return fromCode;
    return languageOfXkbLayout(layout, variant);
  }
  if (parts.first == 'm17n' && parts.length >= 2) return parts[1];
  return _engineLanguage[parts.first] ?? _engineLanguage[engine] ?? 'und';
}

/// The language of an XKB layout code (`ir`, `us`, `ara`). Returns `und` when
/// unknown.
String languageOfXkbLayout(String layout, [String variant = '']) {
  if (layout == 'ca' && variant.isEmpty) return 'fr-CA';
  if (layout == 'ca' && variant == 'eng') return 'en-CA';
  if (layout == 'ir' && variant == 'ku') return 'ku-Arab';
  return xkbLayoutLanguage[layout] ?? 'und';
}

/// A GNOME input source, from `org.gnome.desktop.input-sources`.
typedef GnomeSource = ({String type, String name});

/// Parses a GVariant `a(ss)` as printed by `gsettings get`, such as
/// `[('xkb', 'us'), ('xkb', 'ir'), ('ibus', 'mozc-jp')]`.
List<GnomeSource> parseGnomeSources(String output) {
  final out = <GnomeSource>[];
  for (final m in RegExp(r"\(\s*'([^']*)'\s*,\s*'([^']*)'\s*\)").allMatches(output)) {
    out.add((type: m.group(1)!, name: m.group(2)!));
  }
  return out;
}

/// The language of a GNOME input source.
String languageOfGnomeSource(GnomeSource source) {
  if (source.type == 'ibus') return languageOfIbusEngine(source.name);
  final layoutVariant = source.name.split('+');
  return languageOfXkbLayout(layoutVariant.first, layoutVariant.length > 1 ? layoutVariant[1] : '');
}

/// The IBus engine for a GNOME source: an `ibus` source is the engine; an
/// `xkb` source `ir` or `de+nodeadkeys` is the `xkb:ir::…` engine among
/// [engines].
String? ibusEngineForGnomeSource(GnomeSource source, Iterable<String> engines) {
  if (source.type == 'ibus') return source.name;
  final layoutVariant = source.name.split('+');
  final prefix = 'xkb:${layoutVariant.first}:${layoutVariant.length > 1 ? layoutVariant[1] : ''}:';
  for (final e in engines) {
    if (e.startsWith(prefix)) return e;
  }
  return null;
}

/// Parses the `preload-engines` list from `ibus read-config`, or a GVariant
/// string list from `gsettings get org.freedesktop.ibus.general preload-engines`.
List<String> parseIbusEngineList(String output) {
  final line = output
      .split('\n')
      .firstWhere((l) => l.contains('preload-engines') || l.trim().startsWith('['), orElse: () => output);
  return [for (final m in RegExp(r"'([^']+)'").allMatches(line)) m.group(1)!];
}
