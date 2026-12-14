import 'package:flutter_test/flutter_test.dart';
import 'package:sargam_star/services/lrc_parser.dart';

void main() {
  group('LrcParser', () {
    test('parses centiseconds, metadata and sorted timestamps', () {
      final lines = LrcParser.parse('''
[ar:Artist]
[ti:Song]
[00:12.50]second line
[00:02.5]first line
''');
      expect(lines, hasLength(2));
      expect(lines[0].timestamp, const Duration(milliseconds: 2500));
      expect(lines[0].text, 'first line');
      expect(lines[1].timestamp, const Duration(milliseconds: 12500));
    });

    test('expands multiple timestamps and applies offset', () {
      final lines = LrcParser.parse('''
[offset:+500]
[00:01.00][00:03.00]same words
''');
      expect(lines.map((line) => line.timestamp.inMilliseconds), [1500, 3500]);
      expect(lines.map((line) => line.text), ['same words', 'same words']);
    });

    test('clamps negative offset timestamps and finds active line', () {
      final lines = LrcParser.parse('''
[offset:-3000]
[00:01.00]first
[00:04.00]second
''');
      expect(lines.first.timestamp, Duration.zero);
      expect(LrcParser.activeIndexAt(lines, const Duration(milliseconds: 500)), 0);
      expect(LrcParser.activeIndexAt(lines, const Duration(seconds: 3)), 1);
      expect(LrcParser.activeIndexAt(lines, const Duration(milliseconds: -1)), -1);
    });

    test('ignores blank and metadata-only lines', () {
      expect(LrcParser.parse('[ar:Artist]\n\nnot a lyric'), isEmpty);
    });
  });
}
