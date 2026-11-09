import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:typed_data';

import '../models/document.dart';

/// Reads published document metadata from Supabase.
///
/// Files remain private in Storage; the file path is retained for the later
/// signed-download flow and is never exposed as a public URL.
class DocumentRemoteDataSource {
  const DocumentRemoteDataSource(this._client) : _clientProvider = null;

  const DocumentRemoteDataSource.lazy(this._clientProvider) : _client = null;

  final SupabaseClient? _client;
  final SupabaseClient Function()? _clientProvider;

  SupabaseClient get _supabaseClient => _client ?? _clientProvider!();

  Future<List<StudyDocument>> fetchPublishedDocuments() async {
    final rows = await _supabaseClient
        .from('documents')
        .select('*, subjects(name)')
        .eq('is_published', true)
        .order('created_at', ascending: false);

    return (rows as List)
        .map(
          (row) =>
              StudyDocument.fromSupabase(Map<String, dynamic>.from(row as Map)),
        )
        .toList(growable: false);
  }

  Future<Uint8List> downloadPublishedPdf(String filePath) async {
    final bytes = await _supabaseClient.storage
        .from('documents')
        .download(filePath);
    if (bytes.isEmpty) {
      throw StateError('Tệp PDF trên máy chủ đang trống.');
    }
    return bytes;
  }
}
