import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_v2ex/models/web/item_tab_topic.dart';
import 'package:flutter_v2ex/utils/recent_topics.dart';

TabTopicItem topic(String id, String time) => TabTopicItem()
  ..topicId = id
  ..lastReplyTime = time;

void main() {
  test(
    'sort each page by numeric ID and append only unseen topics',
    () {
      final first = mergeRecentTopics([], [
        topic('99', 'Just Now'),
        topic('101', '1 day ago'),
        topic('100', '2h ago'),
      ], refresh: true);
      expect(first.map((t) => t.topicId), ['101', '100', '99']);
      final duplicate = topic('100', 'Just Now');
      final merged = mergeRecentTopics(
          first,
          [
            topic('98', 'Just Now'),
            duplicate,
            topic('102', '3h ago'),
            topic('98', 'duplicate'),
          ],
          refresh: false);
      expect(merged.map((t) => t.topicId), ['101', '100', '99', '102', '98']);
      expect(merged.singleWhere((t) => t.topicId == '100'), same(first[1]));
      expect(
        mergeRecentTopics(
                merged,
                [
                  topic('103', ''),
                ],
                refresh: true)
            .map((t) => t.topicId),
        ['103'],
      );
      expect(mergeRecentTopics(merged, [duplicate], refresh: false), merged);
      expect(
          mergeRecentTopics(merged, [duplicate], refresh: true), [duplicate]);
      expect(mergeRecentTopics(merged, [], refresh: false).length, 5);
      expect(mergeRecentTopics(merged, [], refresh: true), isEmpty);
    },
  );
}
