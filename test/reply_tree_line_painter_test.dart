import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_v2ex/components/topic/reply_tree_line_painter.dart';
import 'package:flutter_v2ex/utils/reply_tree.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<ByteData> render(ReplyTreeEntry entry) async {
    final recorder = ui.PictureRecorder();
    ReplyTreeLinePainter(
      Colors.grey,
      entry,
    ).paint(Canvas(recorder), const Size(160, 120));
    final picture = recorder.endRecording();
    final image = await picture.toImage(160, 120);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    image.dispose();
    picture.dispose();
    return bytes;
  }

  bool ink(ByteData pixels, int x, int y) =>
      pixels.getUint8((y * 160 + x) * 4 + 3) > 20;
  bool railBetween(ByteData pixels, int x, int top, int bottom) =>
      List.generate(bottom - top, (i) => ink(pixels, x, i + top)).any((v) => v);

  test('depth 4 and beyond retain a dashed branch to the avatar', () async {
    for (final depth in [4, 5, 12]) {
      final pixels = await render(ReplyTreeEntry(0, depth));
      expect(railBetween(pixels, 74, 0, 24), isTrue);
      expect(
        List.generate(11, (i) => ink(pixels, i + 74, 24)).any((v) => v),
        isTrue,
      );
      expect(railBetween(pixels, 74, 35, 119), isFalse);
    }
  });
  test('rail at the indentation limit continues to children', () async {
    for (final depth in [3, 4, 12]) {
      final pixels = await render(ReplyTreeEntry(0, depth, hasChildren: true));
      expect(railBetween(pixels, 74, 90, 119), isTrue);
      // Reaching the indent limit must not draw down through the avatar/body.
      expect(railBetween(pixels, 98, 40, 119), isFalse);
    }
  });
  test(
    'deep ancestor sibling keeps the compressed rail until the branch returns',
    () async {
      final pixels = await render(
        const ReplyTreeEntry(0, 7, hasDeepAncestorSibling: true),
      );
      expect(railBetween(pixels, 74, 90, 119), isTrue);
    },
  );
  test(
    'long rails contain visible dashes separated by transparent gaps',
    () async {
      final pixels = await render(
        const ReplyTreeEntry(0, 4, hasNextSibling: true),
      );
      final samples = List.generate(80, (i) => ink(pixels, 74, i + 35));
      expect(samples.any((v) => v), isTrue);
      expect(samples.any((v) => !v), isTrue);
    },
  );
  test(
    'ancestor rails survive a deep branch and stop when no longer needed',
    () async {
      final withAncestors = await render(
        const ReplyTreeEntry(0, 6, ancestorContinues: [false, true, true]),
      );
      expect(railBetween(withAncestors, 26, 60, 119), isTrue);
      expect(railBetween(withAncestors, 50, 60, 119), isTrue);
      final without = await render(const ReplyTreeEntry(0, 6));
      expect(railBetween(without, 26, 60, 119), isFalse);
      expect(railBetween(without, 50, 60, 119), isFalse);
    },
  );
}
