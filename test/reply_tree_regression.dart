import '../lib/utils/reply_tree.dart';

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
  print('6 reply tree regression cases passed.');
}

