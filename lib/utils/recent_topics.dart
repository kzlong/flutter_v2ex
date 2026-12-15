import '../models/web/item_tab_topic.dart';

/// Sort only the incoming page. Keep existing cards and their order stable
/// even if a later page contains newer topics or updated duplicates.
List<TabTopicItem> mergeRecentTopics(
  List<TabTopicItem> previous,
  List<TabTopicItem> incoming, {
  required bool refresh,
}) {
  final seen = refresh ? <String>{} : previous.map((t) => t.topicId).toSet();
  final page = incoming.where((t) => seen.add(t.topicId)).toList()
    ..sort(
      (a, b) => (int.tryParse(b.topicId) ?? 0)
          .compareTo(int.tryParse(a.topicId) ?? 0),
    );
  return refresh ? page : [...previous, ...page];
}
