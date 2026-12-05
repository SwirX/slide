import 'package:flutter_test/flutter_test.dart';
import 'package:slide/core/services/pdf_segmentation_service.dart';

void main() {
  group('parseTesseractTsv', () {
    const header =
        'level\tpage_num\tblock_num\tpar_num\tline_num\tword_num\t'
        'left\ttop\twidth\theight\tconf\ttext';

    test('extracts confident words with boxes', () {
      final tsv = [
        header,
        '5\t1\t1\t1\t1\t1\t100\t50\t80\t20\t96\tHello',
        '5\t1\t1\t1\t1\t2\t190\t50\t60\t20\t91\tworld',
      ].join('\n');
      final words = PdfSegmentationService.parseTesseractTsv(tsv);
      expect(words.length, 2);
      expect(words[0].$1, 'Hello');
      expect(words[0].$2, 100);
      expect(words[1].$3, 50);
    });

    test('drops low-confidence and empty rows', () {
      final tsv = [
        header,
        '5\t1\t1\t1\t1\t1\t10\t10\t40\t14\t42\tdoubt',
        '5\t1\t1\t1\t1\t2\t60\t10\t30\t14\t20\tnoise',
        '5\t1\t1\t1\t1\t3\t60\t10\t30\t14\t95\tkeep',
        '',
      ].join('\n');
      final words = PdfSegmentationService.parseTesseractTsv(tsv);
      expect(words.map((w) => w.$1), ['keep']);
    });

    test('tolerates malformed lines', () {
      expect(PdfSegmentationService.parseTesseractTsv('garbage\n\n'),
          isEmpty);
    });
  });

  group('groupFragmentsIntoLines', () {
    test('merges fragments sharing a baseline left-to-right', () {
      final lines = PdfSegmentationService.groupFragmentsIntoLines([
        SegFrag(200, 100, 90, 24, 'world'),
        SegFrag(100, 104, 80, 22, 'Hello'),
      ]);
      expect(lines.length, 1);
      expect(lines.single.text, 'Hello world');
      expect(lines.single.x, 100);
    });

    test('splits fragments on different baselines', () {
      final lines = PdfSegmentationService.groupFragmentsIntoLines([
        SegFrag(100, 100, 80, 20, 'one'),
        SegFrag(100, 200, 80, 20, 'two'),
      ]);
      expect(lines.length, 2);
      expect(lines[0].text, 'one');
      expect(lines[1].text, 'two');
    });
  });
}
