import 'dart:typed_data';

import 'package:slide/ooxml/src/import/import_result.dart';

/// The result of a PPTX export: the zip bytes and a fidelity report.
///
/// Reuses [ImportWarning] so every warning vocabulary shared between import and
/// export uses a single type and a single set of severities.
class ExportResult {
  const ExportResult({required this.bytes, this.warnings = const []});

  final Uint8List bytes;
  final List<ImportWarning> warnings;

  int get droppedCount =>
      warnings.where((w) => w.severity == ImportSeverity.dropped).length;
  int get degradedCount =>
      warnings.where((w) => w.severity == ImportSeverity.degraded).length;

  Map<String, dynamic> get summary => {
        'byteCount': bytes.length,
        'warnings': warnings.length,
        'dropped': droppedCount,
        'degraded': degradedCount,
      };
}
