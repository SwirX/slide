import 'dart:io';
import 'dart:typed_data';

import 'package:slide/document/models/deck/slide_size.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/ooxml/src/import/import_result.dart';
import 'package:slide/ooxml/src/import/media_extractor.dart';
import 'package:slide/ooxml/src/import/shape_tree_reader.dart';
import 'package:slide/ooxml/src/import/transition_reader.dart';
import 'package:slide/ooxml/src/package/pptx_package.dart';
import 'package:slide/ooxml/src/package/xml_lookup.dart';
import 'package:slide/ooxml/src/theme/theme_resolver.dart';
import 'package:slide/ooxml/src/units/unit_converter.dart';
import 'package:xml/xml.dart';

/// Reads a .pptx package into a [Presentation].
///
/// Composes the per-feature readers over the package layer: theme, then each
/// slide's shape tree, transition and notes. Every fidelity shortfall is
/// recorded in the returned [ImportResult] rather than thrown, so a deck with
/// unsupported content still opens and the losses are auditable.
class PptxImporter {
  PptxImporter({ImportOptions? options, Directory? mediaDirectory})
      : options = options ?? const ImportOptions(),
        _mediaDirectory = mediaDirectory;

  final ImportOptions options;
  final Directory? _mediaDirectory;

  Future<ImportResult> importBytes(Uint8List bytes) async {
    final package = PptxPackage.open(bytes);
    return _import(package);
  }

  Future<ImportResult> importFile(String path) async {
    final bytes = await File(path).readAsBytes();
    return importBytes(bytes);
  }

  ImportResult _import(PptxPackage package) {
    final report = ImportReport();

    final theme = _resolveTheme(package);
    final mediaDir = _mediaDirectory ??
        Directory.systemTemp.createTempSync('slide_pptx_import_');
    final media = MediaExtractor(package: package, workingDirectory: mediaDir);
    const transitionReader = TransitionReader();

    final slideSize = _readSlideSize(package);
    final slides = <Slide>[];
    final slideParts = package.slidePartNames();

    for (var index = 0; index < slideParts.length; index++) {
      report.currentSlideIndex = index;
      final slidePart = slideParts[index];
      slides.add(_readSlide(
        package,
        slidePart,
        index: index,
        theme: theme,
        media: media,
        transitionReader: transitionReader,
        report: report,
      ));
    }

    if (slides.isEmpty) {
      report.dropped('deck.noSlides', 'the package declared no slides');
    }

    final presentation = Presentation(
      id: 'pptx-${DateTime.now().microsecondsSinceEpoch}',
      title: _deckTitle(package),
      author: _deckAuthor(package),
      slides: slides,
      slideSize: slideSize,
      theme: theme.toThemeSlots(),
    );

    return ImportResult(
      presentation: presentation,
      assets: media.assets,
      warnings: report.warnings,
      fidelityReport: _fidelityReport(package, presentation, report),
    );
  }

  ThemeResolver _resolveTheme(PptxPackage package) {
    final themePart = package.primaryThemePartName();
    if (themePart == null || !package.hasPart(themePart)) {
      return ThemeResolver.empty();
    }
    return ThemeResolver.fromPart(package, themePart);
  }

  SlideSize _readSlideSize(PptxPackage package) {
    final document = package.readPartAsXml(package.presentationPartName);
    final sldSz = document.rootElement.childNamed('sldSz');
    if (sldSz == null) return const SlideSize();
    return SlideSize(
      width: UnitConverter.emuToPx(sldSz.intAttr('cx', fallback: 12192000)),
      height: UnitConverter.emuToPx(sldSz.intAttr('cy', fallback: 6858000)),
    );
  }

  Slide _readSlide(
    PptxPackage package,
    String slidePart, {
    required int index,
    required ThemeResolver theme,
    required MediaExtractor media,
    required TransitionReader transitionReader,
    required ImportReport report,
  }) {
    final document = package.readPartAsXml(slidePart);
    final root = document.rootElement;
    final spTree = root.childNamed('cSld')?.childNamed('spTree');

    final shapeReader = ShapeTreeReader(
      package: package,
      theme: theme,
      media: media,
      slidePartName: slidePart,
    );

    final elements = <Element>[];
    if (spTree != null) {
      elements.addAll(shapeReader.readShapes(spTree, report: report));
    }

    final transition = transitionReader.read(
      root.childNamed('transition'),
      report: report,
    );

    final notes = options.importNotes
        ? _readNotes(package, slidePart, report: report)
        : '';

    return Slide(
      id: 'slide-$index-${slidePart.hashCode.toRadixString(36)}',
      title: 'Slide ${index + 1}',
      elements: elements,
      backgroundColorHex: _readBackground(root, theme),
      notes: notes,
      transition: transition,
    );
  }

