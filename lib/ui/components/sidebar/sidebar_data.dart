import 'package:flutter/material.dart' hide Element;
import 'package:slide/document/models/element.dart';
import 'package:slide/document/models/slide.dart';

/// Everything the sidebar renders and every action it can raise.
///
/// Gathered by the editor page so the sidebar stays presentational: it holds no
/// document reference and reaches back only through these callbacks.
class SidebarData {
  const SidebarData({
    required this.slides,
    required this.currentSlide,
    required this.currentSlideIndex,
    required this.elements,
    required this.selectedIds,
    required this.onSelectSlide,
    required this.onAddSlide,
    required this.onDuplicateSlide,
    required this.onDeleteSlide,
    required this.onMoveSlide,
    required this.onSelectElement,
    required this.onRenameElement,
    required this.onReorderElements,
    required this.onDuplicateElement,
    required this.onDeleteElement,
    this.onToggleElementVisibility,
    this.onToggleElementLock,
    this.hiddenElementIds = const {},
    this.lockedElementIds = const {},
  });

  final List<Slide> slides;
  final Slide? currentSlide;
  final int currentSlideIndex;
  final List<Element> elements;
  final List<String> selectedIds;

  final ValueChanged<int> onSelectSlide;
  final VoidCallback onAddSlide;
  final void Function(int index) onDuplicateSlide;
  final void Function(int index) onDeleteSlide;
  final void Function(int from, int to) onMoveSlide;

  final ValueChanged<String> onSelectElement;
  final void Function(String id, String name) onRenameElement;
  final void Function(int fromModel, int toModel) onReorderElements;
  final ValueChanged<String> onDuplicateElement;
  final ValueChanged<String> onDeleteElement;

  /// Optional layer toggles. Null hides the control rather than showing a
  /// dead one, so the sidebar can ship before the editor wires them.
  final ValueChanged<String>? onToggleElementVisibility;
  final ValueChanged<String>? onToggleElementLock;
  final Set<String> hiddenElementIds;
  final Set<String> lockedElementIds;
}
