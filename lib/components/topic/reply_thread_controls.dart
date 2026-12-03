import 'package:flutter/material.dart';
import 'package:flutter_v2ex/utils/reply_tree.dart';

class ReplyThreadControls extends StatelessWidget {
  final ReplyTreeEntry entry;
  final bool collapsed;
  final VoidCallback onToggle;
  final VoidCallback onContext;
  const ReplyThreadControls({
    super.key,
    required this.entry,
    required this.collapsed,
    required this.onToggle,
    required this.onContext,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (!entry.hasChildren &&
        !entry.inferred &&
        !entry.referenceConflict &&
        !entry.parentMissing) {
      return const SizedBox.shrink();
    }
    final label = entry.inferred
        ? '推断回复 #' + entry.parentFloor.toString()
        : entry.parentMissing
        ? '父评论未加载'
        : '引用楼层不一致';
    return Padding(
      padding: const EdgeInsets.only(left: 40, right: 8, bottom: 4),
      child: Wrap(
        spacing: 4,
        children: [
          if (entry.inferred || entry.referenceConflict || entry.parentMissing)
            Tooltip(
              message: entry.referenceConflict
                  ? '原文楼层与 @用户不一致，关联按该用户最近的发言推断，点击查看上下文'
                  : entry.parentMissing
                  ? '引用的楼层尚未加载，可加载完整讨论查看'
                  : '按被 @用户最近的发言推断，点击查看上下文',
              child: TextButton.icon(
                onPressed: onContext,
                icon: Icon(
                  entry.referenceConflict
                      ? Icons.help_outline
                      : Icons.forum_outlined,
                  size: 13,
                ),
                label: Text(label),
                style: TextButton.styleFrom(
                  foregroundColor: colors.outline,
                  textStyle: const TextStyle(fontSize: 11),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          if (entry.hasChildren)
            TextButton.icon(
              onPressed: onToggle,
              icon: Icon(
                collapsed ? Icons.expand_more : Icons.expand_less,
                size: 16,
              ),
              label: Text(
                (collapsed ? '展开 ' : '收起 ') +
                    entry.descendantCount.toString() +
                    ' 条回复',
              ),
              style: TextButton.styleFrom(
                textStyle: const TextStyle(fontSize: 11),
                visualDensity: VisualDensity.compact,
              ),
            ),
        ],
      ),
    );
  }
}
