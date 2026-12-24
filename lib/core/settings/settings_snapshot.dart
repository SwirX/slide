import 'package:slide/document/models/deck_manifest.dart';

/// Rendering quality preset, chosen by the user and read by the render and
/// thumbnail paths.
///
/// The tier is a single knob that moves several budgets together, because
/// exposing each budget separately produced combinations that made no sense
/// (high thumbnail resolution with effects disabled, for instance).
enum QualityTier {
  low,
  balanced,
  high;

  String get label => switch (this) {
        low => 'Low',
        balanced => 'Balanced',
        high => 'High',
      };

  String get description => switch (this) {
        low => 'Smallest memory footprint. Best for very large decks.',
        balanced => 'Default. Full-quality stage, reduced thumbnails.',
        high => 'Full-quality thumbnails and effects everywhere.',
      };

  /// Longest edge, in pixels, a slide thumbnail is rasterized at.
  ///
  /// A 100-slide strip at 480px costs roughly four times the memory of one at
  /// 240px, which is why the low tier drops it rather than dropping the cache.
  int get thumbnailMaxEdge => switch (this) {
        low => 160,
        balanced => 240,
        high => 480,
      };

  /// Decoded-image cache ceiling in megabytes.
  int get imageCacheMegabytes => switch (this) {
        low => 48,
        balanced => 128,
        high => 320,
      };

  /// Largest decoded pixel count for a single imported image.
  ///
  /// Images above this are downsampled at decode time rather than after, so the
  /// full-resolution bitmap never reaches the heap.
  int get maxDecodedPixels => switch (this) {
        low => 2000000,
        balanced => 8000000,
        high => 24000000,
      };

  /// Whether shadows and gradients are painted. Both force a `saveLayer`, which
  /// is the single largest cost on a slide with many elements.
  bool get effectsEnabled => this != low;

  /// Whether thumbnails re-render while an animation plays.
  bool get animateThumbnails => this == high;

  /// Elements above this count switch the canvas to a simplified paint path.
  int get simplifyThreshold => switch (this) {
        low => 150,
        balanced => 400,
        high => 1200,
      };

  static QualityTier fromName(String? name) {
    for (final tier in values) {
      if (tier.name == name) return tier;
    }
    return QualityTier.balanced;
  }
}

/// Which parts of the settings file a section owns, so a per-section reset can
/// restore exactly those keys.
enum SettingsSection {
  general,
  appearance,
  performance,
  editing,
  files,
  shortcuts,
  about;

  String get label => switch (this) {
        general => 'General',
        appearance => 'Appearance',
        performance => 'Performance',
        editing => 'Editing',
        files => 'Files',
        shortcuts => 'Shortcuts',
        about => 'About',
      };

  /// Sections with no stored state; the UI renders them read-only.
  bool get isReadOnly => this == shortcuts || this == about;
}

/// Persisted preferences, versioned so a schema change can migrate rather than
/// silently discard.
///
/// Immutable: mutations go through [copyWith] so the Riverpod controller can
/// diff old against new and only persist when something actually changed.
class SettingsSnapshot {
  static const int schemaVersion = 2;

  // General
  final bool autosaveEnabled;
  final int autosaveIntervalSeconds;
  final String defaultSaveMode;

  // Appearance
  final String accentColorHex;
  final double uiDensity;
  final bool showStageShadow;

  // Performance
  final QualityTier qualityTier;
  final bool showFpsHud;
  final bool showMemoryHud;
  final bool useIsolateForIo;

  /// Null means "follow the quality tier". A value overrides it, which is what
  /// the Performance section's advanced controls write.
  final int? imageCacheMegabytesOverride;
  final int? thumbnailMaxEdgeOverride;
  final bool? effectsEnabledOverride;

  // Editing
  final bool autoKeyDefault;
  final bool snapToGrid;
  final double gridSize;
  final bool marqueeSelectsPartial;
  final String defaultFontFamily;

  // Files
  final int recentDeckLimit;
  final String? defaultSaveDirectory;
  final bool confirmLegacyOverwrite;

