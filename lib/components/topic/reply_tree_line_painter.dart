import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_v2ex/utils/reply_tree.dart';

/// Compress indentation, not the connection to the rest of the conversation.
class ReplyTreeLinePainter extends CustomPainter {
  final Color color;
  final ReplyTreeEntry entry;
  ReplyTreeLinePainter(this.color, this.entry);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    final depth = entry.depth.clamp(0, replyTreeMaxVisualDepth);
    const avatarY = 24.0;
    double x(int level) => 26 + level * 24.0;
    void dashed(Offset from, Offset to) {
      final delta = to - from;
      final length = delta.distance;
      if (length <= 0) return;
      final direction = delta / length;
      for (var offset = 0.0; offset < length; offset += 6) {
        canvas.drawLine(
          from + direction * offset,
          from + direction * math.min(offset + 3, length),
          paint,
        );
      }
    }

    void vertical(int level, double top, double bottom) {
      if (bottom > top) dashed(Offset(x(level), top), Offset(x(level), bottom));
    }

    for (var level = 0; level < depth - 1; level++) {
      if (entry.ancestorContinues.length > level + 1 &&
          entry.ancestorContinues[level + 1]) {
        vertical(level, 0, size.height);
      }
    }
    if (depth > 0) {
      final compressed = entry.depth >= replyTreeMaxVisualDepth;
      final continues =
          entry.hasNextSibling ||
          (compressed && (entry.hasChildren || entry.hasDeepAncestorSibling));
      vertical(depth - 1, 0, continues ? size.height : avatarY);
      dashed(Offset(x(depth - 1), avatarY), Offset(x(depth) - 13, avatarY));
    }
    if (entry.hasChildren && depth < replyTreeMaxVisualDepth) {
      vertical(depth, 38, size.height);
    }
  }

  @override
  bool shouldRepaint(covariant ReplyTreeLinePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.entry != entry;
}
