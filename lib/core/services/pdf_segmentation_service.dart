import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:collection/collection.dart';
import 'package:ffi/ffi.dart' as ffilib;
import 'package:pdfium_dart/pdfium_dart.dart' as pdf;
import 'package:pdfrx/pdfrx.dart' as pfx;
import 'package:slide/core/services/pdf_service.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/text_element.dart';

/// Everything extracted from one PDF page, in paint order (first = bottom).
class SegmentedPage {
  /// Line-grouped text runs with stage-space bounds.
  final List<SegText> texts;

  /// Vector shapes classified from path objects.
  final List<SegShape> shapes;

  /// Embedded raster images with bounds and encoded bytes (JPEG passthrough).
  final List<SegImage> images;

  /// True when [texts] came from OCR rather than the PDF's own text layer.
  final bool usedOcr;

  const SegmentedPage({
    required this.texts,
    required this.shapes,
    required this.images,
    this.usedOcr = false,
  });

  bool get isEmpty => texts.isEmpty && shapes.isEmpty && images.isEmpty;
}

class SegText {
  final String text;
  final double x, y, w, h;

  const SegText(this.text, this.x, this.y, this.w, this.h);
}

enum SegShapeKind { rectangle, line }

class SegShape {
  final SegShapeKind kind;
  final double x, y, w, h;

  /// 0xAARRGGBB; alpha 0 means "absent".
  final int fillArgb;
  final int strokeArgb;
  final bool filled;

  const SegShape({
    required this.kind,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    required this.fillArgb,
    required this.strokeArgb,
    required this.filled,
  });
}

class SegImage {
  final Uint8List bytes; // encoded JPEG
  final double x, y, w, h;

  const SegImage(this.bytes, this.x, this.y, this.w, this.h);
}

/// Structured PDF import: positioned text via pdfrx fragments, vector shapes
/// and embedded images via raw pdfium FFI, plus an optional tesseract
/// fallback for scanned pages that carry no text layer.
///
/// Object data comes from a dedicated FFI document handle (pdfrx does not
/// expose native page handles); the two libraries share one libpdfium.so.
class PdfSegmentationService {
  PdfSegmentationService._();

  static pdf.PDFium? _lib;
  static bool? _ocrAvailable;

  static const String ocrLanguage = 'eng';
  static const double stageW = 1600;
  static const double stageH = 900;

  /// Opens the bundled pdfium and initializes it once.
  static pdf.PDFium _pdfium() {
    final existing = _lib;
    if (existing != null) return existing;
    ffi.DynamicLibrary dl;
    try {
      dl = ffi.DynamicLibrary.open('libpdfium.so');
    } catch (_) {
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      dl = ffi.DynamicLibrary.open('$exeDir/lib/libpdfium.so');
    }
    final lib = pdf.PDFium(dl);
    // A null config means defaults; redundant init is tolerated by pdfium.
    lib.FPDF_InitLibraryWithConfig(
        ffi.Pointer<pdf.FPDF_LIBRARY_CONFIG>.fromAddress(0));
    _lib = lib;
    return lib;
  }

  /// Extracts structured segments for every page of [pdfPath].
  static Future<List<SegmentedPage>> analyze(String pdfPath) async {
    final lib = _pdfium();
    final pathPtr = _toUtf8(pdfPath);
    final doc = lib.FPDF_LoadDocument(
        pathPtr.cast<ffi.Char>(), ffi.Pointer<ffi.Char>.fromAddress(0));
    ffilib.calloc.free(pathPtr);
    if (doc == ffi.nullptr) {
      throw FileSystemException('pdfium could not open document', pdfPath);
    }
    try {
      final textDoc = await pfx.PdfDocument.openFile(pdfPath);
      try {
        final pages = <SegmentedPage>[];
        for (var i = 0; i < textDoc.pages.length; i++) {
          pages.add(await _analyzePage(lib, doc, textDoc, i));
        }
        return pages;
      } finally {
        await textDoc.dispose();
      }
    } finally {
      lib.FPDF_CloseDocument(doc);
    }
  }

