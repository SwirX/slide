import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:slide/core/services/settings_service.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/slide.dart';

/// Owns the loaded deck and every mutation that changes persisted content.
///
/// Implementations must treat [presentation] as immutable from the caller's
/// perspective: mutations go through the methods so history and autosave can
/// observe them.
abstract class DeckController {
  Presentation? get presentation;

  Slide? get currentSlide;

  int get currentSlideIndex;

  bool get hasUnsavedChanges;

  void loadPresentation(Presentation deck, {String? sourcePath});

  void selectSlide(int index);

  void replaceSlide(int index, Slide slide);

  void insertSlide(int index, Slide slide);

  void removeSlide(String slideId);

  void reorderSlides(int oldIndex, int newIndex);

  void upsertElement(Element element);

  void removeElements(Iterable<String> elementIds);

  void markSaved();
}

/// Tracks which elements the canvas and inspector are acting on.
///
/// Selection is deliberately separate from [DeckController] because selection
/// changes must not enter the undo stack.
abstract class SelectionController {
  String? get primaryElementId;

  Set<String> get selectedElementIds;

  bool get hasSelection;

  void selectSingle(String? elementId);

  void selectMany(Iterable<String> elementIds);

  void toggle(String elementId);

  void clear();
}

/// Undo and redo over deck snapshots.
///
/// [beginTransaction] and [commitTransaction] exist so a drag gesture that
/// emits hundreds of frames produces exactly one undo entry.
abstract class HistoryController {
  bool get canUndo;

  bool get canRedo;

  int get depth;

  void beginTransaction(String label);

  void commitTransaction();

  void abortTransaction();

  void undo();

  void redo();

  void clear();
}

/// Reads and writes persisted preferences.
///
/// Exposes the concrete [SettingsService] during migration so existing call
/// sites can move to the provider without changing their field access.
abstract class SettingsController {
  SettingsService get service;

  void setAutosave({bool? enabled, int? intervalSeconds});

  void setAutoKeyDefault(bool value);

  void setDefaultSaveMode(String mode);
}

/// Drives presentation mode and the timeline transport shared with the editor.
abstract class PlaybackController {
  bool get isPlaying;

  bool get isScrubbing;

  double get positionMs;

  int get slideIndex;

  void play();

  void pause();

  void seek(double positionMs);

  void nextSlide();

  void previousSlide();

  void jumpToSlide(int index);
}

/// Every provider in the app, declared in one place so the migration can be
/// audited file by file. Concrete notifiers are attached in later waves; the
/// provider identities are frozen here (see `.omo/contracts/providers.md`).
class AppProviders {
  const AppProviders._();

  static final settingsController = Provider<SettingsController>((ref) {
    throw UnimplementedError(
      'settingsController has no implementation until T16',
    );
  });

  static final deckController = Provider<DeckController>((ref) {
    throw UnimplementedError('deckController has no implementation until T41');
  });

  static final selectionController = Provider<SelectionController>((ref) {
    throw UnimplementedError(
      'selectionController has no implementation until T41',
    );
  });

  static final historyController = Provider<HistoryController>((ref) {
    throw UnimplementedError(
      'historyController has no implementation until T42',
    );
  });

  static final playbackController = Provider<PlaybackController>((ref) {
    throw UnimplementedError(
      'playbackController has no implementation until T43',
    );
  });
}
