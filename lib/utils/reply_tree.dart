/// A reply's position in the chronological source list and its tree depth.
class ReplyTreeEntry {
  final int sourceIndex;
  final int depth;
  final List<bool> ancestorContinues;
  final bool hasNextSibling;
  final bool hasChildren;
  const ReplyTreeEntry(this.sourceIndex, this.depth, {
    this.ancestorContinues = const [],
    this.hasNextSibling = false,
    this.hasChildren = false,
  });
}

class ReplyTreeInput {
  final int floor;
  final int parentFloor;
  final String author;
  final List<String> mentions;
  const ReplyTreeInput(this.floor, this.parentFloor, this.author, this.mentions);
}

/// Explicit floors take precedence. A mention alone is resolved only when
/// exactly one earlier reply belongs to that author; ambiguous replies stay roots.
List<ReplyTreeEntry> buildReplyTree(List<ReplyTreeInput> replies) {
  final byFloor = <int, int>{};
  final authors = <String, List<int>>{};
  for (var i = 0; i < replies.length; i++) {
    final r = replies[i];
    if (r.floor <= 0) continue;
    byFloor[r.floor] = i;
    authors.putIfAbsent(r.author.toLowerCase(), () => []).add(i);
  }
  final children = <int, List<int>>{};
  final roots = <int>[];
  for (var i = 0; i < replies.length; i++) {
    final r = replies[i];
    int? parent;
    if (r.parentFloor > 0 && r.parentFloor < r.floor) {
      parent = byFloor[r.parentFloor];
    } else if (r.parentFloor == 0 && r.floor > 0) {
      final mentions = r.mentions
          .map((name) => name.replaceFirst(RegExp(r'^@'), '').toLowerCase())
          .where((name) => name.isNotEmpty)
          .toSet();
      if (mentions.length == 1) {
        final candidates = (authors[mentions.single] ?? <int>[])
            .where((index) => replies[index].floor < r.floor).toList();
        if (candidates.length == 1) parent = candidates.single;
      }
    }
    if (parent == null) {
      roots.add(i);
    } else {
      children.putIfAbsent(parent, () => []).add(i);
    }
  }
  final result = <ReplyTreeEntry>[];
  final stack = <ReplyTreeEntry>[
    for (var i = roots.length - 1; i >= 0; i--)
      ReplyTreeEntry(roots[i], 0,
          hasNextSibling: i < roots.length - 1,
          hasChildren: children[roots[i]]?.isNotEmpty ?? false),
  ];
  while (stack.isNotEmpty) {
    final entry = stack.removeLast();
    result.add(entry);
    final siblings = children[entry.sourceIndex] ?? <int>[];
    for (var i = siblings.length - 1; i >= 0; i--) {
      stack.add(ReplyTreeEntry(siblings[i], entry.depth + 1,
          ancestorContinues: [...entry.ancestorContinues, entry.hasNextSibling],
          hasNextSibling: i < siblings.length - 1,
          hasChildren: children[siblings[i]]?.isNotEmpty ?? false));
    }
  }
  return result;
}
