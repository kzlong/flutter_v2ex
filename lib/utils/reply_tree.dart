import 'reply_reference.dart';

/// Keep text readable while allowing arbitrarily deep conversation branches.
const replyTreeMaxVisualDepth = 3;

class ReplyTreeEntry {
  final int sourceIndex;
  final int depth;
  final List<bool> ancestorContinues;
  final bool hasNextSibling;
  final bool hasChildren;
  final int descendantCount;
  final int parentFloor;
  final bool inferred;
  final bool referenceConflict;
  final bool parentMissing;
  final bool hasDeepAncestorSibling;
  const ReplyTreeEntry(
    this.sourceIndex,
    this.depth, {
    this.ancestorContinues = const [],
    this.hasNextSibling = false,
    this.hasChildren = false,
    this.descendantCount = 0,
    this.parentFloor = 0,
    this.inferred = false,
    this.referenceConflict = false,
    this.parentMissing = false,
    this.hasDeepAncestorSibling = false,
  });
}

class ReplyTreeInput {
  final int floor;
  final int parentFloor;
  final String author;
  final List<String> mentions;
  final String content;
  const ReplyTreeInput(
    this.floor,
    this.parentFloor,
    this.author,
    this.mentions, {
    this.content = '',
  });
}

String _username(String value) =>
    value.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase();
final _explicitReference = RegExp(r'(?:^|\s)#\s*\d+\b');

/// Explicit floors take precedence. A single @mention first continues the latest
/// direct response between these two authors, then falls back to the latest post.
/// Floor order controls inference; source order controls presentation.
List<ReplyTreeEntry> buildReplyTree(List<ReplyTreeInput> replies) {
  final byFloor = <int, int>{};
  for (var i = 0; i < replies.length; i++) {
    if (replies[i].floor > 0) byFloor[replies[i].floor] = i;
  }
  final chronological = List.generate(replies.length, (i) => i)
    ..sort((a, b) => replies[a].floor.compareTo(replies[b].floor));
  final latestByAuthor = <String, int>{};
  final latestDirectedReply = <String, Map<String, int>>{};
  final parents = <int, int>{};
  final inferred = <int>{};
  final conflicts = <int>{};
  final missing = <int>{};
  for (final i in chronological) {
    final r = replies[i];
    if (r.floor <= 0) continue;
    final author = _username(r.author);
    final mentions = r.mentions
        .map(_username)
        .where((name) => name.isNotEmpty)
        .toSet();
    int? parent;
    String? inferredAuthor;
    if (r.parentFloor > 0) {
      if (r.parentFloor < r.floor) {
        parent = byFloor[r.parentFloor];
        if (parent == null) {
          missing.add(i);
        } else {
          final paired = ReplyReference.extractAuthorsForFloor(
            r.content,
            floor: r.parentFloor,
          );
          if (paired.isNotEmpty &&
              (paired.length != 1 ||
                  !paired.contains(_username(replies[parent].author)))) {
            conflicts.add(i);
            parent = null;
            if (paired.length == 1) inferredAuthor = paired.single;
          }
        }
      }
    } else if (!_explicitReference.hasMatch(r.content)) {
      if (mentions.length == 1) inferredAuthor = mentions.single;
    }
    if (inferredAuthor != null) {
      // Other conversations by the same author must not steal this reply.
      final previousTurn = inferredAuthor == author
          ? null
          : latestDirectedReply[inferredAuthor]?[author];
      final candidate = previousTurn ?? latestByAuthor[inferredAuthor];
      if (candidate != null && replies[candidate].floor < r.floor) {
        parent = candidate;
        inferred.add(i);
      }
    }
    if (parent != null) parents[i] = parent;
    final recipient = parent != null
        ? _username(replies[parent].author)
        : mentions.length == 1
        ? mentions.single
        : null;
    if (recipient != null && recipient != author) {
      latestDirectedReply.putIfAbsent(author, () => {})[recipient] = i;
    }
    latestByAuthor[author] = i;
  }
  final counts = List.filled(replies.length, 0);
  for (final i in chronological.reversed) {
    final parent = parents[i];
    if (parent != null) counts[parent] += counts[i] + 1;
  }
  final children = <int, List<int>>{};
  final roots = <int>[];
  for (var i = 0; i < replies.length; i++) {
    final parent = parents[i];
    if (parent == null) {
      roots.add(i);
    } else {
      children.putIfAbsent(parent, () => []).add(i);
    }
  }
  ReplyTreeEntry entry(
    int i,
    int depth,
    List<bool> ancestors,
    bool next, {
    bool deepAncestorSibling = false,
  }) => ReplyTreeEntry(
    i,
    depth,
    ancestorContinues: ancestors,
    hasNextSibling: next,
    hasChildren: counts[i] > 0,
    descendantCount: counts[i],
    parentFloor: parents[i] == null ? 0 : replies[parents[i]!].floor,
    inferred: inferred.contains(i),
    referenceConflict: conflicts.contains(i),
    parentMissing: missing.contains(i),
    hasDeepAncestorSibling: deepAncestorSibling,
  );
  final result = <ReplyTreeEntry>[];
  final stack = <ReplyTreeEntry>[
    for (var i = roots.length - 1; i >= 0; i--)
      entry(roots[i], 0, const [], i < roots.length - 1),
  ];
  while (stack.isNotEmpty) {
    final current = stack.removeLast();
    result.add(current);
    final siblings = children[current.sourceIndex] ?? <int>[];
    for (var i = siblings.length - 1; i >= 0; i--) {
      stack.add(
        entry(
          siblings[i],
          current.depth + 1,
          current.depth < replyTreeMaxVisualDepth
              ? [...current.ancestorContinues, current.hasNextSibling]
              : current.ancestorContinues,
          i < siblings.length - 1,
          deepAncestorSibling:
              current.hasDeepAncestorSibling ||
              (current.depth >= replyTreeMaxVisualDepth &&
                  current.hasNextSibling),
        ),
      );
    }
  }
  return result;
}
