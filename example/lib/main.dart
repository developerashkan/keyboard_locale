import 'dart:async';

import 'package:flutter/material.dart';
import 'package:keyboard_locale/keyboard_locale.dart';

import 'theme.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'keyboard_locale',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    home: const FormPage(),
  );
}

/// One field per language, as in a bilingual sign-up form.
class FieldSpec {
  const FieldSpec(this.language, this.label, this.hint);
  final String language;
  final String label;
  final String hint;
}

const fields = [
  FieldSpec('fa', 'Name, in Persian', 'نام و نام خانوادگی'),
  FieldSpec('en', 'Name, in English', 'Full name'),
  FieldSpec('ar', 'Address, in Arabic', 'العنوان'),
];

class FormPage extends StatefulWidget {
  const FormPage({super.key});

  @override
  State<FormPage> createState() => _FormPageState();
}

class _FormPageState extends State<FormPage> {
  KeyboardLanguageCapabilities? _caps;
  List<InputLanguage> _available = const [];
  final _log = <String>[];
  final _results = <String, KeyboardLanguageRequestResult>{};
  StreamSubscription<InputLanguage?>? _sub;

  @override
  void initState() {
    super.initState();
    _load();
    _sub = KeyboardLanguage.onChanged.listen((lang) {
      final t = TimeOfDay.now();
      final stamp =
          '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
      setState(() {
        _log.insert(0, '$stamp  ${lang?.languageTag ?? 'unknown'}');
        if (_log.length > 6) _log.removeLast();
      });
    });
  }

  Future<void> _load() async {
    final caps = await KeyboardLanguage.capabilities();
    final available = caps.canListAvailable
        ? await KeyboardLanguage.available()
        : const <InputLanguage>[];
    if (mounted) {
      setState(() {
        _caps = caps;
        _available = available;
      });
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = Tokens.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                Space.lg,
                Space.xxl,
                Space.lg,
                Space.xxl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('keyboard_locale', style: theme.textTheme.labelSmall),
                  const SizedBox(height: Space.xs),
                  Text(
                    'Each field types in its own language.',
                    style: theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: Space.sm),
                  Text(
                    'Tap a field and the keyboard switches to its language. Leave it and your own keyboard comes back.',
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: Space.lg),
                  const LiveLanguage(),
                  const SizedBox(height: Space.xl),
                  for (final f in fields) ...[
                    _Field(
                      spec: f,
                      result: _results[f.language],
                      onRequest: (r) =>
                          setState(() => _results[f.language] = r),
                    ),
                    const SizedBox(height: Space.md),
                  ],
                  _Label('Note, in whatever you type', 'follows keyboard'),
                  const SizedBox(height: Space.xs),
                  const KeyboardLanguageDirectionality(
                    child: TextField(
                      key: Key('field-auto'),
                      maxLines: 2,
                      decoration: InputDecoration(
                        hintText: 'Right to left with an RTL keyboard',
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.xxl),
                  _Section('Your keyboards'),
                  if (_available.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: Space.sm),
                      child: Text(
                        _caps?.canListAvailable == false
                            ? 'This platform does not list keyboards.'
                            : 'None found.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  for (final lang in _available)
                    _Row(
                      lead: lang.languageTag,
                      text: lang.displayName ?? '',
                      trailing: _caps?.switching == KeyboardSwitching.system
                          ? TextButton(
                              onPressed: () =>
                                  KeyboardLanguage.request(lang.languageTag),
                              child: const Text('Use'),
                            )
                          : null,
                    ),
                  const SizedBox(height: Space.xl),
                  _Section('What this platform can do'),
                  if (_caps case final caps?) ...[
                    _Row(lead: 'read', text: caps.canRead ? 'Yes' : 'No'),
                    _Row(lead: 'listen', text: caps.canListen ? 'Yes' : 'No'),
                    _Row(
                      lead: 'list',
                      text: caps.canListAvailable ? 'Yes' : 'No',
                    ),
                    _Row(lead: 'switch', text: _switchingText(caps.switching)),
                  ],
                  const SizedBox(height: Space.xl),
                  _Section('Changes'),
                  if (_log.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: Space.sm),
                      child: Text(
                        'Switch your keyboard to see a change here.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  for (final line in _log)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        line,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: tokens.mute,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _switchingText(KeyboardSwitching s) => switch (s) {
    KeyboardSwitching.system => 'Yes, the system input source',
    KeyboardSwitching.focusedField => 'Yes, for the focused field',
    KeyboardSwitching.hint => 'Yes, through the field\'s hintLocales',
    KeyboardSwitching.none => 'No',
  };
}

/// The live keyboard language, in the accent colour.
class LiveLanguage extends StatelessWidget {
  const LiveLanguage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = Tokens.of(context);
    return KeyboardLanguageBuilder(
      builder: (context, lang) {
        final text = lang == null
            ? 'Keyboard language unknown'
            : 'Typing in ${lang.displayName ?? lang.languageTag} · ${lang.languageTag} · '
                  '${lang.isRtl ? 'right to left' : 'left to right'}';
        return Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: lang == null ? tokens.mute : tokens.live,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: Space.xs),
            Expanded(
              child: Text(
                text,
                key: const Key('live-language'),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: lang == null ? tokens.mute : tokens.live,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.spec,
    required this.result,
    required this.onRequest,
  });

  final FieldSpec spec;
  final KeyboardLanguageRequestResult? result;
  final ValueChanged<KeyboardLanguageRequestResult> onRequest;

  @override
  Widget build(BuildContext context) {
    final message = switch (result) {
      KeyboardLanguageRequestResult.notAvailable =>
        'No ${spec.language} keyboard is enabled on this device.',
      KeyboardLanguageRequestResult.unsupported =>
        'This platform cannot switch the keyboard.',
      _ => null,
    };
    final dir = isRtlLanguageTag(spec.language)
        ? TextDirection.rtl
        : TextDirection.ltr;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Label(spec.label, spec.language),
        const SizedBox(height: Space.xs),
        KeyboardLanguageField(
          language: spec.language,
          onRequest: onRequest,
          builder: (context, hintLocales) => TextField(
            key: Key('field-${spec.language}'),
            hintLocales: hintLocales,
            textDirection: dir,
            decoration: InputDecoration(
              hintText: spec.hint,
              hintTextDirection: dir,
            ),
          ),
        ),
        if (message != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              message,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: Palette.error),
            ),
          ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text, this.tag);
  final String text;
  final String tag;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Text(text, style: theme.textTheme.titleMedium)),
        Text(tag, style: theme.textTheme.labelSmall),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Space.xs),
    child: Text(title, style: Theme.of(context).textTheme.titleMedium),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.lead, required this.text, this.trailing});
  final String lead;
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: Tokens.of(context).hairline)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(lead, style: theme.textTheme.labelSmall),
          ),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
          ?trailing,
        ],
      ),
    );
  }
}
