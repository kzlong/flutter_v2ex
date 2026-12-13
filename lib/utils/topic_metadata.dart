import 'package:html/dom.dart' as dom;

/// Read only the topic header metadata, never reply times or view counters.
class TopicMetadata {
  static final _absolute =
      RegExp(r'\d{4}-\d{2}-\d{2}[ T]\d{2}:\d{2}(?::\d{2})?');
  static final _relative = RegExp(
      r'(?:\d+\s*(?:秒|分钟|小时|天|个月|年)\s*)+前|(?:\d+\s*(?:seconds?|secs?|minutes?|mins?|hours?|h|days?|months?|years?)\s*)+ago|just now',
      caseSensitive: false);

  static String createdTime(dom.Element header) {
    final metadata = header.querySelector('small');
    if (metadata == null) return '';
    // Modern pages expose the exact publication time in the tooltip.
    for (final element in metadata.querySelectorAll('span[title], time')) {
      for (final value in [
        element.attributes['datetime'] ?? '',
        element.attributes['title'] ?? '',
        element.text,
      ]) {
        final absolute = _absolute.firstMatch(value);
        if (absolute != null) {
          return absolute.group(0)!.replaceFirst('T', ' ');
        }
      }
    }
    // Older/mobile layouts contain "author at ...", or "author · ... · views".
    final text = metadata.clone(true);
    for (final link in text.querySelectorAll('a')) {
      link.remove();
    }
    return _absolute.firstMatch(text.text)?.group(0)?.replaceFirst('T', ' ') ??
        _relative.firstMatch(text.text)?.group(0)?.trim() ??
        '';
  }
}
