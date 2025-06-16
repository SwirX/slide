import 'dart:convert';
import 'dart:io';

import 'package:slide/document/models/presentation.dart';

class DocumentStorage {
  Future<void> save(Presentation presentation, String filePath) async {
    final json = presentation.toJson();
    final file = File(filePath);
    await file.writeAsString(jsonEncode(json));
  }

  Future<Presentation?> load(File file) async {
    final jsonString = await file.readAsString();
    final jsonData = jsonDecode(jsonString);
    return Presentation.fromJson(jsonData);
  }
}
