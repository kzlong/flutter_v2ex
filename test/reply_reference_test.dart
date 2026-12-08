import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_v2ex/utils/reply_reference.dart';

void main() {
  group('ReplyReference.extractAuthorsForFloor', () {
    test('reads the author paired with the referenced floor', () {
      expect(
        ReplyReference.extractAuthorsForFloor('@ovovovovo #12', floor: 12),
        {'ovovovovo'},
      );
    });

    test('normalizes case, whitespace and leading zeroes', () {
      expect(ReplyReference.extractAuthorsForFloor('@Alice\n# 04', floor: 4), {
        'alice',
      });
    });

    test('ignores unrelated mentions and other floors', () {
      expect(
        ReplyReference.extractAuthorsForFloor(
          '#4 这条也给 @bob 看，@carol #2',
          floor: 4,
        ),
        isEmpty,
      );
    });

    test('collects repeated references without duplicate authors', () {
      expect(
        ReplyReference.extractAuthorsForFloor(
          '@Alice #4 @alice #4 @bob #4',
          floor: 4,
        ),
        {'alice', 'bob'},
      );
    });
  });

  group('ReplyReference.extractFloor', () {
    test('reads an explicit floor after an @mention', () {
      expect(ReplyReference.extractFloor('@alice #4 说得对', currentFloor: 8), 4);
    });

    test('reads a floor at the beginning of the body', () {
      expect(ReplyReference.extractFloor('#2 回复', currentFloor: 9), 2);
    });

    test('does not infer a parent from a username mention alone', () {
      expect(
        ReplyReference.extractFloor('@alice 这个观点很好', currentFloor: 8),
        isNull,
      );
    });

    test('ignores self and future floor references', () {
      expect(ReplyReference.extractFloor('回复 #8', currentFloor: 8), isNull);
      expect(ReplyReference.extractFloor('回复 #10', currentFloor: 8), isNull);
    });

    test('keeps ambiguous multiple floor references at root', () {
      expect(
        ReplyReference.extractFloor('比较 #4 和 #6 的回复', currentFloor: 8),
        isNull,
      );
    });

    test('does not treat an inline C# number as a floor reference', () {
      expect(ReplyReference.extractFloor('我在用 C#11', currentFloor: 20), isNull);
    });
  });
}
