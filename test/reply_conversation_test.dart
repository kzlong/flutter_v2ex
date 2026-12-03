import 'dart:io';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:hive/hive.dart';
import 'package:flutter_v2ex/models/web/model_topic_detail.dart';
import 'package:flutter_v2ex/models/web/item_topic_reply.dart';
import 'package:flutter_v2ex/models/web/item_tab_topic.dart';
import 'package:flutter_v2ex/pages/t/topic_id.dart';
import 'package:flutter_v2ex/components/topic/reply_item.dart';
import 'package:flutter_v2ex/service/content_cache.dart';
import 'package:flutter_v2ex/utils/storage.dart';

ReplyItem reply(int floor, String author, {String? target, int parent = 0}) =>
    ReplyItem()
      ..replyId = 'r' + floor.toString()
      ..floorNumber = floor
      ..userName = author
      ..replyToFloorNumber = parent
      ..replyMemberList = target == null ? [] : [target]
      ..content = target == null
          ? '评论 ' + floor.toString()
          : '@' +
                target +
                (parent > 0 ? ' #' + parent.toString() : '') +
                ' 评论 ' +
                floor.toString()
      ..contentRendered = '<p>评论 ' + floor.toString() + '</p>';

TopicDetailModel page(int p) => TopicDetailModel()
  ..topicId = '42'
  ..createdId = 'author'
  ..topicTitle = '讨论归组测试'
  ..contentRendered = '<p>正文</p>'
  ..replyCount = 6
  ..totalPage = 2
  ..replyList = p == 1
      ? [
          reply(1, 'alice'),
          reply(2, 'alice'),
          reply(3, 'bob', target: 'alice'),
          reply(4, 'carol'),
        ]
      : [
          reply(101, 'dave', target: 'bob', parent: 3),
          reply(102, 'eve', target: 'dave'),
        ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  final requests = <int>[];
  final messages = <String>[];
  bool failJump = false;
  Future<TopicDetailModel> Function(int)? response;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('vvex_reading_resume');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => directory.path,
        );
    await GetStorage('GetStorage', directory.path).initStorage;
    Hive.init(directory.path);
    Hive.registerAdapter(TabTopicItemAdapter());
  });
  setUp(() async {
    await Hive.openBox(ContentCache.boxName, bytes: Uint8List(0));
    await Hive.openBox('recentTopicsBox', bytes: Uint8List(0));
    GetStorage().writeInMemory(StoreKeys.loginStatus.toString(), false);
    GetStorage().writeInMemory(StoreKeys.userInfo.toString(), {});
    GetStorage().writeInMemory(StoreKeys.expendAppBar.toString(), false);
    GetStorage().writeInMemory(StoreKeys.replyTreeMode.toString(), true);
    requests.clear();
    messages.clear();
    failJump = false;
    response = null;
  });
  tearDown(() {
    Get.reset();
  });
  tearDownAll(() async {
    await ContentCache.cleanUp();
    await Hive.close();
    try {
      await directory.delete(recursive: true);
    } on FileSystemException {
      if (!Platform.isWindows) rethrow;
    }
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
    await ContentCache.cleanUp();
    await Hive.close();
  }

  Future<void> mount(
    WidgetTester tester, {
    int? explicitFloor,
    bool settlePage = true,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1100);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Get.testMode = true;
    await tester.pumpWidget(
      GetMaterialApp(
        home: const Scaffold(body: Text('start')),
        navigatorObservers: [FlutterSmartDialog.observer],
        builder: FlutterSmartDialog.init(
          toastBuilder: (message) {
            messages.add(message);
            return Text(message);
          },
        ),
        getPages: [
          GetPage(
            name: '/t/:topicId',
            page: () => TopicDetail(
              loadDetail: (id, p) async {
                requests.add(p);
                if (response != null) return response!(p);
                if (failJump && requests.length > 1) {
                  throw StateError('offline');
                }
                return page(p);
              },
            ),
          ),
        ],
      ),
    );
    Get.toNamed(
      '/t/42',
      parameters: explicitFloor == null
          ? null
          : {'source': 'notice', 'floorNumber': '$explicitFloor'},
    );
    if (settlePage) {
      await settle(tester);
    } else {
      await tester.pump();
      await tester.pump();
    }
  }

  testWidgets(
    'all replies remain expanded without inference labels or fold controls',
    (tester) async {
      response = (_) async => page(1)..totalPage = 1;
      await ContentCache.write(
        ContentCache.key('topic:42', 1),
        page(1)..totalPage = 1,
      );
      await ContentCache.saveProgress(
        ContentCache.key('topic:42', 1),
        const ReadingProgress(replyId: 'r3', floorNumber: 3, page: 1),
      );
      await mount(tester);
      for (final floor in [1, 2, 3, 4]) {
        expect(
          find.byWidgetPredicate(
            (w) => w is ReplyListItem && w.reply.floorNumber == floor,
          ),
          findsOneWidget,
        );
      }
      expect(find.textContaining('推断回复'), findsNothing);
      expect(find.textContaining('引用楼层不一致'), findsNothing);
      expect(
        find
            .textContaining('条回复')
            .evaluate()
            .where(
              (e) =>
                  e.widget is Text &&
                  RegExp(r'展开|收起').hasMatch((e.widget as Text).data ?? ''),
            ),
        isEmpty,
      );
      final parent = find.byWidgetPredicate(
        (w) => w is ReplyListItem && w.reply.floorNumber == 2,
      );
      final child = find.byWidgetPredicate(
        (w) => w is ReplyListItem && w.reply.floorNumber == 3,
      );
      expect(
        tester.getTopLeft(child).dx,
        greaterThan(tester.getTopLeft(parent).dx),
      );
      await tester.ensureVisible(find.text('继续阅读'));
      await tester.tap(find.text('继续阅读'));
      await settle(tester);
      expect(
        find.byWidgetPredicate(
          (w) => w is ReplyListItem && w.reply.floorNumber == 3,
        ),
        findsOneWidget,
      );
      expect(requests, [1]);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    },
  );

  for (final cancel in [false, true]) {
    testWidgets(
      'complete discussion loads missing pages and isolates cancellation ($cancel)',
      (tester) async {
        final pending = Completer<TopicDetailModel>();
        response = (p) async {
          if (p == 2) return pending.future;
          final model = page(1);
          model.replyList.first.contentRendered =
              '<div style="height: 5000px">长评论防止自动预加载</div>';
          return model;
        };
        await mount(tester);
        expect(requests, [1]);
        final load = find.text('加载完整讨论，补全跨页回复');
        await tester.ensureVisible(load);
        await tester.tap(load);
        await tester.pump(const Duration(milliseconds: 100));
        expect(requests, [1, 2]);
        expect(find.text('停止'), findsOneWidget);
        if (cancel) {
          await tester.tap(find.text('停止'));
          await settle(tester);
        }
        pending.complete(page(2));
        await settle(tester);
        if (cancel) {
          expect(find.text('加载完整讨论，补全跨页回复'), findsOneWidget);
          expect(
            tester
                .widget<SliverList>(find.byType(SliverList))
                .delegate
                .estimatedChildCount,
            4,
          );
        } else {
          expect(find.text('加载完整讨论，补全跨页回复'), findsNothing);
          expect(
            tester
                .widget<SliverList>(find.byType(SliverList))
                .delegate
                .estimatedChildCount,
            6,
          );
          await tester.scrollUntilVisible(
            find.byWidgetPredicate(
              (w) => w is ReplyListItem && w.reply.floorNumber == 102,
            ),
            500,
            scrollable: find
                .descendant(
                  of: find.byType(CustomScrollView),
                  matching: find.byType(Scrollable),
                )
                .first,
            maxScrolls: 20,
          );
          await settle(tester);
          expect(
            find.byWidgetPredicate(
              (w) => w is ReplyListItem && w.reply.floorNumber == 102,
            ),
            findsOneWidget,
          );
          expect(find.textContaining('推断回复'), findsNothing);
        }
        expect(tester.takeException(), isNull);
        await unmount(tester);
      },
    );
  }

  testWidgets(
    'failed discussion load can retry without duplicating earlier replies',
    (tester) async {
      var fail = true;
      response = (p) async {
        if (p == 2 && fail) throw StateError('offline');
        final model = page(p);
        if (p == 1) {
          model.replyList.first.contentRendered =
              '<div style="height: 5000px">长评论防止自动预加载</div>';
        }
        return model;
      };
      await mount(tester);
      await tester.ensureVisible(find.text('加载完整讨论，补全跨页回复'));
      await tester.tap(find.text('加载完整讨论，补全跨页回复'));
      await settle(tester);
      expect(find.text('部分讨论未加载，点击重试'), findsOneWidget);
      fail = false;
      await tester.tap(find.text('部分讨论未加载，点击重试'));
      await settle(tester);
      expect(requests, [1, 2, 2]);
      expect(find.text('部分讨论未加载，点击重试'), findsNothing);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    },
  );
}