  const SettingsSnapshot({
    this.autosaveEnabled = true,
    this.autosaveIntervalSeconds = 60,
    this.defaultSaveMode = 'full',
    this.accentColorHex = '#5B8DEF',
    this.uiDensity = 1.0,
    this.showStageShadow = true,
    this.qualityTier = QualityTier.balanced,
    this.showFpsHud = false,
    this.showMemoryHud = false,
    this.useIsolateForIo = true,
    this.imageCacheMegabytesOverride,
    this.thumbnailMaxEdgeOverride,
    this.effectsEnabledOverride,
    this.autoKeyDefault = true,
    this.snapToGrid = true,
    this.gridSize = 8,
    this.marqueeSelectsPartial = false,
    this.defaultFontFamily = 'Inter',
    this.recentDeckLimit = 10,
    this.defaultSaveDirectory,
    this.confirmLegacyOverwrite = true,
  });

  /// Effective budgets, resolving an override against the tier default.
  int get effectiveImageCacheMegabytes =>
      imageCacheMegabytesOverride ?? qualityTier.imageCacheMegabytes;

  int get effectiveThumbnailMaxEdge =>
      thumbnailMaxEdgeOverride ?? qualityTier.thumbnailMaxEdge;

  bool get effectsEnabled =>
      effectsEnabledOverride ?? qualityTier.effectsEnabled;

  int get effectiveImageCacheBytes => effectiveImageCacheMegabytes * 1024 * 1024;

  bool get hasPerformanceOverrides =>
      imageCacheMegabytesOverride != null ||
      thumbnailMaxEdgeOverride != null ||
      effectsEnabledOverride != null;

  Duration get autosaveInterval => Duration(seconds: autosaveIntervalSeconds);

  bool get savesLegacyFormat => defaultSaveMode == 'light';

  SettingsSnapshot copyWith({
    bool? autosaveEnabled,
    int? autosaveIntervalSeconds,
    String? defaultSaveMode,
    String? accentColorHex,
    double? uiDensity,
    bool? showStageShadow,
    QualityTier? qualityTier,
    bool? showFpsHud,
    bool? showMemoryHud,
    bool? useIsolateForIo,
    int? imageCacheMegabytesOverride,
    int? thumbnailMaxEdgeOverride,
    bool? effectsEnabledOverride,
    bool? autoKeyDefault,
    bool? snapToGrid,
    double? gridSize,
    bool? marqueeSelectsPartial,
    String? defaultFontFamily,
    int? recentDeckLimit,
    String? defaultSaveDirectory,
    bool? confirmLegacyOverwrite,
    bool clearImageCacheOverride = false,
    bool clearThumbnailOverride = false,
    bool clearEffectsOverride = false,
    bool clearDefaultSaveDirectory = false,
  }) =>
      SettingsSnapshot(
        autosaveEnabled: autosaveEnabled ?? this.autosaveEnabled,
        autosaveIntervalSeconds:
            autosaveIntervalSeconds ?? this.autosaveIntervalSeconds,
        defaultSaveMode: defaultSaveMode ?? this.defaultSaveMode,
        accentColorHex: accentColorHex ?? this.accentColorHex,
        uiDensity: uiDensity ?? this.uiDensity,
        showStageShadow: showStageShadow ?? this.showStageShadow,
        qualityTier: qualityTier ?? this.qualityTier,
        showFpsHud: showFpsHud ?? this.showFpsHud,
        showMemoryHud: showMemoryHud ?? this.showMemoryHud,
        useIsolateForIo: useIsolateForIo ?? this.useIsolateForIo,
        imageCacheMegabytesOverride: clearImageCacheOverride
            ? null
            : (imageCacheMegabytesOverride ?? this.imageCacheMegabytesOverride),
        thumbnailMaxEdgeOverride: clearThumbnailOverride
            ? null
            : (thumbnailMaxEdgeOverride ?? this.thumbnailMaxEdgeOverride),
        effectsEnabledOverride: clearEffectsOverride
            ? null
            : (effectsEnabledOverride ?? this.effectsEnabledOverride),
        autoKeyDefault: autoKeyDefault ?? this.autoKeyDefault,
        snapToGrid: snapToGrid ?? this.snapToGrid,
        gridSize: gridSize ?? this.gridSize,
        marqueeSelectsPartial:
            marqueeSelectsPartial ?? this.marqueeSelectsPartial,
        defaultFontFamily: defaultFontFamily ?? this.defaultFontFamily,
        recentDeckLimit: recentDeckLimit ?? this.recentDeckLimit,
        defaultSaveDirectory: clearDefaultSaveDirectory
            ? null
            : (defaultSaveDirectory ?? this.defaultSaveDirectory),
        confirmLegacyOverwrite:
            confirmLegacyOverwrite ?? this.confirmLegacyOverwrite,
      );

