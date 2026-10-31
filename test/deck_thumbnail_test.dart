import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:slide/core/services/deck_bundle_codec.dart';
import 'package:slide/document/models/deck_manifest.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/slide.dart';

void main() {
  test('readFirstThumbnailSync extracts the first slide thumb from a bundle',
      () async {
    final codec = DeckBundleCodec();
    final path =
        '${Directory.systemTemp.path}/thumb_probe_${DateTime.now().microsecondsSinceEpoch}.sldeck';
    final thumbBytes = Uint8List.fromList([1, 2, 3, 4, 137, 80, 78, 71]);

    final presentation = Presentation(
      id: 'pres_1',
      title: 'Thumb probe',
      slides: [
        Slide(
          id: 'slide_1',
          title: 'One',
          elements: [ShapeElement(id: 's1', shapeType: 'rectangle')],
          thumbnailBytes: thumbBytes,
        ),
        Slide(id: 'slide_2', title: 'Two', elements: []),
      ],
    );

    await codec.writeBundle(presentation, path, mode: DeckSaveMode.full);
    addTearDown(() {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
      final bak = File('$path.bak');
      if (bak.existsSync()) bak.deleteSync();
    });

    expect(DeckBundleCodec.readFirstThumbnailSync(path), thumbBytes);

    // A deck without any saved thumbnails yields null instead of throwing.
    final barePath =
        '${Directory.systemTemp.path}/thumb_probe_bare_${DateTime.now().microsecondsSinceEpoch}.sldeck';
    await codec.writeBundle(
      Presentation(id: 'p', title: 'bare', slides: [
        Slide(id: 'slide_9', title: 'no thumb', elements: []),
      ]),
      barePath,
      mode: DeckSaveMode.light,
    );
    addTearDown(() => File(barePath).deleteSync());
    expect(DeckBundleCodec.readFirstThumbnailSync(barePath), isNull);

    // Missing files never throw.
    expect(
      DeckBundleCodec.readFirstThumbnailSync('$barePath.does-not-exist'),
      isNull,
    );
  });
}
