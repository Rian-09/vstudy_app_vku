import 'dart:convert';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../ai_planner/domain/entities/ocr_schedule_draft.dart';

abstract interface class TimetableAiScanner {
  Future<WeeklyScheduleDraft> scan(String imagePath);
}

class AiGatewayTimetableScanner implements TimetableAiScanner {
  AiGatewayTimetableScanner(this._client);

  final SupabaseClient _client;

  @override
  Future<WeeklyScheduleDraft> scan(String imagePath) async {
    final file = File(imagePath);
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty || bytes.length > 15 * 1024 * 1024) {
      throw const FormatException('Ảnh phải có dung lượng dưới 15 MB.');
    }
    final extension = imagePath.split('.').last.toLowerCase();
    final mimeType = switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
    final response = await _client.functions.invoke(
      'ai-gateway',
      body: {
        'action': 'scan_timetable',
        'uploaded_file': {
          'name': file.uri.pathSegments.last,
          'content_type': mimeType,
          'base64': base64Encode(bytes),
        },
      },
    );
    final data = response.data;
    if (data is! Map || data['entries'] is! List) {
      final error = data is Map && data['error'] is String
          ? data['error'] as String
          : 'AI không trả về thời khóa biểu hợp lệ.';
      throw FormatException(error);
    }
    final entries = <ScheduleEntryDraft>[];
    for (final raw in data['entries'] as List) {
      if (raw is! Map) continue;
      final weekday = (raw['weekday'] as num?)?.toInt();
      final periods =
          (raw['periods'] as List?)
              ?.whereType<num>()
              .map((period) => period.toInt())
              .where((period) => period >= 1 && period <= 10)
              .toSet()
              .toList()
            ?..sort();
      final subject = raw['subject'] is String
          ? (raw['subject'] as String).trim()
          : '';
      if (weekday == null ||
          weekday < 1 ||
          weekday > 7 ||
          periods == null ||
          periods.isEmpty ||
          subject.isEmpty) {
        continue;
      }
      entries.add(
        ScheduleEntryDraft(
          weekday: weekday,
          periods: periods,
          subject: subject,
          location: raw['location'] as String? ?? '',
          note: raw['note'] as String? ?? '',
          confidence: 0.85,
        ),
      );
    }
    if (entries.isEmpty) {
      throw const FormatException(
        'Không nhận diện được môn học và tiết học. Hãy chọn ảnh rõ hơn.',
      );
    }
    final diagnostics =
        (data['diagnostics'] as List?)?.whereType<String>().toList() ??
        const <String>[];
    return WeeklyScheduleDraft(entries: entries, validationIssues: diagnostics);
  }
}