  static Future<SegmentedPage> _analyzePage(
    pdf.PDFium lib,
    pdf.FPDF_DOCUMENT doc,
    pfx.PdfDocument textDoc,
    int index,
  ) async {
    final page = lib.FPDF_LoadPage(doc, index);
    if (page == ffi.nullptr) {
      return const SegmentedPage(texts: [], shapes: [], images: []);
    }
    final pw = lib.FPDF_GetPageWidthF(page);
    final ph = lib.FPDF_GetPageHeightF(page);
    final sx = stageW / pw;
    final sy = stageH / ph;

    final shapes = <SegShape>[];
    final images = <SegImage>[];
    final count = lib.FPDFPage_CountObjects(page);
    for (var i = 0; i < count; i++) {
      final obj = lib.FPDFPage_GetObject(page, i);
      if (obj == ffi.nullptr) continue;
      final left = ffilib.calloc<ffi.Float>();
      final bottom = ffilib.calloc<ffi.Float>();
      final right = ffilib.calloc<ffi.Float>();
      final top = ffilib.calloc<ffi.Float>();
      final ok = lib.FPDFPageObj_GetBounds(obj, left, bottom, right, top) != 0;
      final l = left.value, b = bottom.value, r = right.value, t = top.value;
      ffilib.calloc.free(left);
      ffilib.calloc.free(bottom);
      ffilib.calloc.free(right);
      ffilib.calloc.free(top);
      if (!ok) continue;

      // PDF origin is bottom-left; flip into stage coordinates.
      final x = l * sx;
      final y = (ph - t) * sy;
      final w = (r - l).abs() * sx;
      final h = (t - b).abs() * sy;
      if (w < 2 || h < 2) continue;

      switch (lib.FPDFPageObj_GetType(obj)) {
        case 2: // FPDF_PAGEOBJ_PATH
          final seg = _classifyPath(lib, obj, x, y, w, h);
          if (seg != null) shapes.add(seg);
        case 3: // FPDF_PAGEOBJ_IMAGE
          final img = _extractImage(lib, obj, x, y, w, h);
          if (img != null) images.add(img);
      }
    }

    var usedOcr = false;
    var texts = <SegText>[];
    final pageText = await textDoc.pages[index].loadStructuredText();
    if (pageText.fragments.isNotEmpty) {
      final frags = pageText.fragments.map((f) {
        final b = f.bounds;
        return SegFrag(b.left * sx, (ph - b.top) * sy,
            (b.right - b.left).abs() * sx, (b.top - b.bottom).abs() * sy,
            f.text);
      }).toList();
      texts = groupFragmentsIntoLines(frags);
    } else if (await ocrAvailable()) {
      // Scanned page: render once at stage width and read words via
      // tesseract; positions come from the TSV boxes.
      final rendered = await textDoc.pages[index]
          .render(fullWidth: stageW, fullHeight: stageW * ph / pw);
      if (rendered != null) {
        final png = await PdfService.bgraToPng(rendered);
        texts = await ocrWords(png);
        usedOcr = true;
      }
    }

    lib.FPDF_ClosePage(page);
    return SegmentedPage(
        texts: texts, shapes: shapes, images: images, usedOcr: usedOcr);
  }

  // ------------------------------------------------------------- objects

  static SegShape? _classifyPath(
      pdf.PDFium lib, pdf.FPDF_PAGEOBJECT obj, double x,
      double y, double w, double h) {
    final fill = _color((r, g, b, a) => lib.FPDFPageObj_GetFillColor(obj, r, g, b, a));
    final stroke =
        _color((r, g, b, a) => lib.FPDFPageObj_GetStrokeColor(obj, r, g, b, a));
    final filled = fill != 0;
    final stroked = stroke != 0;
    if (!filled && !stroked) return null; // invisible clip path

    // Hairline box on one axis with two segments reads as a line.
    final segCount = lib.FPDFPath_CountSegments(obj);
    if (segCount == 2 && (w <= 6 || h <= 6)) {
      return SegShape(
        kind: SegShapeKind.line,
        x: x,
        y: y + h / 2 - 1.5,
        w: w,
        h: math.max(h, 3),
        fillArgb: 0,
        strokeArgb: stroke,
        filled: false,
      );
    }

    return SegShape(
      kind: SegShapeKind.rectangle,
      x: x,
      y: y,
      w: w,
      h: h,
      fillArgb: filled ? fill : 0,
      strokeArgb: stroked ? stroke : 0,
      filled: filled,
    );
  }

