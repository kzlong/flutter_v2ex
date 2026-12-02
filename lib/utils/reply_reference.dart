/// Parses an explicit V2EX reply-floor reference from a reply body.
class ReplyReference {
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
