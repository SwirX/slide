import 'package:slide/document/models/deck/slide_size.dart';
import 'package:slide/document/models/deck/theme_slots.dart';
import 'package:slide/document/models/deck/transition_field.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/element_copy.dart';
import 'package:slide/document/models/geometry/geometry_presets.dart';
import 'package:slide/document/models/presentation.dart';
import 'package:slide/document/models/slide.dart';
import 'package:slide/mcp/element_factory.dart';
import 'package:slide/mcp/mcp_catalog.dart';
import 'package:slide/mcp/mcp_state.dart';

/// Tool dispatch. Every tool that only touches deck data runs synchronously
/// here; the file-touching tools (`load_presentation`, `save_presentation`,
/// `export_pptx`, `import_pptx`) are intercepted by the server before this
/// point because they need the event loop.
///
/// Mutators follow one shape: resolve the target slide, rebuild the element or
/// slide list, and store a new [Presentation]. Never mutating in place keeps a
/// failed tool call from leaving a half-applied deck behind.
Object? dispatchTool(
  McpState state,
  String tool,
  Map<String, dynamic> args,
) {
  // `create_presentation` is the one tool that runs before a deck exists, so
  // the deck is resolved inside each branch rather than up front.
  if (tool == 'create_presentation') return createPresentation(state, args);

  // Validated before the deck is resolved so an unknown tool is named even
  // when the session has no deck loaded.
  if (!McpToolCatalog.names().contains(tool)) {
    throw ArgumentError('Unknown tool "$tool"');
  }

  final deck = state.requireDeck();
  return switch (tool) {
    'get_deck' => describeDeck(deck),
    'get_slide' => describeSlide(deck, args),
    'add_slide' => addSlide(deck, state, args),
    'build_slide' => buildSlide(deck, state, args),
    'remove_slide' => removeSlide(deck, state, args),
    'move_slide' => moveSlide(deck, state, args),
    'duplicate_slide' => duplicateSlide(deck, state, args),
    'add_text' =>
      addElement(deck, state, {...args, 'type': 'text', 'text': args['text']}),
    'add_shape' => addElement(deck, state, {...args, 'type': 'shape'}),
    'add_image' => addElement(deck, state, {...args, 'type': 'image'}),
    'add_chart' => addElement(deck, state, {...args, 'type': 'chart'}),
    'add_table' => addElement(deck, state, {...args, 'type': 'table'}),
    'update_element' => updateElement(deck, state, args),
    'remove_element' => removeElement(deck, state, args),
    'set_slide_background' => setBackground(deck, state, args),
    'set_slide_notes' => setNotes(deck, state, args),
    'set_slide_transition' => setTransition(deck, state, args),
    'set_theme' => setTheme(deck, state, args),
    'set_slide_size' => setSlideSize(deck, state, args),
    'list_geometry_presets' => listPresets(args),
    _ => throw ArgumentError('Unknown tool "$tool"'),
  };
}

// ------------------------------------------------------------------- reading

Map<String, Object?> describeDeck(Presentation deck) => {
      'id': deck.id,
      'title': deck.title,
      'slideSize': {'width': deck.slideSize.width, 'height': deck.slideSize.height},
      'theme': deck.theme == null ? null : _theme(deck.theme!),
      'slideCount': deck.slides.length,
      'slides': [for (var i = 0; i < deck.slides.length; i++) _slide(deck.slides[i], i)],
    };

Map<String, Object?> describeSlide(Presentation deck, Map<String, dynamic> args) {
  final index = _slideIndex(deck, args);
  return _slide(deck.slides[index], index);
}

/// Slide summary plus full element detail.
///
/// Geometry is reported in stage pixels because that is the coordinate space
/// every positioning argument uses, so an agent can read a box and feed the
/// same numbers straight back into `update_element`.
Map<String, Object?> _slide(Slide slide, int index) => {
      'index': index,
      'id': slide.id,
      'title': slide.title,
      'backgroundColorHex': slide.backgroundColorHex,
      'notes': slide.notes,
      'transition': slide.effectiveTransition.type.name,
      'elementCount': slide.elements.length,
      'elements': [for (final element in slide.elements) _element(element)],
    };

