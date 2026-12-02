/// A reply's position in the chronological source list and its tree depth.
class ReplyTreeEntry {
  final int sourceIndex;
  final int depth;
  const ReplyTreeEntry(this.sourceIndex, this.depth);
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
  final stack = roots.reversed.map((i) => ReplyTreeEntry(i, 0)).toList();
  while (stack.isNotEmpty) {
    final entry = stack.removeLast();
    result.add(entry);
    for (final child in (children[entry.sourceIndex] ?? <int>[]).reversed) {
      stack.add(ReplyTreeEntry(child, entry.depth + 1));
    }
  }
  return result;
}
