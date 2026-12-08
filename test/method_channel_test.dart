import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyboard_language/keyboard_language.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final platform = MethodChannelKeyboardLanguage();
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(MethodChannelKeyboardLanguage.methodChannel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'current' => {'tag': 'fa_IR', 'name': 'Persian', 'id': '4290429'},
        'available' => [
          {'tag': 'en-US', 'name': 'English', 'id': '4090409'},
          {'tag': 'emoji', 'name': null, 'id': 'emoji'},
          {'tag': 'fa-IR', 'name': 'Persian', 'id': '4290429'},
        ],
        'select' => true,
        'capabilities' => {'read': true, 'listen': true, 'available': true, 'switching': 'system', 'backend': 'win32'},
        _ => null,
      };
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(MethodChannelKeyboardLanguage.methodChannel, null));

  test('current parses the native map', () async {
    final l = await platform.current();
    expect(l?.languageTag, 'fa-IR');
    expect(l?.displayName, 'Persian');
    expect(l?.id, '4290429');
  });

  test('available skips entries that are not languages', () async {
    expect((await platform.available()).map((l) => l.languageTag), ['en-US', 'fa-IR']);
  });

  test('select sends the input language', () async {
    expect(await platform.select(const InputLanguage(languageTag: 'fa-IR', id: '4290429')), isTrue);
    expect(calls.single.method, 'select');
    expect((calls.single.arguments as Map)['id'], '4290429');
  });

  test('capabilities parse, unknown switching means none', () async {
    final caps = await platform.capabilities();
    expect(caps.switching, KeyboardSwitching.system);
    expect(caps.backend, 'win32');
    expect(
      KeyboardLanguageCapabilities.fromMap({'read': true, 'switching': 'teleport'}).switching,
      KeyboardSwitching.none,
    );
  });

  test('changes decode events', () async {
    const codec = StandardMethodCodec();
    messenger.setMockMessageHandler('keyboard_language/changes', (message) async {
      final call = codec.decodeMethodCall(message);
      if (call.method == 'listen') {
        await messenger.handlePlatformMessage(
          'keyboard_language/changes',
          codec.encodeSuccessEnvelope({'tag': 'ar', 'name': 'Arabic', 'id': 'a'}),
          (_) {},
        );
      }
      return codec.encodeSuccessEnvelope(null);
    });
    final first = await MethodChannelKeyboardLanguage().changes().first;
    expect(first?.languageTag, 'ar');
    messenger.setMockMessageHandler('keyboard_language/changes', null);
  });
}
