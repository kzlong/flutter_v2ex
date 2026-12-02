/// Counts are recognized by their labels, never by their position among spans.
class TopicStatistics {
  static int? replies(String text) => _read(text,
      RegExp(r'([\d,，]+)\s*(?:条?\s*回复|repl(?:y|ies))', caseSensitive: false));
  static int? visits(String text) => _read(text,
      RegExp(r'([\d,，]+)\s*(?:次?\s*点击|views?)', caseSensitive: false));
  static int? _read(String text, RegExp pattern) {
    final value = pattern.firstMatch(text)?.group(1);
    return value == null ? null : int.tryParse(value.replaceAll(RegExp('[,，]'), ''));
  }
}
