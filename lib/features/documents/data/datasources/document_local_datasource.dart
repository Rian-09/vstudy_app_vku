import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../../../../core/database/app_database.dart';

class DocumentLocalDataSource {
  const DocumentLocalDataSource(this._database);

  final AppDatabase _database;

  Future<String?> findPdfPath(String documentId) async {
    final cached = await _database.findOfflineDocument(documentId);
    if (cached == null) return null;

    if (await File(cached.localPath).exists()) {
      return cached.localPath;
    }

    await _database.removeOfflineDocument(documentId);
    return null;
  }

  Future<String> savePdf({
    required String documentId,
    required String title,
    required Uint8List bytes,
  }) async {
    if (bytes.length < 5 ||
        String.fromCharCodes(bytes.take(5)) != '%PDF-') {
      throw const FormatException('Tệp tải về không phải là PDF hợp lệ.');
    }

    final appDirectory = await getApplicationSupportDirectory();
    final downloadDirectory = Directory(
      path.join(appDirectory.path, 'offline_documents'),
    );
    await downloadDirectory.create(recursive: true);

    final safeId = documentId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final file = File(path.join(downloadDirectory.path, '$safeId.pdf'));
    final temporaryFile = File('${file.path}.tmp');
    await temporaryFile.writeAsBytes(bytes, flush: true);

    if (await file.exists()) {
      await file.delete();
    }
    await temporaryFile.rename(file.path);

    try {
      await _database.saveOfflineDocument(
        documentId: documentId,
        title: title,
        localPath: file.path,
      );
    } catch (_) {
      if (await file.exists()) {
        await file.delete();
      }
      rethrow;
    }

    return file.path;
  }
}