  /// Restores the defaults for one section, leaving every other value alone.
  SettingsSnapshot resetSection(SettingsSection section) {
    const defaults = SettingsSnapshot();
    return switch (section) {
      SettingsSection.general => copyWith(
          autosaveEnabled: defaults.autosaveEnabled,
          autosaveIntervalSeconds: defaults.autosaveIntervalSeconds,
          defaultSaveMode: defaults.defaultSaveMode,
        ),
      SettingsSection.appearance => copyWith(
          accentColorHex: defaults.accentColorHex,
          uiDensity: defaults.uiDensity,
          showStageShadow: defaults.showStageShadow,
        ),
      SettingsSection.performance => copyWith(
          qualityTier: defaults.qualityTier,
          showFpsHud: defaults.showFpsHud,
          showMemoryHud: defaults.showMemoryHud,
          useIsolateForIo: defaults.useIsolateForIo,
          clearImageCacheOverride: true,
          clearThumbnailOverride: true,
          clearEffectsOverride: true,
        ),
      SettingsSection.editing => copyWith(
          autoKeyDefault: defaults.autoKeyDefault,
          snapToGrid: defaults.snapToGrid,
          gridSize: defaults.gridSize,
          marqueeSelectsPartial: defaults.marqueeSelectsPartial,
          defaultFontFamily: defaults.defaultFontFamily,
        ),
      SettingsSection.files => copyWith(
          recentDeckLimit: defaults.recentDeckLimit,
          confirmLegacyOverwrite: defaults.confirmLegacyOverwrite,
          clearDefaultSaveDirectory: true,
        ),
      // Nothing stored, so a reset is a no-op rather than an error.
      SettingsSection.shortcuts || SettingsSection.about => this,
    };
  }

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'autosaveEnabled': autosaveEnabled,
        'autosaveIntervalSeconds': autosaveIntervalSeconds,
        'defaultSaveMode': defaultSaveMode,
        'accentColorHex': accentColorHex,
        'uiDensity': uiDensity,
        'showStageShadow': showStageShadow,
        'qualityTier': qualityTier.name,
        'showFpsHud': showFpsHud,
        'showMemoryHud': showMemoryHud,
        'useIsolateForIo': useIsolateForIo,
        if (imageCacheMegabytesOverride != null)
          'imageCacheMegabytesOverride': imageCacheMegabytesOverride,
        if (thumbnailMaxEdgeOverride != null)
          'thumbnailMaxEdgeOverride': thumbnailMaxEdgeOverride,
        if (effectsEnabledOverride != null)
          'effectsEnabledOverride': effectsEnabledOverride,
        'autoKeyDefault': autoKeyDefault,
        'snapToGrid': snapToGrid,
        'gridSize': gridSize,
        'marqueeSelectsPartial': marqueeSelectsPartial,
        'defaultFontFamily': defaultFontFamily,
        'recentDeckLimit': recentDeckLimit,
        if (defaultSaveDirectory != null)
          'defaultSaveDirectory': defaultSaveDirectory,
        'confirmLegacyOverwrite': confirmLegacyOverwrite,
      };

  /// Reads a snapshot, migrating a v1 file and clamping every numeric field.
  ///
  /// Clamping matters because these values feed cache budgets and grid maths; a
  /// hand-edited zero would divide by zero or allocate nothing.
  factory SettingsSnapshot.fromJson(Map<String, dynamic> json) {
    final version = (json['schemaVersion'] as num?)?.toInt() ?? 1;
    final source = version < schemaVersion ? _migrate(json, version) : json;

    return SettingsSnapshot(
      autosaveEnabled: source['autosaveEnabled'] as bool? ?? true,
      autosaveIntervalSeconds:
          ((source['autosaveIntervalSeconds'] as num?)?.toInt() ?? 60)
              .clamp(5, 3600),
      defaultSaveMode:
          source['defaultSaveMode'] == 'light' ? 'light' : 'full',
      accentColorHex: source['accentColorHex'] as String? ?? '#5B8DEF',
      uiDensity:
          ((source['uiDensity'] as num?)?.toDouble() ?? 1.0).clamp(0.8, 1.4),
      showStageShadow: source['showStageShadow'] as bool? ?? true,
      qualityTier: QualityTier.fromName(source['qualityTier'] as String?),
      showFpsHud: source['showFpsHud'] as bool? ?? false,
      showMemoryHud: source['showMemoryHud'] as bool? ?? false,
      useIsolateForIo: source['useIsolateForIo'] as bool? ?? true,
      imageCacheMegabytesOverride:
          (source['imageCacheMegabytesOverride'] as num?)
              ?.toInt()
              .clamp(16, 2048),
      thumbnailMaxEdgeOverride:
          (source['thumbnailMaxEdgeOverride'] as num?)?.toInt().clamp(64, 1024),
      effectsEnabledOverride: source['effectsEnabledOverride'] as bool?,
      autoKeyDefault: source['autoKeyDefault'] as bool? ?? true,
      snapToGrid: source['snapToGrid'] as bool? ?? true,
      gridSize:
          ((source['gridSize'] as num?)?.toDouble() ?? 8).clamp(1.0, 128.0),
      marqueeSelectsPartial:
          source['marqueeSelectsPartial'] as bool? ?? false,
      defaultFontFamily: source['defaultFontFamily'] as String? ?? 'Inter',
      recentDeckLimit:
          ((source['recentDeckLimit'] as num?)?.toInt() ?? 10).clamp(1, 100),
      defaultSaveDirectory: source['defaultSaveDirectory'] as String?,
      confirmLegacyOverwrite:
          source['confirmLegacyOverwrite'] as bool? ?? true,
    );
  }

  /// v1 carried four keys and no version marker. Every other field takes its
  /// default, and the four are copied across by name.
  static Map<String, dynamic> _migrate(Map<String, dynamic> json, int from) {
    if (from >= schemaVersion) return json;
    return {
      ...json,
      'schemaVersion': schemaVersion,
      'autosaveEnabled': json['autosaveEnabled'],
      'autosaveIntervalSeconds': json['autosaveIntervalSeconds'],
      'autoKeyDefault': json['autoKeyDefault'],
      'defaultSaveMode': json['defaultSaveMode'],
    };
  }

  /// True when persisting is worth the file write.
  bool differsFrom(SettingsSnapshot other) => this != other;

  @override
  bool operator ==(Object other) =>
      other is SettingsSnapshot &&
      other.autosaveEnabled == autosaveEnabled &&
      other.autosaveIntervalSeconds == autosaveIntervalSeconds &&
      other.defaultSaveMode == defaultSaveMode &&
      other.accentColorHex == accentColorHex &&
      other.uiDensity == uiDensity &&
      other.showStageShadow == showStageShadow &&
      other.qualityTier == qualityTier &&
      other.showFpsHud == showFpsHud &&
      other.showMemoryHud == showMemoryHud &&
      other.useIsolateForIo == useIsolateForIo &&
      other.imageCacheMegabytesOverride == imageCacheMegabytesOverride &&
      other.thumbnailMaxEdgeOverride == thumbnailMaxEdgeOverride &&
      other.effectsEnabledOverride == effectsEnabledOverride &&
      other.autoKeyDefault == autoKeyDefault &&
      other.snapToGrid == snapToGrid &&
      other.gridSize == gridSize &&
      other.marqueeSelectsPartial == marqueeSelectsPartial &&
      other.defaultFontFamily == defaultFontFamily &&
      other.recentDeckLimit == recentDeckLimit &&
      other.defaultSaveDirectory == defaultSaveDirectory &&
      other.confirmLegacyOverwrite == confirmLegacyOverwrite;

  @override
  int get hashCode => Object.hashAll([
        autosaveEnabled,
        autosaveIntervalSeconds,
        defaultSaveMode,
        accentColorHex,
        uiDensity,
        showStageShadow,
        qualityTier,
        showFpsHud,
        showMemoryHud,
        useIsolateForIo,
        imageCacheMegabytesOverride,
        thumbnailMaxEdgeOverride,
        effectsEnabledOverride,
        autoKeyDefault,
        snapToGrid,
        gridSize,
        marqueeSelectsPartial,
        defaultFontFamily,
        recentDeckLimit,
        defaultSaveDirectory,
        confirmLegacyOverwrite,
      ]);

  /// Save mode this snapshot implies, for the deck codec.
  DeckSaveMode get deckSaveMode =>
      savesLegacyFormat ? DeckSaveMode.light : DeckSaveMode.full;
}
