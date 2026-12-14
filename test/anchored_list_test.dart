import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_v2ex/components/common/anchored_list.dart';

void main() {
  late AnchoredScrollController controller;
  late List<String> ids;
  late StateSetter update;
  var revision = 0;
  var reset = 0;

  Future<void> mount(WidgetTester tester) async {
    controller = AnchoredScrollController();
    addTearDown(controller.dispose);
    ids = List.generate(40, (i) => '${600 - i * 10}');
    revision = 0;
    reset = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: Center(
              child: SizedBox(
        width: 320,
        height: 500,
        child: StatefulBuilder(builder: (context, setState) {
          update = setState;
          return AnchoredListView(
            controller: controller,
            itemIds: ids,
            revision: revision,
            resetToken: reset,
            itemBuilder: (context, i) => Container(
              key: ValueKey('row:${ids[i]}'),
              height: 65 + (int.parse(ids[i]) % 3) * 31,
              alignment: Alignment.centerLeft,
              child: Text('Topic ${ids[i]}'),
            ),
            footer: const SizedBox(height: 48),
          );
        }),
      ))),
    ));
  }

  (String, double) visible(WidgetTester tester) {
    final viewport = tester.getRect(find.byType(CustomScrollView));
    final candidates = <(String, double)>[];
    for (final id in ids) {
      final finder = find.byKey(ValueKey('row:$id'));
      if (finder.evaluate().isEmpty) continue;
      final rect = tester.getRect(finder);
      if (rect.bottom > viewport.top && rect.top < viewport.bottom) {
        candidates.add((id, rect.top));
      }
    }
    candidates.sort((a, b) => a.$2.compareTo(b.$2));
    return candidates.first;
  }

  void merge() {
    update(() {
      ids = {...ids, '650', '595', '575', '545', '515', '485', '205', '195'}
          .toList()
        ..sort((a, b) => int.parse(b).compareTo(int.parse(a)));
      revision++;
    });
  }

  testWidgets(
      'sorted insertion preserves a partially visible variable-height row before paint',
      (tester) async {
    await mount(tester);
    controller.jumpTo(937);
    await tester.pump();
    final before = visible(tester);
    merge();
    await tester.pump();
    expect(visible(tester).$1, before.$1);
    expect(visible(tester).$2, closeTo(before.$2, 0.1));
    expect(tester.takeException(), isNull);
    await tester.pump();
    expect(visible(tester).$2, closeTo(before.$2, 0.1));
    expect(ids.toSet().length, ids.length);
    // A second merge must preserve the same row after the origin has changed.
    update(() {
      ids.insert(0, '700');
      revision++;
    });
    await tester.pump();
    expect(visible(tester).$1, before.$1);
    expect(visible(tester).$2, closeTo(before.$2, 0.1));
    // Return-to-top uses the negative minimum of the rebased list.
    await controller.scrollToStart(duration: Duration.zero);
    await tester.pumpAndSettle();
    expect(visible(tester).$1, '700');
  });

  testWidgets('merging while dragging keeps the touched content in place',
      (tester) async {
    await mount(tester);
    controller.jumpTo(937);
    await tester.pump();
    final gesture = await tester
        .startGesture(tester.getCenter(find.byType(CustomScrollView)));
    await gesture.moveBy(const Offset(0, -80));
    await tester.pump();
    final before = visible(tester);
    merge();
    await tester.pump();
    expect(visible(tester).$1, before.$1);
    expect(visible(tester).$2, closeTo(before.$2, 0.1));
    await gesture.moveBy(const Offset(0, -25));
    await tester.pump();
    final after =
        tester.getTopLeft(find.byKey(ValueKey('row:${before.$1}'))).dy;
    expect(after, closeTo(before.$2 - 25, 0.1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'merging during a fling preserves position and continues scrolling',
      (tester) async {
    await mount(tester);
    controller.jumpTo(937);
    await tester.pump();
    await tester.fling(
        find.byType(CustomScrollView), const Offset(0, -180), 900);
    await tester.pump(const Duration(milliseconds: 16));
    final before = visible(tester);
    merge();
    await tester.pump();
    expect(visible(tester).$1, before.$1);
    expect(visible(tester).$2, closeTo(before.$2, 0.1));
    await tester.pump(const Duration(milliseconds: 16));
    final after =
        tester.getTopLeft(find.byKey(ValueKey('row:${before.$1}'))).dy;
    expect(after, lessThan(before.$2));
    expect(after, greaterThan(before.$2 - 50));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'refresh discards the anchor and starts the replacement list at the top',
      (tester) async {
    await mount(tester);
    controller.jumpTo(937);
    await tester.pump();
    merge();
    await tester.pump();
    update(() {
      ids = ['900', '890', '880'];
      revision++;
      reset++;
    });
    await tester.pumpAndSettle();
    expect(visible(tester).$1, '900');
    expect(controller.offset, 0);
    expect(tester.takeException(), isNull);
  });
}
