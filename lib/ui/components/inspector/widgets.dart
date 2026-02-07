import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:slide/core/services/cursor_warp_service.dart';

/// Rounded container that groups one property: an identifying icon+label
/// header above its control(s).
class PropertyCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final Widget child;
  final Widget? trailing;

  const PropertyCard({
    super.key,
    required this.icon,
    required this.label,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2E),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: Colors.white54),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 11, color: Colors.white54, letterSpacing: 0.3),
                ),
              ),
              // ignore: use_null_aware_elements
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

/// Numeric entry with a grabbable icon: hold and drag left/right anywhere on
/// screen to scrub the value (drags keep reporting past window edges, so the
/// gesture survives reaching a screen border). Tapping shows precise text
/// input.
class ScrubField extends StatefulWidget {
  final double value;
  final ValueChanged<double> onChanged;
  final VoidCallback? onCommitStart;
  final double min;
  final double max;
  final String? suffix;
  final double pixelsPerUnit;

  const ScrubField({
    super.key,
    required this.value,
    required this.onChanged,
    this.onCommitStart,
    this.min = -10000,
    this.max = 10000,
    this.suffix,
    this.pixelsPerUnit = 1,
  });

  @override
  State<ScrubField> createState() => _ScrubFieldState();
}

class _ScrubFieldState extends State<ScrubField> {
  bool _editing = false;
  double? _lastPointerX;
  late TextEditingController _controller;
  late FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _focusNode = FocusNode();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _beginEdit() {
    setState(() {
      _editing = true;
      _controller.text = _format(widget.value);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusNode.requestFocus());
  }

  void _commit(String text) {
    final parsed = double.tryParse(text.replaceAll(',', '.'));
    setState(() => _editing = false);
    if (parsed != null) {
      widget.onChanged(parsed.clamp(widget.min, widget.max));
    }
    FocusManager.instance.primaryFocus?.unfocus();
  }

  String _format(double v) =>
      v % 1 == 0 ? v.round().toString() : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Tooltip(
          message: 'Drag to scrub',
          waitDuration: const Duration(milliseconds: 500),
          child: MouseRegion(
            cursor: SystemMouseCursors.resizeLeftRight,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (_) {
                widget.onCommitStart?.call();
                _lastPointerX = null;
              },
              onHorizontalDragUpdate: (details) {
                final bounds = CursorWarpService.instance.screenSize;
                double dx = details.delta.dx;

                // A warp teleports the pointer across the screen, which the
                // next event reports as a giant jump; swallow it.
                if (_lastPointerX != null &&
                    (details.globalPosition.dx - _lastPointerX!).abs() >
                        (bounds?.width ?? 2000) / 2) {
                  dx = 0;
                }
                _lastPointerX = details.globalPosition.dx;

                // Wrap at either horizontal edge so long scrubs keep going.
                if (bounds != null) {
                  const edge = 2.0;
                  if (details.globalPosition.dx <= edge) {
                    CursorWarpService.instance
                        .warpTo(bounds.width - 6, details.globalPosition.dy);
                    _lastPointerX = bounds.width - 6;
                  } else if (details.globalPosition.dx >=
                      bounds.width - edge) {
                    CursorWarpService.instance
                        .warpTo(6, details.globalPosition.dy);
                    _lastPointerX = 6;
                  }
                }

                final fine =
                    HardwareKeyboard.instance.isShiftPressed ? 0.1 : 1.0;
                final next =
                    (widget.value + dx * widget.pixelsPerUnit * fine)
                        .clamp(widget.min, widget.max);
                widget.onChanged(next);
              },
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: Colors.grey[700],
                  borderRadius: BorderRadius.circular(7),
                ),
                child: const Icon(Icons.drag_indicator,
                    size: 14, color: Colors.white70),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _editing
              ? SizedBox(
                  height: 30,
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                          RegExp(r'^-?\d*[.,]?\d*')),
                    ],
                    style:
                        const TextStyle(fontSize: 13, color: Colors.white),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.grey[900],
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 8),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(7),
                        borderSide: const BorderSide(color: Colors.blueAccent),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(7),
                        borderSide: const BorderSide(color: Colors.blueAccent),
                      ),
                      suffixText: widget.suffix,
                      suffixStyle:
                          const TextStyle(fontSize: 11, color: Colors.white38),
                      isDense: true,
                    ),
                    onSubmitted: _commit,
                  ),
                )
              : InkWell(
                  borderRadius: BorderRadius.circular(7),
                  onTap: _beginEdit,
                  child: Container(
                    height: 30,
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: Colors.grey[850],
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      '${_format(widget.value)}${widget.suffix ?? ''}',
                      style:
                          const TextStyle(fontSize: 13, color: Colors.white),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}
