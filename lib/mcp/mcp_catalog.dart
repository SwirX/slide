/// The MCP tool catalogue.
///
/// Kept apart from the dispatcher so the schemas read as documentation for the
/// agent, and so a client can `tools/list` without loading any deck code.
abstract final class McpToolCatalog {
  static const String deckRequired =
      'Must be called after create_presentation, load_presentation or import_pptx.';

  /// (name, description, properties, required) for every exposed tool.
  static List<({String name, String description, Map<String, Object?> properties, List<String> required})>
      get all => [
    (
      name: 'create_presentation',
      description:
          'Start a new empty deck. Any existing deck in this session is replaced.',
      properties: {
        'title': {'type': 'string', 'description': 'Deck title shown in the UI'},
      },
      required: [],
    ),
    (
      name: 'load_presentation',
      description: 'Load a .sldeck bundle written by Slide.',
      properties: {
        'path': {'type': 'string', 'description': 'Absolute path to the .sldeck file'},
      },
      required: ['path'],
    ),
    (
      name: 'import_pptx',
      description:
          'Import a PowerPoint file, replacing the current deck. Text, shapes, '
              'pictures, tables, charts, notes and transitions are converted to '
              'native editable elements.',
      properties: {
        'path': {'type': 'string', 'description': 'Absolute path to the .pptx file'},
      },
      required: ['path'],
    ),
    (
      name: 'save_presentation',
      description:
          'Write the deck as a .sldeck bundle including media and fonts, so the '
              'GUI can open it with everything intact.',
      properties: {
        'path': {
          'type': 'string',
          'description': 'Target path. Defaults to the path the deck was loaded from.',
        },
      },
      required: [],
    ),
    (
      name: 'export_pptx',
      description:
          'Write the deck as a .pptx file readable by PowerPoint, Keynote and '
              'Google Slides.',
      properties: {
        'path': {'type': 'string', 'description': 'Target path ending in .pptx'},
      },
      required: ['path'],
    ),
    (
      name: 'get_deck',
      description:
          'Full description of the deck: every slide with every element, its '
              'geometry in stage pixels, and its text. Use this to verify what '
              'you built or to inspect an imported file.',
      properties: {},
      required: [],
    ),
    (
      name: 'get_slide',
      description: 'Full description of one slide, including element detail.',
      properties: {
        'slideId': {'type': 'string'},
        'index': {
          'type': 'integer',
          'description': 'Zero-based slide index. Use this instead of slideId.',
        },
      },
      required: [],
    ),
    (
      name: 'add_slide',
      description: 'Append a slide to the end of the deck.',
      properties: {
        'title': {'type': 'string'},
        'backgroundColorHex': {'type': 'string', 'description': 'e.g. "#0B1020"'},
        'notes': {'type': 'string', 'description': 'Speaker notes'},
        'transition': {
          'type': 'string',
          'enum': ['morph', 'fade', 'wipe', 'push', 'cover', 'reveal'],
          'description': 'Transition played when the slide is entered',
        },
      },
      required: [],
    ),
    (
      name: 'build_slide',
      description:
          'Create one slide with several elements in a single call. Preferred '
              'over repeated add_* calls: one round trip per slide instead of '
              'one per element, and the whole slide lands atomically.',
      properties: {
        'title': {'type': 'string'},
        'backgroundColorHex': {'type': 'string'},
        'notes': {'type': 'string'},
        'transition': {
          'type': 'string',
          'enum': ['morph', 'fade', 'wipe', 'push', 'cover', 'reveal'],
        },
        'elements': {
          'type': 'array',
          'description': 'Elements in paint order, first is bottom-most.',
          'items': {
            'type': 'object',
            'properties': {
              'type': {
                'type': 'string',
                'enum': ['text', 'shape', 'image', 'chart', 'table'],
              },
              'text': {'type': 'string', 'description': 'For type=text'},
              'name': {'type': 'string', 'description': 'Display label in the layers panel'},
              'x': {'type': 'number', 'description': 'Left edge in stage pixels'},
              'y': {'type': 'number', 'description': 'Top edge in stage pixels'},
              'width': {'type': 'number'},
              'height': {'type': 'number'},
              'rotation': {'type': 'number', 'description': 'Degrees clockwise'},
              'opacity': {'type': 'number', 'description': '0.0 to 1.0'},
              'fontSize': {'type': 'number', 'description': 'Points, for type=text'},
              'fontFamily': {'type': 'string', 'description': 'For type=text'},
              'bold': {'type': 'boolean', 'description': 'For type=text'},
              'italic': {'type': 'boolean', 'description': 'For type=text'},
              'underline': {'type': 'boolean', 'description': 'For type=text'},
              'colorHex': {'type': 'string', 'description': 'Text colour or shape fill'},
              'align': {
                'type': 'string',
                'enum': ['left', 'center', 'right', 'justify'],
                'description': 'Paragraph alignment, for type=text',
              },
              'verticalAlignment': {
                'type': 'string',
                'enum': ['top', 'middle', 'bottom'],
                'description': 'For type=text',
              },
              'geometry': {
                'type': 'string',
                'description':
                    'OOXML preset name for type=shape: rect, roundRect, ellipse, '
                        'triangle, star5, rightArrow, line and 180 others',
              },
              'strokeColorHex': {'type': 'string', 'description': 'For type=shape'},
              'strokeWidth': {'type': 'number', 'description': 'For type=shape'},
              'cornerRadius': {'type': 'number', 'description': 'Corner rounding in pixels'},
              'path': {
                'type': 'string',
                'description': 'File path for type=image. Embedded in exports.',
              },
              'chartType': {
                'type': 'string',
                'enum': ['column', 'bar', 'line', 'pie', 'doughnut', 'area', 'scatter'],
                'description': 'For type=chart',
              },
              'categories': {
                'type': 'array',
                'items': {'type': 'string'},
                'description': 'Category labels, for type=chart',
              },
              'series': {
                'type': 'array',
                'description': 'For type=chart',
                'items': {
                  'type': 'object',
                  'properties': {
                    'name': {'type': 'string'},
                    'values': {'type': 'array', 'items': {'type': 'number'}},
                    'colorHex': {'type': 'string'},
                  },
                  'required': ['values'],
                },
              },
              'rows': {
                'type': 'array',
                'description':
                    'Row-major cell text for type=table. Rows must all be the same length.',
                'items': {'type': 'array', 'items': {'type': 'string'}},
              },
              'firstRowIsHeader': {
                'type': 'boolean',
                'description': 'For type=table. Bolds the first row.',
              },
            },
            'required': ['type'],
          },
        },
      },
      required: [],
    ),
    (
      name: 'remove_slide',
      description: 'Delete a slide by id or index.',
      properties: {
        'slideId': {'type': 'string'},
        'index': {'type': 'integer'},
      },
      required: [],
    ),
    (
      name: 'move_slide',
      description: 'Reorder a slide, moving it to a new zero-based index.',
      properties: {
        'slideId': {'type': 'string'},
        'index': {'type': 'integer'},
        'toIndex': {'type': 'integer'},
      },
      required: ['toIndex'],
    ),
    (
      name: 'duplicate_slide',
      description:
          'Copy a slide and all its elements. Element ids are regenerated so the '
              'copy can be edited independently.',
      properties: {
        'slideId': {'type': 'string'},
        'index': {'type': 'integer'},
      },
      required: [],
    ),
    (
      name: 'add_text',
      description: 'Add a text box. Prefer build_slide when adding several elements.',
      properties: {
        'slideId': {'type': 'string'},
        'index': {'type': 'integer'},
        'text': {'type': 'string'},
        'x': {'type': 'number'},
        'y': {'type': 'number'},
        'width': {'type': 'number'},
        'height': {'type': 'number'},
        'fontSize': {'type': 'number'},
        'fontFamily': {'type': 'string'},
        'bold': {'type': 'boolean'},
        'italic': {'type': 'boolean'},
        'underline': {'type': 'boolean'},
        'colorHex': {'type': 'string'},
        'align': {
          'type': 'string',
          'enum': ['left', 'center', 'right', 'justify'],
        },
        'verticalAlignment': {'type': 'string', 'enum': ['top', 'middle', 'bottom']},
      },
      required: ['text'],
    ),
    (
      name: 'add_shape',
      description: 'Add a preset shape by OOXML geometry name.',
      properties: {
        'slideId': {'type': 'string'},
        'index': {'type': 'integer'},
        'geometry': {'type': 'string', 'description': 'rect, roundRect, ellipse…'},
        'x': {'type': 'number'},
        'y': {'type': 'number'},
        'width': {'type': 'number'},
        'height': {'type': 'number'},
        'fillColorHex': {'type': 'string'},
        'strokeColorHex': {'type': 'string'},
        'strokeWidth': {'type': 'number'},
        'cornerRadius': {'type': 'number'},
        'rotation': {'type': 'number'},
      },
      required: ['geometry'],
    ),
    (
      name: 'add_image',
      description:
          'Add an image from disk. The file is embedded when exporting, so the '
              'result does not depend on the original path.',
      properties: {
        'slideId': {'type': 'string'},
        'index': {'type': 'integer'},
        'path': {'type': 'string'},
        'x': {'type': 'number'},
        'y': {'type': 'number'},
        'width': {'type': 'number'},
        'height': {'type': 'number'},
      },
      required: ['path'],
    ),
    (
      name: 'add_chart',
      description: 'Add a data-bound chart. Values survive export to .pptx.',
      properties: {
        'slideId': {'type': 'string'},
        'index': {'type': 'integer'},
        'chartType': {
          'type': 'string',
          'enum': ['column', 'bar', 'line', 'pie', 'doughnut', 'area', 'scatter'],
        },
        'categories': {'type': 'array', 'items': {'type': 'string'}},
        'series': {
          'type': 'array',
          'items': {
            'type': 'object',
            'properties': {
              'name': {'type': 'string'},
              'values': {'type': 'array', 'items': {'type': 'number'}},
              'colorHex': {'type': 'string'},
            },
            'required': ['values'],
          },
        },
        'x': {'type': 'number'},
        'y': {'type': 'number'},
        'width': {'type': 'number'},
        'height': {'type': 'number'},
        'showLegend': {'type': 'boolean'},
      },
      required: ['chartType', 'series'],
    ),
    (
      name: 'add_table',
      description: 'Add a table. Rows are row-major cell text arrays.',
      properties: {
        'slideId': {'type': 'string'},
        'index': {'type': 'integer'},
        'rows': {'type': 'array', 'items': {'type': 'array', 'items': {'type': 'string'}}},
        'x': {'type': 'number'},
        'y': {'type': 'number'},
        'width': {'type': 'number'},
        'height': {'type': 'number'},
        'firstRowIsHeader': {'type': 'boolean'},
      },
      required: ['rows'],
    ),
    (
      name: 'update_element',
      description:
          'Change one element. Supply only the fields to change: geometry '
              '(x/y/width/height/rotation), text content, run styling '
              '(fontSize/fontFamily/bold/italic/underline/colorHex), shape fill '
              'and stroke, opacity or corner radius.',
      properties: {
        'slideId': {'type': 'string'},
        'elementId': {'type': 'string'},
        'text': {'type': 'string'},
        'x': {'type': 'number'},
        'y': {'type': 'number'},
        'width': {'type': 'number'},
        'height': {'type': 'number'},
        'rotation': {'type': 'number'},
        'opacity': {'type': 'number'},
        'cornerRadius': {'type': 'number'},
        'fontSize': {'type': 'number'},
        'fontFamily': {'type': 'string'},
        'bold': {'type': 'boolean'},
        'italic': {'type': 'boolean'},
        'underline': {'type': 'boolean'},
        'colorHex': {'type': 'string'},
        'fillColorHex': {'type': 'string'},
        'strokeColorHex': {'type': 'string'},
        'strokeWidth': {'type': 'number'},
        'align': {'type': 'string', 'enum': ['left', 'center', 'right', 'justify']},
        'verticalAlignment': {'type': 'string', 'enum': ['top', 'middle', 'bottom']},
      },
      required: [],
    ),
    (
      name: 'remove_element',
      description: 'Delete an element from a slide.',
      properties: {
        'slideId': {'type': 'string'},
        'elementId': {'type': 'string'},
      },
      required: [],
    ),
    (
      name: 'set_slide_background',
      description: 'Set a slide background colour.',
      properties: {
        'slideId': {'type': 'string'},
        'index': {'type': 'integer'},
        'colorHex': {'type': 'string'},
      },
      required: ['colorHex'],
    ),
    (
      name: 'set_slide_notes',
      description: 'Set the speaker notes shown in presenter view.',
      properties: {
        'slideId': {'type': 'string'},
        'index': {'type': 'integer'},
        'notes': {'type': 'string'},
      },
      required: ['notes'],
    ),
    (
      name: 'set_slide_transition',
      description: 'Set the transition played when the slide is entered.',
      properties: {
        'slideId': {'type': 'string'},
        'index': {'type': 'integer'},
        'transition': {
          'type': 'string',
          'enum': ['none', 'morph', 'fade', 'wipe', 'push', 'cover', 'reveal'],
        },
        'durationMs': {'type': 'integer'},
      },
      required: ['transition'],
    ),
    (
      name: 'set_theme',
      description:
          'Set the deck theme. Colours use OOXML slot names (dk1, lt1, dk2, '
              'lt2, accent1…accent6, hlink, folHlink) and are written into the '
              'theme part on export.',
      properties: {
        'colors': {
          'type': 'object',
          'description': 'Slot name to hex value.',
          'additionalProperties': {'type': 'string'},
        },
        'majorFont': {'type': 'string', 'description': 'Heading typeface'},
        'minorFont': {'type': 'string', 'description': 'Body typeface'},
      },
      required: [],
    ),
    (
      name: 'set_slide_size',
      description:
          'Set the stage size. Give width and height in pixels, or use a '
              'preset: widescreen (1600x900), standard (1200x900), hd (1920x1080).',
      properties: {
        'preset': {'type': 'string', 'enum': ['widescreen', 'standard', 'hd']},
        'width': {'type': 'number'},
        'height': {'type': 'number'},
      },
      required: [],
    ),
    (
      name: 'list_geometry_presets',
      description:
          'List the OOXML shape preset names accepted by the geometry field of '
              'add_shape and build_slide. Call this instead of guessing names.',
      properties: {
        'filter': {
          'type': 'string',
          'description': 'Substring to filter on, e.g. "arrow" or "star"',
        },
      },
      required: [],
    ),
  ];

  /// JSON-RPC shape of a `tools/list` response.
  static List<Map<String, Object?>> asToolSchemas() => [
        for (final tool in all)
          {
            'name': tool.name,
            'description': tool.description,
            'inputSchema': {
              'type': 'object',
              'properties': tool.properties,
              if (tool.required.isNotEmpty) 'required': tool.required,
            },
          },
      ];

  static List<String> names() => [for (final tool in all) tool.name];
}