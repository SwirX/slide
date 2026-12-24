import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:archive/archive.dart';
import 'package:slide/core/services/deck_bundle_codec.dart';
import 'package:slide/document/models/image_element.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/document/models/text_element.dart';
import 'package:slide/document/models/deck_manifest.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory scratch;
  late String imagePath;

  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('sldeck_test');
    imagePath = '${scratch.path}${Platform.pathSeparator}photo.png';
    await File(imagePath).writeAsBytes(Uint8List.fromList([1, 2, 3, 4, 5]));
  });

  tearDown(() async {
    if (scratch.existsSync()) await scratch.delete(recursive: true);
  });

  Presentation buildPresentation() {
    final slide = Slide(
      id: 'slide_1',
      title: 'Slide 1',
      elements: [
        TextElement.plain(id: 'text_1', text: 'Hello'),
        ImageElement(id: 'img_1', imageUrl: imagePath, imageSource: ImageSource.file),
      ],
      thumbnailBytes: Uint8List.fromList([9, 8, 7]),
    );
    return Presentation(id: 'pres_1', title: 'Deck', slides: [slide]);
  }

  test('full save embeds media, thumbnails and fonts; loader restores them', () async {
    final codec = DeckBundleCodec();
    final deckPath = '${scratch.path}${Platform.pathSeparator}deck.sldeck';

    await codec.writeBundle(buildPresentation(), deckPath, mode: DeckSaveMode.full);
    expect(File(deckPath).existsSync(), isTrue);

    final archive = ZipDecoder().decodeBytes(File(deckPath).readAsBytesSync());
    expect(archive.findFile('sldeck.json'), isNotNull);
    expect(archive.findFile('media/img-1.png'), isNotNull);
    expect(archive.findFile('thumbs/slide-slide_1.png'), isNotNull);

    // Simulate another machine: original image no longer exists.
    File(imagePath).deleteSync();

    final result = await codec.readBundle(deckPath);
    expect(result.saveMode, DeckSaveMode.full);

    final loadedImage = result.presentation.slides.first.elements
        .whereType<ImageElement>()
        .single;
    expect(File(loadedImage.imageUrl).existsSync(), isTrue,
        reason: 'embedded image must be extracted and remapped');
    expect(File(loadedImage.imageUrl).readAsBytesSync(),
        Uint8List.fromList([1, 2, 3, 4, 5]));
    expect(loadedImage.imageSource, ImageSource.file);

    expect(result.presentation.slides.first.thumbnailBytes,
        Uint8List.fromList([9, 8, 7]));

    final extracted = File(loadedImage.imageUrl).parent;
    if (extracted.existsSync()) await extracted.delete(recursive: true);
  });

  test('light save stores elements only', () async {
    final codec = DeckBundleCodec();
    final deckPath = '${scratch.path}${Platform.pathSeparator}light.sldeck';

    await codec.writeBundle(buildPresentation(), deckPath, mode: DeckSaveMode.light);
    final archive = ZipDecoder().decodeBytes(File(deckPath).readAsBytesSync());
    expect(archive.findFile('sldeck.json'), isNotNull);
    expect(archive.findFile('media/img-1.png'), isNull);
    expect(archive.findFile('thumbs/slide-slide_1.png'), isNull);

    final result = await codec.readBundle(deckPath);
    expect(result.saveMode, DeckSaveMode.light);
    expect(result.presentation.slides.first.elements.length, 2);
  });
}
