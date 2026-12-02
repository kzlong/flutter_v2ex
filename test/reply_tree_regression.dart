import '../lib/utils/reply_tree.dart';
import '../lib/utils/topic_statistics.dart';

void check(List<ReplyTreeInput> input, String expected) {
  final result = buildReplyTree(input);
  final actual = result
      .map((e) => '${input[e.sourceIndex].floor}:${e.depth}')
      .join(',');
  if (actual != expected) throw StateError('Expected $expected, got $actual');
  if (result.map((e) => e.sourceIndex).toSet().length != input.length) {
    throw StateError('Replies lost or duplicated');
  }
}

void main() {
  void equal(Object? value, Object? expected) {
    if (value != expected) throw StateError('Expected $expected, got $value');
  }

  equal(TopicStatistics.replies('97 条回复 • 2026-12-02'), 97);
  equal(TopicStatistics.replies('1,234 replies • 2026'), 1234);
  equal(TopicStatistics.replies('1 day ago'), null);
  equal(TopicStatistics.visits('space2020 · 1 day ago · 5,878 views'), 5878);
  equal(TopicStatistics.visits('at 9 小时前，1608 次点击'), 1608);
  equal(TopicStatistics.visits('1 day ago'), null);
  final geometry = buildReplyTree([
    ReplyTreeInput(1, 0, 'a', []),
    ReplyTreeInput(2, 1, 'b', []),
    ReplyTreeInput(3, 2, 'c', []),
    ReplyTreeInput(4, 1, 'd', []),
  ]);
  equal(geometry[0].hasChildren, true);
  equal(geometry[1].hasNextSibling, true);
  equal(geometry[2].ancestorContinues[1], true);
  equal(geometry[3].hasNextSibling, false);
  equal(geometry[3].hasChildren, false);

  // Topic 1261156: #10 mentions the unique author of #8; #11 replies to #10.
  check([
    ReplyTreeInput(8, 0, 'wfd0807', []),
    ReplyTreeInput(9, 0, 'skyfore', []),
    ReplyTreeInput(10, 0, 'Yharnam', ['wfd0807']),
    ReplyTreeInput(11, 0, 'wfd0807', ['Yharnam']),
  ], '8:0,10:1,11:2,9:0');
  // Multiple previous replies from an author do not identify a unique parent.
  check([
    ReplyTreeInput(2, 0, 'goodSleep', []),
    ReplyTreeInput(4, 0, 'goodSleep', []),
    ReplyTreeInput(41, 4, 'myarsenal', ['goodSleep']),
    ReplyTreeInput(60, 0, 'chatseek', ['goodSleep']),
  ], '2:0,4:0,41:1,60:0');
  // Missing explicit parent stays a root even when a mentioned author is loaded.
  check([
    ReplyTreeInput(10, 0, 'alice', []),
    ReplyTreeInput(20, 4, 'bob', ['alice']),
  ], '10:0,20:0');
  // Descending source order still produces parent-before-child trees.
  check([
    ReplyTreeInput(11, 10, 'c', []),
    ReplyTreeInput(10, 8, 'b', []),
    ReplyTreeInput(9, 0, 'd', []),
    ReplyTreeInput(8, 0, 'a', []),
  ], '9:0,8:0,10:1,11:2');
  check([
    ReplyTreeInput(1, 1, 'a', []),
    ReplyTreeInput(2, 3, 'b', []),
    ReplyTreeInput(3, 0, 'c', ['a', 'b']),
  ], '1:0,2:0,3:0');
  check([], '');
  // Topic 1204198: #17 mentions ovovovovo but mistypes #12 (keepfun).
  // Both #13 and #14 belong to ovovovovo, so guessing a replacement is unsafe.
  check([
    const ReplyTreeInput(4, 0, 'naver1', []),
    const ReplyTreeInput(12, 0, 'keepfun', []),
    const ReplyTreeInput(13, 0, 'ovovovovo', []),
    const ReplyTreeInput(14, 0, 'ovovovovo', ['naver1']),
    const ReplyTreeInput(15, 13, 'florentino', [
      'ovovovovo',
    ], content: '@ovovovovo #13'),
    const ReplyTreeInput(17, 12, 'CouleurApp', [
      'ovovovovo',
    ], content: '@ovovovovo #12'),
    const ReplyTreeInput(24, 0, 'ovovovovo', ['CouleurApp']),
    const ReplyTreeInput(25, 0, 'ovovovovo', ['florentino']),
  ], '4:0,14:1,12:0,13:0,15:1,25:2,17:0,24:1');
  // An agreeing explicit floor still disambiguates multiple posts by an author.
  // An unrelated @mention elsewhere must not invalidate an explicit reference.
  check([
    const ReplyTreeInput(1, 0, 'Alice', []),
    const ReplyTreeInput(2, 0, 'Alice', []),
    const ReplyTreeInput(3, 1, 'bob', ['Alice'], content: '@ALICE #1'),
    const ReplyTreeInput(4, 2, 'carol', ['bob'], content: '#2 也给 @bob 看'),
  ], '1:0,3:1,2:0,4:1');
  // A conflict must not silently fall back to even a unique mentioned author.
  check([
    const ReplyTreeInput(1, 0, 'alice', []),
    const ReplyTreeInput(2, 0, 'bob', []),
    const ReplyTreeInput(3, 1, 'carol', ['bob'], content: '@bob #1'),
  ], '1:0,2:0,3:0');
  print('Reply tree, connector geometry and statistics regressions passed.');
}
