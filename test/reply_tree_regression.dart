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
  // A username-only reply follows that author's latest earlier post.
  check([
    ReplyTreeInput(2, 0, 'goodSleep', []),
    ReplyTreeInput(4, 0, 'goodSleep', []),
    ReplyTreeInput(41, 4, 'myarsenal', ['goodSleep']),
    ReplyTreeInput(60, 0, 'chatseek', ['goodSleep']),
  ], '2:0,4:0,41:1,60:1');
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
  // Topic 1204198: #17 conflicts with #12; infer #14 by the paired @author.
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
  ], '4:0,14:1,17:2,24:3,12:0,13:0,15:1,25:2');
  // An agreeing explicit floor still disambiguates multiple posts by an author.
  // An unrelated @mention elsewhere must not invalidate an explicit reference.
  check([
    const ReplyTreeInput(1, 0, 'Alice', []),
    const ReplyTreeInput(2, 0, 'Alice', []),
    const ReplyTreeInput(3, 1, 'bob', ['Alice'], content: '@ALICE #1'),
    const ReplyTreeInput(4, 2, 'carol', ['bob'], content: '#2 也给 @bob 看'),
  ], '1:0,3:1,2:0,4:1');
  // Conflicting references may fall back to @author, explicitly marked inferred.
  check([
    const ReplyTreeInput(1, 0, 'alice', []),
    const ReplyTreeInput(2, 0, 'bob', []),
    const ReplyTreeInput(3, 1, 'carol', ['bob'], content: '@bob #1'),
  ], '1:0,2:0,3:1');
  final conversation = buildReplyTree([
    const ReplyTreeInput(1, 0, 'alice', []),
    const ReplyTreeInput(2, 0, 'bob', []),
    const ReplyTreeInput(3, 1, 'carol', ['bob'], content: '@bob #1'),
    const ReplyTreeInput(4, 0, 'dave', ['carol']),
    const ReplyTreeInput(5, 0, 'eve', []),
  ]);
  final inferred = conversation.singleWhere((e) => e.sourceIndex == 2);
  equal(inferred.parentFloor, 2);
  equal(inferred.inferred, true);
  equal(inferred.referenceConflict, true);
  equal(conversation[1].descendantCount, 2);
  equal(
    visibleReplyTree(conversation, {1}).map((e) => e.sourceIndex).join(','),
    '0,1,4',
  );
  equal(
    visibleReplyTree(conversation, {2}).map((e) => e.sourceIndex).join(','),
    '0,1,2,4',
  );
  equal(visibleReplyTree(conversation, {}).length, 5);
  final missing = buildReplyTree([
    const ReplyTreeInput(10, 0, 'alice', []),
    const ReplyTreeInput(20, 4, 'bob', ['alice'], content: '@alice #4'),
  ]);
  equal(missing[1].parentMissing, true);
  equal(missing[1].inferred, false);
  // A page arriving later restores a missing explicit parent.
  check([
    const ReplyTreeInput(4, 0, 'alice', []),
    const ReplyTreeInput(10, 0, 'alice', []),
    const ReplyTreeInput(20, 4, 'bob', ['alice'], content: '@alice #4'),
  ], '4:0,20:1,10:0');
  // Inference uses floor chronology even with a descending source list.
  check([
    const ReplyTreeInput(4, 0, 'bob', ['alice']),
    const ReplyTreeInput(3, 0, 'alice', []),
    const ReplyTreeInput(2, 0, 'alice', ['alice']),
    const ReplyTreeInput(1, 0, 'alice', []),
  ], '3:0,4:1,1:0,2:1');
  // Invalid/ambiguous explicit references must not become username guesses.
  check([
    const ReplyTreeInput(1, 0, 'alice', []),
    const ReplyTreeInput(2, 0, 'bob', ['alice'], content: '@alice #1 #2'),
    const ReplyTreeInput(3, 0, 'carol', ['alice', 'bob']),
  ], '1:0,2:0,3:0');
  print('Reply tree, connector geometry and statistics regressions passed.');
}
