import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart' as pfx;

/// PDF interop: slides out as fixed 1600x900 pages, pages in as image
/// backgrounds plus an extracted text layer stored in slide notes.
///
/// Import is intentionally raster-first: every viewer renders the same
/// result without a font/shape interpreter. True vector segmentation would
/// need a content-stream parser and is future work.
class PdfService {
  PdfService._();

  /// Builds a PDF where each [pageImages] entry becomes one full-bleed page.
  static Future<Uint8List> exportPages(List<Uint8List> pagePngs) async {
    final doc = pw.Document();
    // Matches the 1600x900 design stage so exports keep exact proportions.
    const size = PdfPageFormat(1600, 900);
    for (final png in pagePngs) {
      final image = pw.MemoryImage(png);
      doc.addPage(
        pw.Page(
          pageFormat: size,
          margin: pw.EdgeInsets.zero,
          build: (context) => pw.Image(image, fit: pw.BoxFit.fill),
        ),
      );
    }
    return doc.save();
  }

  static Future<void> writePdf(String path, List<Uint8List> pagePngs) async {
    final bytes = await exportPages(pagePngs);
    final tmp = File('$path.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(path);
  }

  static const int renderWidth = 1600;

  /// Renders every page of [pdfPath] into PNG bytes sized to the stage
  /// width, returning (pngBytes, extractedText).
  static Future<List<(Uint8List, String)>> importPages(String pdfPath) async {
    final doc = await pfx.PdfDocument.openFile(pdfPath);
    try {
      final results = <(Uint8List, String)>[];
      for (final page in doc.pages) {
        // Stage aspect is 16:9; fit the page inside it on white so nothing
        // clips, then the editor places it full-bleed.
        final w = renderWidth;
        final h = (page.height * renderWidth / page.width).round();
        final image = await page.render(fullWidth: w.toDouble(),
            fullHeight: h.toDouble());
        if (image == null) continue;
        final png = await _bgraToPng(image);
        final text = await page.loadText();
        results.add((png, text?.fullText ?? ''));
      }
      return results;
    } finally {
      await doc.dispose();
    }
  }

  /// pdfrx hands back BGRA8888; Flutter wants RGBA before encoding to PNG.
  static Future<Uint8List> _bgraToPng(pfx.PdfImage image) async {
    final src = image.pixels;
    final rgba = Uint8List(src.length);
    for (var i = 0; i < src.length; i += 4) {
      rgba[i] = src[i + 2];
      rgba[i + 1] = src[i + 1];
      rgba[i + 2] = src[i];
      rgba[i + 3] = src[i + 3];
    }
    image.dispose();
    final buffer = await ui.ImmutableBuffer.fromUint8List(rgba);
    final descriptor = ui.ImageDescriptor.raw(
      buffer,
      width: image.width,
      height: image.height,
      pixelFormat: ui.PixelFormat.rgba8888,
    );
    final codec = await descriptor.instantiateCodec();
    final frame = await codec.getNextFrame();
    final data =
        await frame.image.toByteData(format: ui.ImageByteFormat.png);
    codec.dispose();
    descriptor.dispose();
    buffer.dispose();
    return data!.buffer.asUint8List();
  }
}
