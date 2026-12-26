/// Public surface of the OOXML engine.
///
/// One import so callers do not reach into `src/`.
library;

export 'src/export/export_result.dart';
export 'src/export/pptx_exporter.dart';
export 'src/import/import_result.dart';
export 'src/import/pptx_importer.dart';
export 'src/package/pptx_package.dart' show PptxPackage;
export 'src/package/xml_lookup.dart' show PptxFormatException;
export 'src/theme/theme_resolver.dart';
export 'src/units/unit_converter.dart';