  String _readBackground(XmlElement slideRoot, ThemeResolver theme) {
    final bg = slideRoot.childNamed('cSld')?.childNamed('bg');
    final bgPr = bg?.childNamed('bgPr');
    if (bgPr != null) {
      final solid = bgPr.childNamed('solidFill');
      if (solid != null) {
        final hex = theme.resolveColorContainer(solid);
        if (hex != null) return hex;
      }
    }
    // A deck usually leaves the background to the master; white is the safe
    // default the model already assumes.
    return '#FFFFFF';
  }

  String _readNotes(
    PptxPackage package,
    String slidePart, {
    required ImportReport report,
  }) {
    final notesPart = package.notesSlideFor(slidePart);
    if (notesPart == null || !package.hasPart(notesPart)) return '';

    final document = package.readPartAsXml(notesPart);
    final spTree =
        document.rootElement.childNamed('cSld')?.childNamed('spTree');
    if (spTree == null) return '';

    // The notes text is the body placeholder; other placeholders (slide
    // number, date) are furniture. Take the shape whose ph type is 'body'.
    for (final sp in spTree.childrenNamed('sp')) {
      final ph = sp
          .childNamed('nvSpPr')
          ?.childNamed('nvPr')
          ?.childNamed('ph');
      final type = ph?.attr('type');
      if (type == 'body') {
        final text = _collectText(sp.childNamed('txBody'));
        if (text.trim().isNotEmpty) return text;
      }
    }
    // Fall back to any text in the notes if no body placeholder was tagged.
    final anyText = _collectText(spTree);
    return anyText.trim();
  }

  String _collectText(XmlElement? root) {
    if (root == null) return '';
    final buffer = StringBuffer();
    for (final paragraph in root.descendAll('p')) {
      for (final t in paragraph.descendAll('t')) {
        buffer.write(t.innerText);
      }
      buffer.write('\n');
    }
    return buffer.toString().trimRight();
  }

  String _deckTitle(PptxPackage package) {
    // Core properties carry a title; fall back to a generic name.
    if (package.hasPart('/docProps/core.xml')) {
      try {
        final core = package.readPartAsXml('/docProps/core.xml');
        final title = core.rootElement.descend('title')?.innerText;
        if (title != null && title.trim().isNotEmpty) return title.trim();
      } on Object {
        // A malformed core.xml is not worth failing the import over.
      }
    }
    return 'Imported presentation';
  }

  String? _deckAuthor(PptxPackage package) {
    // dc:creator is the author; null when missing so rounds stay lossless.
    if (!package.hasPart('/docProps/core.xml')) return null;
    try {
      final core = package.readPartAsXml('/docProps/core.xml');
      final creator = core.rootElement.descend('creator')?.innerText;
      if (creator != null && creator.trim().isNotEmpty) return creator.trim();
    } on Object {
      // Same tolerance as the title: a broken core part must not fail import.
    }
    return null;
  }

  Map<String, dynamic> _fidelityReport(
    PptxPackage package,
    Presentation presentation,
    ImportReport report,
  ) {
    final lost = <String, Map<String, dynamic>>{};
    for (final warning in report.warnings) {
      if (warning.severity == ImportSeverity.info) continue;
      final entry = lost.putIfAbsent(
        warning.feature,
        () => {'feature': warning.feature, 'count': 0},
      );
      entry['count'] = (entry['count'] as int) + 1;
      if (warning.appliedFallback != null) {
        entry['fallback'] = warning.appliedFallback!.name;
      }
    }

    return {
      'slideCount': presentation.slides.length,
      'elementCount': presentation.slides
          .fold<int>(0, (sum, slide) => sum + slide.elements.length),
      'featuresSeen': report.featuresSeen.toList()..sort(),
      'featuresLost': lost.values.toList(),
      'warningsBySeverity': {
        'info': report.warnings
            .where((w) => w.severity == ImportSeverity.info)
            .length,
        'degraded': report.degradedCount,
        'dropped': report.droppedCount,
      },
    };
  }
}
