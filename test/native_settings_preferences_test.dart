import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';
import 'package:flutter_v2ex/service/native_settings_preferences.dart';
import 'package:flutter_v2ex/utils/storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  final preferences = NativeSettingsPreferences();

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('vvex_native_settings_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => directory.path);
    await GetStorage('GetStorage', directory.path).initStorage;
  });
  setUp(() async => GetStorage().erase());
  tearDownAll(() async {
    await GetStorage().erase();
    try { await directory.delete(recursive: true); } on FileSystemException {
      if (!Platform.isWindows) rethrow;
    }
  });

  test('native changes write the existing Flutter preference storage', () async {
    await preferences.setBoolean('autoSign', false);
    await preferences.setBoolean('linkOpenInApp', true);
    await preferences.setBoolean('noticeOn', false);
    await preferences.setBoolean('sideslip', true);
    await preferences.setBoolean('expendAppBar', true);
    await preferences.setBoolean('highlightOp', true);
    expect(GStorage().getAutoSign(), false);
    expect(GStorage().getLinkOpenInApp(), true);
    expect(GStorage().getNoticeOn(), false);
    expect(GStorage().getSideslip(), true);
    expect(GStorage().getExpendAppBar(), true);
    expect(GStorage().getHighlightOp(), true);
    // Highlighting must not accidentally save the notification switch's value.
    expect(preferences.snapshot()['highlightOp'], true);
    expect(preferences.snapshot()['noticeOn'], false);
  });

  test('reply mode notifies the existing open-topic subscription', () async {
    final received = <bool>[];
    final cancel = GStorage().listenReplyTreeMode(received.add);
    try {
      await preferences.setBoolean('replyTreeMode', true);
      expect(GStorage().getReplyTreeMode(), true);
      expect(received, contains(true));
      await preferences.setBoolean('replyTreeMode', false);
      expect(GStorage().getReplyTreeMode(), false);
      expect(received.last, false);
    } finally { cancel(); }
  });

  test('untrusted keys and non-booleans cannot change preferences', () async {
    final before = preferences.snapshot();
    await expectLater(preferences.setBoolean('token', true),
        throwsA(isA<PlatformException>().having((e) => e.code, 'code', 'UNKNOWN_SETTING')));
    await expectLater(preferences.setBoolean('replyTreeMode', 'true'),
        throwsA(isA<PlatformException>().having((e) => e.code, 'code', 'INVALID_VALUE')));
    expect(preferences.snapshot(), before);
    expect(preferences.snapshot().keys, isNot(contains('token')));
    expect(preferences.snapshot().keys, isNot(contains('userInfo')));
  });
}
