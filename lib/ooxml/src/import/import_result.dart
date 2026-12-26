import 'package:slide/document/models/deck/fallback_strategy.dart';
import 'package:slide/document/models/deck_asset.dart';
import 'package:slide/document/models/presentation.dart';

/// How serious a fidelity event is.
enum ImportSeverity {
  /// Represented losslessly, or a benign note.
  info,

  /// Approximated: the deck opens but the element differs from the source.
  degraded,

  /// Omitted entirely. Every drop must produce one of these, or the loss is
  /// silent and the fidelity report undercounts.
  dropped,
}

/// One recorded fidelity event during import or export.
class ImportWarning {
  const ImportWarning({
    required this.feature,
    required this.severity,
    required this.message,
    this.slideIndex,
    this.elementId,
    this.appliedFallback,
  });

  /// Dotted feature key, e.g. `text.bullet.autoNum` or `effect.glow`.
  final String feature;
  final ImportSeverity severity;
  final String message;
  final int? slideIndex;
  final String? elementId;
  final FallbackStrategy? appliedFallback;

  Map<String, dynamic> toJson() => {
        'feature': feature,
        'severity': severity.name,
        'message': message,
        if (slideIndex != null) 'slideIndex': slideIndex,
        if (elementId != null) 'elementId': elementId,
        if (appliedFallback != null) 'fallback': appliedFallback!.name,
      };
}

/// Collects warnings and slide context as the importer walks a deck.
///
/// Passed down through every reader so a deeply nested reader can record a loss
/// without threading a return channel back up. The current slide index is set
/// by the slide loop and read by whatever records a warning.
class ImportReport {
  final List<ImportWarning> warnings = [];
  int? currentSlideIndex;

  void info(String feature, String message, {String? elementId}) => _add(
        feature,
        ImportSeverity.info,
        message,
        elementId: elementId,
      );

  void degraded(
    String feature,
    String message, {
    String? elementId,
    FallbackStrategy? fallback,
  }) =>
      _add(
        feature,
        ImportSeverity.degraded,
        message,
        elementId: elementId,
        fallback: fallback,
      );

  void dropped(
    String feature,
    String message, {
    String? elementId,
    FallbackStrategy? fallback,
  }) =>
      _add(
        feature,
        ImportSeverity.dropped,
        message,
        elementId: elementId,
        fallback: fallback,
      );

  void _add(
    String feature,
    ImportSeverity severity,
    String message, {
    String? elementId,
    FallbackStrategy? fallback,
  }) {
    warnings.add(ImportWarning(
      feature: feature,
      severity: severity,
      message: message,
      slideIndex: currentSlideIndex,
      elementId: elementId,
      appliedFallback: fallback,
    ));
  }

  int get droppedCount =>
      warnings.where((w) => w.severity == ImportSeverity.dropped).length;

  int get degradedCount =>
      warnings.where((w) => w.severity == ImportSeverity.degraded).length;

  /// Distinct feature keys seen, for the fidelity report's coverage list.
  Set<String> get featuresSeen =>
      {for (final warning in warnings) warning.feature};
}

/// What the importer produced from a package.
class ImportResult {
  const ImportResult({
    required this.presentation,
    required this.assets,
    required this.warnings,
    required this.fidelityReport,
  });

  final Presentation presentation;
  final List<DeckAsset> assets;
  final List<ImportWarning> warnings;
  final Map<String, dynamic> fidelityReport;

  int get droppedCount =>
      warnings.where((w) => w.severity == ImportSeverity.dropped).length;

  int get degradedCount =>
      warnings.where((w) => w.severity == ImportSeverity.degraded).length;

  bool get isLossless => droppedCount == 0 && degradedCount == 0;
}

/// Tunable fallbacks and limits for a single import.
class ImportOptions {
  const ImportOptions({
    this.chartFallback = FallbackStrategy.renderAsImage,
    this.smartArtFallback = FallbackStrategy.groupShapes,
    this.oleFallback = FallbackStrategy.renderAsImage,
    this.importAnimations = true,
    this.importNotes = true,
    this.dedupeAssetsBySha1 = true,
    this.maxImagePixels = 16000000,
  });

  final FallbackStrategy chartFallback;
  final FallbackStrategy smartArtFallback;
  final FallbackStrategy oleFallback;
  final bool importAnimations;
  final bool importNotes;
  final bool dedupeAssetsBySha1;
  final int maxImagePixels;
}