  static SegImage? _extractImage(pdf.PDFium lib,
      pdf.FPDF_PAGEOBJECT obj, double x, double y, double w,
      double h) {
    final size = lib.FPDFImageObj_GetImageDataRaw(
        obj, ffi.Pointer<ffi.Void>.fromAddress(0), 0);
    if (size <= 0) return null;
    final buf = ffilib.calloc<ffi.Uint8>(size);
    final written =
        lib.FPDFImageObj_GetImageDataRaw(obj, buf.cast<ffi.Void>(), size);
    if (written <= 0) {
      ffilib.calloc.free(buf);
      return null;
    }
    final bytes = Uint8List.fromList(buf.asTypedList(written));
    ffilib.calloc.free(buf);
    // SOI marker → JPEG passthrough (covers photos and most scans). Other
    // encodings (Flate bitmaps) are skipped here; such pages fall back to
    // the raster importer when segmentation yields nothing usable.
    if (bytes.length > 3 && bytes[0] == 0xFF && bytes[1] == 0xD8) {
      return SegImage(bytes, x, y, w, h);
    }
    return null;
  }

  /// Reads an ARGB color through one of pdfium's four-out-param getters.
  static int _color(
      int Function(ffi.Pointer<ffi.UnsignedInt>, ffi.Pointer<ffi.UnsignedInt>,
              ffi.Pointer<ffi.UnsignedInt>, ffi.Pointer<ffi.UnsignedInt>)
          fn) {
    final r = ffilib.calloc<ffi.UnsignedInt>();
    final g = ffilib.calloc<ffi.UnsignedInt>();
    final b = ffilib.calloc<ffi.UnsignedInt>();
    final a = ffilib.calloc<ffi.UnsignedInt>();
    final ok = fn(r, g, b, a) != 0;
    final value = ok
        ? ((a.value & 0xFF) << 24) |
            ((r.value & 0xFF) << 16) |
            ((g.value & 0xFF) << 8) |
            (b.value & 0xFF)
        : 0;
    ffilib.calloc.free(r);
    ffilib.calloc.free(g);
    ffilib.calloc.free(b);
    ffilib.calloc.free(a);
    return value;
  }

  // ----------------------------------------------------------------- OCR

  static Future<bool> ocrAvailable() async {
    final cached = _ocrAvailable;
    if (cached != null) return cached;
    try {
      final r = await Process.run('which', ['tesseract']);
      _ocrAvailable = r.exitCode == 0;
    } catch (_) {
      _ocrAvailable = false;
    }
    return _ocrAvailable!;
  }

  /// Renders-free OCR entry point: runs tesseract over a page PNG and
  /// returns line-grouped positioned text in stage pixels.
  static Future<List<SegText>> ocrWords(Uint8List png) async {
    final tmp = File(
        '${Directory.systemTemp.path}/slide_ocr_${DateTime.now().microsecondsSinceEpoch}.png');
    await tmp.writeAsBytes(png, flush: true);
    try {
      final result = await Process.run('tesseract', [
        tmp.path,
        'stdout',
        '-l',
        ocrLanguage,
        'tsv',
      ]);
      if (result.exitCode != 0) return const [];
      final words = parseTesseractTsv(result.stdout.toString());
      return groupFragmentsIntoLines(words
          .map((w) => SegFrag(w.$2.toDouble(), w.$3.toDouble(),
              w.$4.toDouble(), w.$5.toDouble(), w.$1))
          .toList());
    } catch (_) {
      return const [];
    } finally {
      if (await tmp.exists()) await tmp.delete();
    }
  }

  /// Parses tesseract TSV output into word tuples
  /// (text, x, y, width, height); low-confidence rows are dropped.
  static List<(String, num, num, num, num)> parseTesseractTsv(String tsv) {
    final out = <(String, num, num, num, num)>[];
    for (final line in tsv.split('\n').skip(1)) {
      final cols = line.split('\t');
      if (cols.length < 12) continue;
      final conf = double.tryParse(cols[10]) ?? -1;
      final text = cols[11].trim();
      if (conf < 60 || text.isEmpty) continue;
      final x = num.tryParse(cols[6]);
      final y = num.tryParse(cols[7]);
      final wd = num.tryParse(cols[8]) ?? 0;
      final ht = num.tryParse(cols[9]) ?? 0;
      if (x == null || y == null || wd <= 0 || ht <= 0) continue;
      out.add((text, x, y, wd, ht));
    }
    return out;
  }

