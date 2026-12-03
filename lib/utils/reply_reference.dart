/// Parses an explicit V2EX reply-floor reference from a reply body.
class ReplyReference {
  /// Authors explicitly paired with this floor, as in `@alice #4`.
  /// Other mentions elsewhere in the body do not contradict a floor reference.
  static Set<String> extractAuthorsForFloor(
    String content, {
    required int floor,
  }) {
    if (floor <= 0 || content.isEmpty) return {};
    return RegExp(r'@([A-Za-z0-9_-]+)\s+#\s*(\d+)\b')
        .allMatches(content)
        .where((match) => int.tryParse(match.group(2)!) == floor)
        .map((match) => match.group(1)!.toLowerCase())
        .toSet();
  }

  /// Returns the unique earlier floor referenced as `#N`.
  ///
  /// A missing, future, self, or ambiguous reference returns null so the UI
  /// can keep the reply at the root instead of guessing a parent by username.
  static int? extractFloor(String content, {required int currentFloor}) {
    if (currentFloor <= 1 || content.isEmpty) return null;

    final floors = RegExp(r'(?:^|\s)#\s*(\d+)\b')
        .allMatches(content)
        .map((match) => int.tryParse(match.group(1) ?? ''))
        .whereType<int>()
        .where((floor) => floor > 0 && floor < currentFloor)
        .toSet();

    return floors.length == 1 ? floors.single : null;
  }
}