Map<String, Object?> _element(Element element) {
  final base = <String, Object?>{
    'id': element.id,
    'type': element.type.name,
    'x': element.boundingBox[0],
    'y': element.boundingBox[1],
    'width': element.boundingBox[2],
    'height': element.boundingBox[3],
    'rotation': element.rotation,
    'opacity': element.opacity,
  };
  if (element.name != null) base['name'] = element.name;
  if (element.boundingBox[2] <= 0 || element.boundingBox[3] <= 0) {
    base['hasNegativeExtent'] = true;
  }
  // Type-specific detail, so an agent can verify content it just wrote.
  final json = element.toJson();
  for (final key in [
    'text',
    'shapeType',
    'imageUrl',
    'chartType',
    'categories',
    'series',
    'rows',
    'firstRow',
    'fillColorHex',
    'strokeColorHex',
    'verticalAlignment',
  ]) {
    if (json[key] != null) base[key] = json[key];
  }
  return base;
}

Map<String, Object?> _theme(ThemeSlots theme) => {
        'colors': theme.clrScheme,
        'majorFont': theme.majorFont,
        'minorFont': theme.minorFont,
      };

// ------------------------------------------------------------------- creating

Map<String, Object?> createPresentation(McpState state, Map<String, dynamic> args) {
  final title = args['title'] as String? ?? 'Untitled';
  state.replace(
    Presentation(id: 'pres-${_stamp()}', title: title, slides: const []),
    null,
  );
  return {'title': title, 'slideCount': 0};
}

Map<String, Object?> addSlide(Presentation deck, McpState state, Map<String, dynamic> args) {
  final slide = _slideFrom(args, deck.slides.length);
  state.replace(deck.copyWith(slides: [...deck.slides, slide]), state.filePath);
  return {'slideId': slide.id, 'index': deck.slides.length, 'title': slide.title};
}

/// Creates a slide with several elements in one call.
///
/// The single most useful tool for an agent authoring a deck: one round trip
/// per slide instead of per element, and a malformed element rejects the whole
/// slide rather than leaving a partial one behind.
Map<String, Object?> buildSlide(Presentation deck, McpState state, Map<String, dynamic> args) {
  final specs = (args['elements'] as List?) ?? const [];
  final elements = <Element>[
    // Build every element first so a bad spec fails before the deck changes.
    for (final spec in specs)
      ElementFactory.build(Map<String, dynamic>.from(spec as Map), deck: deck),
  ];
  final slide = _slideFrom(args, deck.slides.length).copyWith(elements: elements);
  state.replace(deck.copyWith(slides: [...deck.slides, slide]), state.filePath);
  return {
    'slideId': slide.id,
    'index': deck.slides.length,
    'elementCount': elements.length,
    'elementIds': [for (final element in elements) element.id],
  };
}

Map<String, Object?> addElement(
  Presentation deck,
  McpState state,
  Map<String, dynamic> spec,
) {
  final index = _slideIndex(deck, spec);
  final element = ElementFactory.build(spec, deck: deck);
  final slide = deck.slides[index];
  _replaceSlide(state, deck, index, slide.copyWith(elements: [...slide.elements, element]));
  return {'elementId': element.id, 'type': element.type.name, 'x': element.boundingBox[0], 'y': element.boundingBox[1]};
}

// ------------------------------------------------------------------- mutating

Map<String, Object?> updateElement(
  Presentation deck,
  McpState state,
  Map<String, dynamic> args,
) {
  final index = _slideIndex(deck, args);
  final slide = deck.slides[index];
  final elementId = args['elementId'] as String?;
  final position = slide.elements.indexWhere((e) => e.id == elementId);
  if (position < 0) {
    throw ArgumentError(
      'No element "$elementId" on slide $index. Call get_slide for the ids.',
    );
  }
  final updated = replaceFields(slide.elements[position], args);
  final elements = List<Element>.from(slide.elements)..[position] = updated;
  _replaceSlide(state, deck, index, slide.copyWith(elements: elements));
  return {'elementId': updated.id, 'changed': _element(updated)};
}

Map<String, Object?> removeElement(
  Presentation deck,
  McpState state,
  Map<String, dynamic> args,
) {
  final index = _slideIndex(deck, args);
  final slide = deck.slides[index];
  final elementId = args['elementId'] as String?;
  final position = slide.elements.indexWhere((e) => e.id == elementId);
  if (position < 0) throw ArgumentError('No element "$elementId" on slide $index');
  final elements = List<Element>.from(slide.elements)..removeAt(position);
  _replaceSlide(state, deck, index, slide.copyWith(elements: elements));
  return {'removed': elementId, 'elementCount': elements.length};
}

