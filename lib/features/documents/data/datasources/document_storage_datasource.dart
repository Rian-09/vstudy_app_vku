import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../local/documents_database.dart';
import '../models/document.dart';

class DocumentStorageDataSource {
  DocumentStorageDataSource({
    required SupabaseClient this._client,
    required this._database,
  });

  DocumentStorageDataSource.localOnly({required this._database})
    : _client = null;

  final SupabaseClient? _client;
  final DocumentsDatabase _database;

  Future<Uint8List> downloadWithProgress({
    required String filePath,
    required void Function(double progress) onProgress,
  }) async {
    final client = _client;
    if (client == null) throw StateError('Không có kết nối Supabase.');
    final signedUrl = await client.storage
        .from('documents')
        .createSignedUrl(filePath, 300);
    final httpClient = http.Client();
    try {
      final response = await httpClient.send(
        http.Request('GET', Uri.parse(signedUrl)),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError('Tải tệp thất bại (${response.statusCode}).');
      }
      final expectedBytes = response.contentLength;
      onProgress(expectedBytes != null && expectedBytes > 0 ? 0 : -1);
      var receivedBytes = 0;
      final chunks = <List<int>>[];
      await for (final chunk in response.stream) {
        chunks.add(chunk);
        receivedBytes += chunk.length;
        if (expectedBytes != null && expectedBytes > 0) {
          onProgress((receivedBytes / expectedBytes).clamp(0, 1).toDouble());
        }
      }
      final bytes = Uint8List(receivedBytes);
      var offset = 0;
      for (final chunk in chunks) {
        bytes.setRange(offset, offset + chunk.length, chunk);
        offset += chunk.length;
      }
      onProgress(1);
      return bytes;
    } finally {
      httpClient.close();
    }
  }

  Future<Uint8List> downloadAndCache({
    required String ownerId,
    required String documentId,
    required String filePath,
    StudyDocument? document,
    Uint8List? bytes,
  }) async {
    final client = _client;
    final downloadedBytes =
        bytes ??
        (client == null
            ? Uint8List(0)
            : await client.storage.from('documents').download(filePath));
    await _database.savePdf(
      ownerId: ownerId,
      id: documentId,
      filePath: filePath,
      bytes: downloadedBytes,
      document: document,
    );
    return downloadedBytes;
  }

  Future<Uint8List?> readCached({
    required String ownerId,
    required String documentId,
  }) {
    return _database.readPdf(ownerId, documentId);
  }

  Future<Uint8List?> getOnlineOrCached({
    required String ownerId,
    required String documentId,
    required String? filePath,
  }) async {
    final cached = await _database.readPdf(ownerId, documentId);
    if (cached != null && cached.isNotEmpty) return cached;
    if (filePath == null || filePath.isEmpty) {
      return cached;
    }
    try {
      final client = _client;
      if (client == null) return cached;
      // Preview fetches must not silently count as user-requested downloads.
      return await client.storage.from('documents').download(filePath);
    } catch (_) {
      return cached;
    }
  }
}
