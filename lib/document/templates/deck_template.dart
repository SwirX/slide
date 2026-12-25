import 'package:slide/document/models/deck/slide_size.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/text/paragraph_style.dart';
import 'package:slide/document/models/text/run_style.dart';
import 'package:slide/document/models/text/text_run.dart';
import 'package:slide/document/models/text_element.dart';

/// A starter deck the home screen can create in one click.
///
/// Templates are built in code rather than shipped as `.sldeck` files so they
/// track the model without a migration step, and so a new install has them
/// without unpacking assets. Each builder produces a fresh [Presentation] with
/// unique ids, so two decks from the same template never share element ids.
class DeckTemplate {
  const DeckTemplate({
    required this.id,
    required this.name,
    required this.description,
    required this.accentHex,
    required this.build,
  });

  final String id;
  final String name;
  final String description;

  /// Swatch shown on the template card.
  final String accentHex;

  final Presentation Function() build;

  static final List<DeckTemplate> all = [
    DeckTemplate(
      id: 'blank',
      name: 'Blank',
      description: 'One empty slide.',
      accentHex: '#5B8DEF',
      build: () => _deck('Untitled presentation', [
        _slide('Slide 1', const []),
      ]),
    ),
    DeckTemplate(
      id: 'title',
      name: 'Title',
      description: 'A centred title and subtitle.',
      accentHex: '#00BCD4',
      build: () => _deck('Untitled presentation', [
        _slide('Title', [
          _heading('Presentation title', y: 360, size: 72),
          _subheading('Subtitle or author', y: 470),
        ]),
      ]),
    ),
    DeckTemplate(
      id: 'title-content',
      name: 'Title and content',
      description: 'A title slide followed by a content slide.',
      accentHex: '#7C4DFF',
      build: () => _deck('Untitled presentation', [
        _slide('Title', [
          _heading('Presentation title', y: 360, size: 72),
          _subheading('Subtitle or author', y: 470),
        ]),
        _slide('Content', [
          _heading('Section heading', y: 110, size: 44, x: 120, width: 1360,
              align: ParagraphStyle.alignLeft),
          _body('Add your points here.', y: 240),
        ]),
      ]),
    ),
    DeckTemplate(
      id: 'section',
      name: 'Section divider',
      description: 'A bold divider slide with an accent bar.',
      accentHex: '#FF7043',
      build: () => _deck('Untitled presentation', [
        _slide('Section', [
          ShapeElement(
            id: _id('bar'),
            shapeType: 'rect',
            fillColorHex: '#FF7043',
            boundingBox: const [120, 430, 220, 12],
          ),
          _heading('Section title', y: 470, x: 120, width: 1360, size: 60,
              align: ParagraphStyle.alignLeft),
        ]),
      ]),
    ),
  ];

  static DeckTemplate? byId(String id) {
    for (final template in all) {
      if (template.id == id) return template;
    }
    return null;
  }

  static int _counter = 0;

  static String _id(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
      '-${(_counter++).toRadixString(36)}';

  static Presentation _deck(String title, List<Slide> slides) => Presentation(
        id: _id('deck'),
        title: title,
        slides: slides,
        slideSize: const SlideSize(),
      );

  static Slide _slide(String title, List<dynamic> elements) => Slide(
        id: _id('slide'),
        title: title,
        elements: List.from(elements),
      );

  static TextElement _heading(
    String text, {
    required double y,
    double x = 160,
    double width = 1280,
    double size = 56,
    String align = ParagraphStyle.alignCenter,
  }) =>
      TextElement(
        id: _id('title'),
        runs: [
          TextRun(
            text: text,
            style: RunStyle(fontSize: size.round(), fontWeight: 700),
          ),
        ],
        paragraphStyle: ParagraphStyle(align: align),
        fillColorHex: '#111318',
        boundingBox: [x, y, width, size * 1.6],
      );

  static TextElement _subheading(String text, {required double y}) =>
      TextElement(
        id: _id('subtitle'),
        runs: [
          TextRun(
            text: text,
            style: const RunStyle(fontSize: 28, fontWeight: 400),
          ),
        ],
        paragraphStyle:
            const ParagraphStyle(align: ParagraphStyle.alignCenter),
        fillColorHex: '#5B6472',
        boundingBox: [160, y, 1280, 60],
      );

  static TextElement _body(String text, {required double y}) => TextElement(
        id: _id('body'),
        runs: [
          TextRun(text: text, style: const RunStyle(fontSize: 24)),
        ],
        paragraphStyle: const ParagraphStyle(align: ParagraphStyle.alignLeft),
        fillColorHex: '#111318',
        boundingBox: [120, y, 1360, 400],
      );
}