Map<String, Object?> removeSlide(
  Presentation deck,
  McpState state,
  Map<String, dynamic> args,
) {
  final index = _slideIndex(deck, args);
  final slides = List<Slide>.from(deck.slides)..removeAt(index);
  state.replace(deck.copyWith(slides: slides), state.filePath);
  return {'removedIndex': index, 'slideCount': slides.length};
}

Map<String, Object?> moveSlide(
  Presentation deck,
  McpState state,
  Map<String, dynamic> args,
) {
  final from = _slideIndex(deck, args);
  final to = _clamp(args['toIndex'], 0, deck.slides.length - 1);
  final slides = List<Slide>.from(deck.slides);
  final moved = slides.removeAt(from);
  slides.insert(to, moved);
  state.replace(deck.copyWith(slides: slides), state.filePath);
  return {'from': from, 'to': to, 'slideId': moved.id};
}

Map<String, Object?> duplicateSlide(
  Presentation deck,
  McpState state,
  Map<String, dynamic> args,
) {
  final index = _slideIndex(deck, args);
  final source = deck.slides[index];
  // Fresh ids keep the copy independently editable and make morph pairing
  // deterministic instead of linking the duplicate to its original.
  final copy = source.copyWith(
    id: 'slide-${_stamp()}',
    elements: [for (final element in source.elements) element.copyWithId('${element.id}-copy-${_stamp()}')],
  );
  final slides = List<Slide>.from(deck.slides);
  slides.insert(index + 1, copy);
  state.replace(deck.copyWith(slides: slides), state.filePath);
  return {'slideId': copy.id, 'index': index + 1};
}

Map<String, Object?> setBackground(
  Presentation deck,
  McpState state,
  Map<String, dynamic> args,
) {
  final index = _slideIndex(deck, args);
  final color = args['colorHex'] as String?;
  if (color == null || !_isHex(color)) {
    throw ArgumentError('colorHex must look like "#0B1020"');
  }
  _replaceSlide(
    state,
    deck,
    index,
    deck.slides[index].copyWith(backgroundColorHex: color),
  );
  return {'slideId': deck.slides[index].id, 'backgroundColorHex': color};
}

Map<String, Object?> setNotes(
  Presentation deck,
  McpState state,
  Map<String, dynamic> args,
) {
  final index = _slideIndex(deck, args);
  final notes = args['notes'];
  if (notes == null) throw ArgumentError('notes is required');
  _replaceSlide(state, deck, index, deck.slides[index].copyWith(notes: notes.toString()));
  return {'slideId': deck.slides[index].id, 'notes': notes.toString()};
}

Map<String, Object?> setTransition(
  Presentation deck,
  McpState state,
  Map<String, dynamic> args,
) {
  final index = _slideIndex(deck, args);
  final name = args['transition'] as String? ?? 'none';
  TransitionType type = TransitionType.none;
  for (final value in TransitionType.values) {
    if (value.name == name) type = value;
  }
  _replaceSlide(
    state,
    deck,
    index,
    deck.slides[index].copyWith(
      transition: TransitionField(
        type: type,
        durationMs: args['durationMs'] is num
            ? (args['durationMs'] as num).round()
            : 450,
      ),
    ),
  );
  return {'slideId': deck.slides[index].id, 'transition': type.name};
}

Map<String, Object?> setTheme(
  Presentation deck,
  McpState state,
  Map<String, dynamic> args,
) {
  final current = deck.theme ?? const ThemeSlots();
  final colors = <String, String>{...current.clrScheme};
  final incoming = args['colors'];
  if (incoming is Map) {
    for (final entry in incoming.entries) {
      final slot = entry.key.toString();
      if (!ThemeSlots.colorSlotNames.contains(slot)) {
        throw ArgumentError(
          'Unknown colour slot "$slot". Valid slots: '
          '${ThemeSlots.colorSlotNames.join(', ')}',
        );
      }
      final value = entry.value.toString();
      if (!_isHex(value)) {
        throw ArgumentError('Colour for $slot must look like "#1A2B3C"');
      }
      colors[slot] = value;
    }
  }
  final fonts = <String, String>{...current.fontScheme};
  if (args['majorFont'] is String) fonts[ThemeSlots.majorFontKey] = args['majorFont'] as String;
  if (args['minorFont'] is String) fonts[ThemeSlots.minorFontKey] = args['minorFont'] as String;

  final theme = ThemeSlots(
    clrScheme: colors,
    fontScheme: fonts,
    slideSize: deck.slideSize,
  );
  state.replace(deck.copyWith(theme: theme), state.filePath);
  return _theme(theme);
}

