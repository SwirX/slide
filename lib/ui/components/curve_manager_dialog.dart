import 'package:flutter/material.dart';

import 'package:slide/document/models/animation_curves.dart';
import 'package:slide/ui/components/bezier_curve_editor.dart';

/// Dialog listing built-in and deck-defined curves; can launch the bezier
/// creator to append a new custom curve.
class CurveManagerDialog extends StatelessWidget {
  final List<CurveDef> customCurves;
  final ValueChanged<CurveDef> onCreate;
  final ValueChanged<String> onDelete;

  const CurveManagerDialog({
    super.key,
    required this.customCurves,
    required this.onCreate,
    required this.onDelete,
  });

  static Future<void> show(
    BuildContext context, {
    required List<CurveDef> customCurves,
    required ValueChanged<CurveDef> onCreate,
    required ValueChanged<String> onDelete,
  }) {
    return showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.grey[900],
        child: CurveManagerDialog(
          customCurves: customCurves,
          onCreate: onCreate,
          onDelete: onDelete,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 0),
            child: Row(
              children: [
                const Expanded(
                  child: Text('Curves',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                ...kBuiltInCurves.skip(1).map((c) => _tile(c, removable: false)),
                if (customCurves.isNotEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 6, bottom: 2),
                    child: Text('CUSTOM',
                        style: TextStyle(fontSize: 10, color: Colors.white38)),
                  ),
                ...customCurves.map((c) => _tile(c, removable: true)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.add, size: 16),
              label: const Text('New curve'),
              onPressed: () => _create(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(CurveDef c, {required bool removable}) => ListTile(
        dense: true,
        leading: SizedBox(
          width: 40,
          height: 40,
          child: CustomPaint(painter: _MiniCurvePainter(c)),
        ),
        title: Text(c.name, style: const TextStyle(fontSize: 13)),
        subtitle: Text(
            '(${c.p1x.toStringAsFixed(2)}, ${c.p1y.toStringAsFixed(2)}) '
            '(${c.p2x.toStringAsFixed(2)}, ${c.p2y.toStringAsFixed(2)})',
            style: const TextStyle(fontSize: 10, color: Colors.white38)),
        trailing: removable
            ? IconButton(
                icon: const Icon(Icons.delete_outline, size: 16),
                onPressed: () => onDelete(c.id),
              )
            : null,
      );

  Future<void> _create(BuildContext context) async {
    final created = await showDialog<CurveDef>(
      context: context,
      builder: (_) => const _CurveCreatorDialog(),
    );
    if (created != null) onCreate(created);
  }
}

class _CurveCreatorDialog extends StatefulWidget {
  const _CurveCreatorDialog();

  @override
  State<_CurveCreatorDialog> createState() => _CurveCreatorDialogState();
}

class _CurveCreatorDialogState extends State<_CurveCreatorDialog> {
  final _name = TextEditingController(text: 'My curve');
  CurveDef current = const CurveDef(
      id: '', name: '', p1x: 0.3, p1y: 1.3, p2x: 0.5, p2y: 1);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.grey[900],
      title: const Text('New curve', style: TextStyle(fontSize: 15)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BezierCurveEditor(
            initial: current,
            // The editor owns its drag state; without this callback the
            // dialog saved whatever the defaults were, never the shape
            // the user actually drew.
            onChanged: (c) => setState(() => current = c),
          ),
          TextField(
            controller: _name,
            style: const TextStyle(fontSize: 13),
            decoration: const InputDecoration(labelText: 'Name'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final id = 'curve-${DateTime.now().microsecondsSinceEpoch}';
            Navigator.of(context).pop(CurveDef(
              id: id,
              name: _name.text.trim().isEmpty ? id : _name.text.trim(),
              p1x: current.p1x,
              p1y: current.p1y,
              p2x: current.p2x,
              p2y: current.p2y,
            ));
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _MiniCurvePainter extends CustomPainter {
  final CurveDef c;
  _MiniCurvePainter(this.c);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    Offset pt(double x, double y) => Offset(x * s, (1 - y) * s);
    final path = Path()..moveTo(pt(0, 0).dx, pt(0, 0).dy);
    path.cubicTo(pt(c.p1x, c.p1y).dx, pt(c.p1x, c.p1y).dy,
        pt(c.p2x, c.p2y).dx, pt(c.p2x, c.p2y).dy, pt(1, 1).dx, pt(1, 1).dy);
    canvas.drawPath(
        path,
        Paint()
          ..color = Colors.blueAccent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_MiniCurvePainter old) => old.c != c;
}
