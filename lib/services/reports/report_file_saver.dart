import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Writes export bytes to a local documents/downloads folder.
class ReportFileSaver {
  const ReportFileSaver();

  Future<File> saveBytes({
    required List<int> bytes,
    required String fileName,
  }) async {
    final dir = await _resolveDirectory();
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<Directory> _resolveDirectory() async {
    try {
      final downloads = await getDownloadsDirectory();
      if (downloads != null) return downloads;
    } catch (_) {
      // Fall through — desktop may not expose downloads.
    }
    return getApplicationDocumentsDirectory();
  }
}