Map<String, Object?> setSlideSize(
  Presentation deck,
  McpState state,
  Map<String, dynamic> args,
) {
  final preset = args['preset'] as String?;
  final size = switch (preset) {
    'widescreen' => const SlideSize(),
    'standard' => const SlideSize.standard(),
    'hd' => const SlideSize(width: 1920, height: 1080),
    _ => null,
  };
  final width = args['width'];
  final height = args['height'];
  final resolved = (width is num && height is num && width > 0 && height > 0)
      ? SlideSize(width: width.toDouble(), height: height.toDouble())
      : size;
  if (resolved == null) {
    throw ArgumentError('Give preset, or both width and height');
  }
  // Element boxes are absolute stage pixels, so changing the stage size has to
  // scale existing content or a deck moved from 16:9 to 4:3 falls off-slide.
  final scaleX = resolved.width / deck.slideSize.width;
  final scaleY = resolved.height / deck.slideSize.height;
  final slides = [
    for (final slide in deck.slides)
      slide.copyWith(
        elements: [
          for (final element in slide.elements)
            element.copyWithBox([
              element.boundingBox[0] * scaleX,
              element.boundingBox[1] * scaleY,
              element.boundingBox[2] * scaleX,
              element.boundingBox[3] * scaleY,
            ]),
        ],
      ),
  ];
  final theme = deck.theme?.copyWith(slideSize: resolved);
  state.replace(
    deck.copyWith(slides: slides, slideSize: resolved, theme: theme ?? deck.theme),
    state.filePath,
  );
  return {'width': resolved.width, 'height': resolved.height};
}

Map<String, Object?> listPresets(Map<String, dynamic> args) {
  final filter = args['filter'] as String? ?? '';
  final names = GeometryPresets.matching(filter);
  return {
    'filter': filter,
    'count': names.length,
    'presets': names,
    if (filter.isEmpty)
      'families': {
        for (final entry in GeometryPresets.grouped.entries)
          entry.key: entry.value.length,
      },
  };
}

// ------------------------------------------------------------------- helpers

void _replaceSlide(
  McpState state,
  Presentation deck,
  int index,
  Slide updated,
) {
  final slides = List<Slide>.from(deck.slides);
  slides[index] = updated;
  state.replace(deck.copyWith(slides: slides), state.filePath);
}

Slide _slideFrom(Map<String, dynamic> args, int position) {
  final transitionName = args['transition'] as String?;
  TransitionType type = TransitionType.none;
  for (final value in TransitionType.values) {
    if (value.name == transitionName) type = value;
  }
  final background = args['backgroundColorHex'] as String?;
  return Slide(
    id: 'slide-${_stamp()}',
    title: args['title'] as String? ?? 'Slide ${position + 1}',
    elements: const [],
    notes: args['notes'] as String? ?? '',
    backgroundColorHex:
        background != null && _isHex(background) ? background : '#FFFFFF',
    transition: TransitionField(type: type, durationMs: 450),
  );
}

/// Resolves the `slideId` / `index` pair every mutator accepts.
int _slideIndex(Presentation deck, Map<String, dynamic> args) {
  final id = args['slideId'] as String?;
  if (id != null) {
    final index = deck.slides.indexWhere((s) => s.id == id);
    if (index < 0) throw ArgumentError('No slide "$id"');
    return index;
  }
  final raw = args['index'];
  if (raw is num) {
    final index = raw.round();
    if (index < 0 || index >= deck.slides.length) {
      // Naming the valid range is only useful once the deck has slides; on an
      // empty deck the useful fact is that nothing has been created yet.
      if (deck.slides.isEmpty) {
        throw ArgumentError(
          'The deck has no slides yet. Call build_slide or add_slide first.',
        );
      }
      throw ArgumentError(
        'Slide index $index is outside 0..${deck.slides.length - 1}. '
        'Call get_deck for the slide list.',
      );
    }
    return index;
  }
  throw ArgumentError('Pass slideId or index to identify the slide');
}

int _clamp(Object? raw, int min, int max) {
  if (raw is! num) return min;
  return raw.round().clamp(min, max);
}

bool _isHex(String value) =>
    RegExp(r'^#(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$').hasMatch(value);

String _stamp() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);