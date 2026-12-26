import 'package:flutter/material.dart' hide Element;
import 'package:slide/core/constants/enums.dart';
import 'package:slide/document/models/chart/chart_element.dart';
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/group.dart';
import 'package:slide/document/models/shape_element.dart';
import 'package:slide/document/models/smartart/smart_art_element.dart';
import 'package:slide/document/models/table/table_element.dart';
import 'package:slide/document/models/text_element.dart';

/// Human label for a layer row, from the element's name or its kind.
String autoLabel(Element element) {
  final name = element.name;
  if (name != null && name.trim().isNotEmpty) return name;

  return switch (element.type) {
    ElementType.text => _textLabel(element as TextElement),
    ElementType.image => 'Image',
    ElementType.pen => 'Drawing',
    ElementType.group => 'Group (${(element as GroupElement).elements.length})',
    ElementType.video => 'Video',
    ElementType.audio => 'Audio',
    ElementType.shape => _capitalize((element as ShapeElement).shapeType),
    ElementType.table => _tableLabel(element as TableElement),
    ElementType.chart => '${(element as ChartElement).chartType.label} chart',
    ElementType.smartArt =>
      '${(element as SmartArtElement).layoutId.label} diagram',
  };
}

String _textLabel(TextElement element) {
  final text = element.text.trim();
  return text.isEmpty ? 'Text' : text;
}

String _tableLabel(TableElement element) =>
    'Table ${element.rowCount}x${element.columnCount}';

String _capitalize(String value) =>
    value.isEmpty ? value : value[0].toUpperCase() + value.substring(1);

/// Type icon for a layer row.
IconData iconFor(Element element) {
  return switch (element.type) {
    ElementType.text => Icons.text_fields_rounded,
    ElementType.image => Icons.image_outlined,
    ElementType.pen => Icons.gesture_rounded,
    ElementType.group => Icons.workspaces_outline,
    ElementType.video => Icons.movie_outlined,
    ElementType.audio => Icons.music_note_outlined,
    ElementType.shape => _shapeIcon((element as ShapeElement).shapeType),
    ElementType.table => Icons.table_chart_outlined,
    ElementType.chart => Icons.bar_chart_rounded,
    ElementType.smartArt => Icons.account_tree_outlined,
  };
}

IconData _shapeIcon(String shapeType) => switch (shapeType) {
      'circle' => Icons.circle_outlined,
      'triangle' => Icons.change_history_outlined,
      'star' => Icons.star_border_rounded,
      'line' => Icons.horizontal_rule_rounded,
      'arrow' => Icons.arrow_forward_rounded,
      _ => Icons.crop_square_rounded,
    };