  // ----------------------------------------------------- slide assembly

  /// Builds an editable slide from segmented content. Images covering most
  /// of the stage become full-bleed backgrounds; other elements keep their
  /// extracted geometry. [imageWriter] persists image bytes and returns the
  /// path each element should reference.
  static Slide buildSlide(
    SegmentedPage seg, {
    required int pageIndex,
    required String Function(int order, Uint8List bytes) imageWriter,
  }) {
    final elements = <Element>[];
    var imageOrder = 0;

    for (final img in seg.images) {
      final path = imageWriter(imageOrder++, img.bytes);
      final coversStage = img.w >= stageW * 0.92 && img.h >= stageH * 0.9;
      elements.add(ImageElement(
        id: 'pdfimg_${pageIndex}_$imageOrder',
        imageUrl: path,
        imageSource: ImageSource.file,
        boundingBox: [
          coversStage ? 0 : img.x,
          coversStage ? 0 : img.y,
          coversStage ? stageW : img.w,
          coversStage ? stageH : img.h,
        ],
        name: 'Image $imageOrder',
      ));
    }

    for (final shape in seg.shapes) {
      final isLine = shape.kind == SegShapeKind.line;
      elements.add(ShapeElement(
        id: 'pdfshp_${pageIndex}_${elements.length}',
        shapeType: isLine ? 'line' : 'rectangle',
        fillColorHex:
            shape.filled && !isLine ? _hex(shape.fillArgb) : '#FFFFFF',
        strokeColorHex: _hex(shape.strokeArgb),
        strokeWidth: isLine ? 2.5 : 1.5,
        boundingBox: [
          shape.x,
          shape.y,
          math.max(shape.w, 4),
          math.max(shape.h, 4)
        ],
      ));
    }

    for (final t in seg.texts) {
      final fontSize = (t.h * 1.15).clamp(9.0, 200.0);
      elements.add(TextElement.plain(
        id: 'pdftxt_${pageIndex}_${elements.length}',
        text: t.text,
        fontSize: fontSize.round(),
        fillColorHex: '#111111',
        boundingBox: [t.x, t.y, math.max(t.w, 12), math.max(t.h, 14)],
      ));
    }

    return Slide(
      id: 'pdfpage_${pageIndex}_${DateTime.now().millisecondsSinceEpoch}',
      title: 'Page ${pageIndex + 1}',
      backgroundColorHex: '#FFFFFF',
      elements: elements,
    );
  }

  // ------------------------------------------------- fragment grouping

  /// Groups per-fragment boxes into visual lines: fragments whose vertical
  /// centers sit within ~half a line-height merge, ordered left-to-right.
  static List<SegText> groupFragmentsIntoLines(List<SegFrag> frags) {
    final sorted = [...frags]..sort((a, b) => a.cy.compareTo(b.cy));
    final lines = <List<SegFrag>>[];
    for (final f in sorted) {
      final line = lines.lastWhereOrNull((l) =>
          (l.first.cy - f.cy).abs() < math.max(l.first.h, f.h) * 0.55);
      if (line == null) {
        lines.add([f]);
      } else {
        line.add(f);
      }
    }
    final out = <SegText>[];
    for (final line in lines) {
      line.sortBy((f) => f.x);
      final x0 = line.map((f) => f.x).reduce(math.min);
      final y0 = line.map((f) => f.y).reduce(math.min);
      final x1 = line.map((f) => f.x + f.w).reduce(math.max);
      final y1 = line.map((f) => f.y + f.h).reduce(math.max);
      out.add(SegText(line.map((f) => f.text).join(' '), x0, y0, x1 - x0,
          y1 - y0));
    }
    return out;
  }

  // ------------------------------------------------------------ helpers

  static String _hex(int argb) {
    final rgb = argb & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  static ffi.Pointer<ffi.Uint8> _toUtf8(String s) {
    final units = utf8.encode(s);
    final ptr = ffilib.calloc<ffi.Uint8>(units.length + 1);
    for (var i = 0; i < units.length; i++) {
      ptr[i] = units[i];
    }
    ptr[units.length] = 0;
    return ptr;
  }
}

/// A raw positioned fragment used by line grouping.
class SegFrag {
  final double x, y, w, h;
  final String text;

  double get cy => y + h / 2;

  const SegFrag(this.x, this.y, this.w, this.h, this.text);
}
