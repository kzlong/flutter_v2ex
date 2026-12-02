import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:flutter_v2ex/pages/setting/coui_settings_page.dart';
import 'package:flutter_v2ex/service/native_settings_host.dart';
import 'package:flutter_v2ex/utils/storage.dart';

class TestNativeHost extends NativeSettingsHost {
  final opens = <Map<String, dynamic>>[];
  final ids = <int>[];
  final closed = <int>[];
  final pending = <Completer<String?>>[];
  @override
  bool get isAvailable => true;
  @override
  Future<String?> open(int id, Map<String, dynamic> state) {
    ids.add(id);
    opens.add(state);
    final completion = Completer<String?>();
    pending.add(completion);
    return completion.future;
  }
  @override
  Future<void> close(int id) async { closed.add(id); }
  void finish(String? result) => pending.last.complete(result);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('vvex_settings_navigation_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => directory.path);
    await GetStorage('GetStorage', directory.path).initStorage;
  });
  setUp(() async { await GetStorage().erase(); Get.testMode = true; });
  tearDown(() { Get.reset(); });
  tearDownAll(() async {
    await GetStorage().erase();
    try { await directory.delete(recursive: true); } on FileSystemException {
      if (!Platform.isWindows) rethrow;
    }
  });

  Future<void> mount(WidgetTester tester, TestNativeHost host) async {
    await tester.pumpWidget(GetMaterialApp(
      home: const Scaffold(body: Text('home')),
      getPages: [
        GetPage(
          name: '/setting', page: () => CouiSettingsPage(nativeHost: host),
          opaque: false, transition: Transition.noTransition,
          transitionDuration: Duration.zero,
        ),
        GetPage(
          name: '/setFont', page: () => const Scaffold(body: Text('font')),
          transition: Transition.noTransition, transitionDuration: Duration.zero,
        ),
      ],
    ));
    Get.toNamed('/setting');
    await tester.pumpAndSettle();
  }

  for (final result in <String?>['back', null]) {
    testWidgets('native button or system return removes only the coordinator ($result)', (tester) async {
      final host = TestNativeHost();
      await mount(tester, host);
      expect(host.opens, hasLength(1));
      expect(find.text('home'), findsOneWidget);
      host.finish(result);
      await tester.pumpAndSettle();
      expect(Get.currentRoute, '/');
      expect(find.text('home'), findsOneWidget);
      expect(host.closed, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('Flutter subpage returns to a fresh native session with current preferences', (tester) async {
    final host = TestNativeHost();
    await mount(tester, host);
    host.finish('font');
    await tester.pumpAndSettle();
    expect(find.text('font'), findsOneWidget);
    await tester.runAsync(() async { await GStorage().setGlobalFs(16); });
    Get.back();
    await tester.pumpAndSettle();
    expect(host.opens, hasLength(2));
    expect(host.ids[0], isNot(host.ids[1]));
    expect(host.opens.last['fontScale'], 16 / 14);
    host.finish('back');
    await tester.pumpAndSettle();
    expect(Get.currentRoute, '/');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('disposing an open session closes native UI without popping a replacement route', (tester) async {
    final host = TestNativeHost();
    await mount(tester, host);
    Get.offAll(() => const Scaffold(body: Text('replacement')));
    await tester.pumpAndSettle();
    expect(host.closed, [host.ids.single]);
    host.finish('back');
    await tester.pumpAndSettle();
    expect(find.text('replacement'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
