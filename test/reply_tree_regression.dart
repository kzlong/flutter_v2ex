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

  // Topic 1262802: one author participates in several interleaved conversations.
  const interleaved = [
    ReplyTreeInput(26, 0, 'smelody', []),
    ReplyTreeInput(33, 0, 'zhengqiang64', ['smelody']),
    ReplyTreeInput(35, 0, 'zhengqiang64', ['xscanqianmeng666']),
    ReplyTreeInput(38, 0, 'zhengqiang64', []),
    ReplyTreeInput(40, 0, 'smelody', ['zhengqiang64']),
    ReplyTreeInput(80, 0, 'fds', []),
    ReplyTreeInput(91, 0, 'zhengqiang64', []),
    ReplyTreeInput(97, 0, 'zhengqiang64', ['fds']),
    ReplyTreeInput(155, 91, 'Cruzz', [
      'zhengqiang64',
    ], content: '@zhengqiang64 #91'),
    ReplyTreeInput(160, 0, 'zhengqiang64', ['Cruzz']),
    ReplyTreeInput(171, 0, 'fds', ['zhengqiang64']),
  ];
  void parentOf(List<ReplyTreeInput> input, int floor, int expected) {
    final entries = buildReplyTree(input);
    final entry = entries.singleWhere(
      (e) => input[e.sourceIndex].floor == floor,
    );
    equal(entry.parentFloor, expected);
    equal(entries.map((e) => e.sourceIndex).toSet().length, input.length);
  }

  parentOf(interleaved, 40, 33);
  parentOf(interleaved, 171, 97);
  parentOf(interleaved, 160, 155);
  parentOf(interleaved.reversed.toList(), 40, 33);
  parentOf(interleaved.reversed.toList(), 171, 97);
  // Loading a later page must keep an earlier two-person conversation together.
  parentOf(interleaved.where((r) => r.floor <= 100).toList(), 40, 33);
  // A valid explicit floor remains stronger than the previous direct response.
  parentOf(
    [
      const ReplyTreeInput(1, 0, 'alice', []),
      const ReplyTreeInput(2, 0, 'bob', ['alice']),
      const ReplyTreeInput(3, 0, 'bob', []),
      const ReplyTreeInput(4, 3, 'alice', ['bob'], content: '@bob #3'),
    ],
    4,
    3,
  );
  // Pick the latest direct response to this author, not the first one ever seen.
  parentOf(
    [
      const ReplyTreeInput(1, 0, 'alice', []),
      const ReplyTreeInput(2, 0, 'BOB', ['@Alice']),
      const ReplyTreeInput(3, 0, 'alice', ['bob']),
      const ReplyTreeInput(4, 0, 'bob', ['alice']),
      const ReplyTreeInput(5, 0, 'bob', ['carol']),
      const ReplyTreeInput(6, 0, 'ALICE', ['@Bob']),
    ],
    6,
    4,
  );
  // A floor-only direct reply establishes the same relationship.
  parentOf(
    [
      const ReplyTreeInput(1, 0, 'alice', []),
      const ReplyTreeInput(2, 1, 'bob', [], content: '#1'),
      const ReplyTreeInput(3, 0, 'bob', ['carol']),
      const ReplyTreeInput(4, 0, 'alice', ['bob']),
    ],
    4,
    2,
  );

  // Topic 1263917: a unique literal quotation identifies the earlier source.
  const quotedDiscussion = [
    ReplyTreeInput(
        120,
        0,
        'leona723',
        [
          'Anonono',
        ],
        content: '他就是心里有个气儿想赚个大的证明自己'),
    ReplyTreeInput(125, 0, 'leona723', ['hm279'], content: '现在炒股不赚钱也是事实'),
    ReplyTreeInput(
        136,
        0,
        'haiwgxgcc',
        [
          'leona723',
        ],
        content: '@leona723 “他就是心里有个气儿想赚个大的证明自己”'),
  ];
  parentOf(quotedDiscussion, 136, 120);
  parentOf(quotedDiscussion.reversed.toList(), 136, 120);
  // Repeated quotations are ambiguous; retain the usual conversation rules.
  parentOf(
    [
      ...quotedDiscussion.take(2),
      const ReplyTreeInput(
        126,
        0,
        'leona723',
        [],
        content: '他就是心里有个气儿想赚个大的证明自己',
      ),
      quotedDiscussion.last,
    ],
    136,
    126,
  );
  // Explicit floors are stronger than quotation matches.
  parentOf(
    [
      ...quotedDiscussion.take(2),
      const ReplyTreeInput(
          136,
          125,
          'haiwgxgcc',
          [
            'leona723',
          ],
          content: '@leona723 #125 “他就是心里有个气儿想赚个大的证明自己”'),
    ],
    136,
    125,
  );
  // Multi-recipient replies stay roots and establish a turn for each addressee.
  const multiRecipient = [
    ReplyTreeInput(155, 0, 'NewMoorj', []),
    ReplyTreeInput(157, 0, 'leona723', ['ray2023', 'ziqingzilin']),
    ReplyTreeInput(161, 0, 'leona723', [
      'NewMoorj',
      'ccyixia',
      'fxxkgw',
      'Katrol',
    ]),
    ReplyTreeInput(165, 0, 'leona723', ['Ley']),
    ReplyTreeInput(167, 0, 'NewMoorj', ['leona723']),
    ReplyTreeInput(181, 0, 'ziqingzilin', ['leona723']),
  ];
  for (final input in [multiRecipient, multiRecipient.reversed.toList()]) {
    parentOf(input, 157, 0);
    parentOf(input, 161, 0);
    parentOf(input, 167, 161);
    parentOf(input, 181, 157);
  }
  // A shared current thread takes priority over an old direct exchange.
  const currentDiscussion = [
    ReplyTreeInput(100, 0, 'leona723', []),
    ReplyTreeInput(105, 0, 'fxxkgw', ['leona723']),
    ReplyTreeInput(135, 0, 'ulyssess', []),
    ReplyTreeInput(139, 0, 'fxxkgw', ['ulyssess']),
    ReplyTreeInput(140, 0, 'leona723', ['ulyssess']),
    ReplyTreeInput(141, 0, 'leona723', ['fxxkgw']),
  ];
  parentOf(currentDiscussion, 141, 139);
  parentOf(currentDiscussion.reversed.toList(), 141, 139);
  // Sharing only a distant root must not override the latest direct response.
  parentOf([
    ...currentDiscussion.take(2),
    const ReplyTreeInput(120, 0, 'leona723', []),
    currentDiscussion[2],
    const ReplyTreeInput(136, 120, 'haiwgxgcc', ['leona723']),
    const ReplyTreeInput(137, 135, 'haiwgxgcc', ['ulyssess']),
    ...currentDiscussion.skip(3),
    const ReplyTreeInput(142, 0, 'leona723', ['haiwgxgcc']),
  ], 142, 136);

  // Topic 1264305: #7 immediately supplements #6; #8/#9/#11 answer #7,
  // while #12 still answers the OP's latest direct response at #11.
  const correction = [
    ReplyTreeInput(2, 0, 'ufan0', []),
    ReplyTreeInput(5, 0, 'yualtria3', ['ufan0']),
    ReplyTreeInput(6, 0, 'vruc', ['yualtria3'], content: '赞一个'),
    ReplyTreeInput(7, 0, 'vruc', [], content: '不对，怎么 TF 是这样的'),
    ReplyTreeInput(8, 0, 'yualtria3', ['vruc'], content: '忘记改了'),
    ReplyTreeInput(9, 0, 'yualtria3', ['vruc'], content: '付费代码已经去掉'),
    ReplyTreeInput(10, 0, 'other', []),
    ReplyTreeInput(11, 0, 'yualtria3', ['vruc'], content: '已经改了，感谢提醒'),
    ReplyTreeInput(12, 0, 'vruc', ['yualtria3'], content: '感谢'),
  ];
  for (final input in [correction, correction.reversed.toList()]) {
    parentOf(input, 8, 7);
    parentOf(input, 9, 7);
    parentOf(input, 11, 7);
    parentOf(input, 12, 11);
    parentOf(input, 7, 0);
  }
  // A chain of immediate unaddressed supplements reaches its latest message.
  parentOf([
    ...correction.take(4),
    const ReplyTreeInput(8, 0, 'vruc', [], content: '再补充一点'),
    const ReplyTreeInput(9, 0, 'yualtria3', ['vruc']),
  ], 9, 8);
  // Addressing somebody else starts another discussion, not a supplement.
  parentOf([
    ...correction.take(3),
    const ReplyTreeInput(7, 0, 'vruc', ['other']),
    const ReplyTreeInput(8, 0, 'yualtria3', ['vruc']),
  ], 8, 6);
  // Explicit references still override a continuation.
  parentOf([
    ...correction.take(4),
    const ReplyTreeInput(8, 6, 'yualtria3', ['vruc'], content: '@vruc #6'),
  ], 8, 6);
  // A nonconsecutive post is not automatically a continuation of an old turn.
  parentOf([
    ...correction.take(3),
    const ReplyTreeInput(7, 0, 'other', []),
    const ReplyTreeInput(8, 0, 'vruc', []),
    const ReplyTreeInput(9, 0, 'yualtria3', ['vruc']),
  ], 9, 6);

  // Deep descendants still need the pending sibling rail beyond visual depth 3.
  final deep = buildReplyTree([
    const ReplyTreeInput(1, 0, 'a', []),
    const ReplyTreeInput(2, 1, 'b', []),
    const ReplyTreeInput(3, 2, 'c', []),
    const ReplyTreeInput(4, 3, 'd', []),
    const ReplyTreeInput(5, 4, 'e', []),
    const ReplyTreeInput(6, 5, 'f', []),
    const ReplyTreeInput(7, 6, 'g', []),
    const ReplyTreeInput(8, 4, 'h', []),
  ]);
  equal(deep.singleWhere((e) => e.sourceIndex == 6).depth, 6);
  equal(
    deep.singleWhere((e) => e.sourceIndex == 6).hasDeepAncestorSibling,
    true,
  );
  equal(
    deep.singleWhere((e) => e.sourceIndex == 7).hasDeepAncestorSibling,
    false,
  );
  equal(deep.every((e) => e.ancestorContinues.length <= 3), true);
  print('Reply tree, connector geometry and statistics regressions passed.');
}
