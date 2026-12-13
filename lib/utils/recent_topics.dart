import '../models/web/item_tab_topic.dart';

/// V2EX topic IDs increase with publication order. Reply timestamps and the
/// server's listing position must not determine this tab's ordering.
/// Merge every loaded page before sorting, so page boundaries cannot reset it.
List<TabTopicItem> mergeRecentTopics(
  List<TabTopicItem> previous,
  List<TabTopicItem> incoming, {
  required bool refresh,
}) {
  final byId = <String, TabTopicItem>{
    if (!refresh)
      for (final topic in previous) topic.topicId: topic,
    for (final topic in incoming) topic.topicId: topic,
  };
  return byId.values.toList()
    ..sort(
      (a, b) => (int.tryParse(b.topicId) ?? 0)
          .compareTo(int.tryParse(a.topicId) ?? 0),
    );
}
