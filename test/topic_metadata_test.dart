import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart';
import 'package:flutter_v2ex/utils/topic_metadata.dart';

String publication(String markup) =>
    TopicMetadata.createdTime(parseFragment(markup).querySelector('.header')!);

void main() {
  test('reads the exact publication time rather than author or relative text', () {
    expect(publication('<div class="header"><small>'
        '<a href="/member/YoungKing6">YoungKing6</a> · '
        '<span title="2026-12-13 08:30:12 +08:00">2 hours ago</span> · '
        '216 views</small></div>'), '2026-12-13 08:30:12');
  });
  test('supports Chinese and legacy text metadata', () {
    expect(publication('<div class="header"><small><a>作者</a> at '
        '2026-12-13 08:30:12 +08:00，216 次点击</small></div>'),
        '2026-12-13 08:30:12');
    expect(publication('<div class="header"><small><a>作者</a> at '
        '9 小时 26 分钟前，1608 次点击</small></div>'), '9 小时 26 分钟前');
    expect(publication('<div class="header"><small><a>author</a> · '
        '1 day ago · 216 views</small></div>'), '1 day ago');
  });
  test('supports time datetime and ignores reply dates outside the header', () {
    expect(publication('<div class="header"><small><a>author</a> '
        '<time datetime="2026-12-13T08:30:12+08:00">today</time>'
        '</small></div><span title="2026-12-14 09:00:00">reply</span>'),
        '2026-12-13 08:30:12');
  });
  test('does not invent a date from username or view counts', () {
    expect(publication('<div class="header"><small><a>YoungKing6</a>'
        ' · 216 views</small></div>'), '');
    expect(publication('<div class="header"><h1>Title</h1></div>'), '');
  });
}
