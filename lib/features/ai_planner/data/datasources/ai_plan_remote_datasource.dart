import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/ai_study_plan.dart';
import '../models/ai_study_plan_model.dart';

class AiPlanRemoteDataSource {
  const AiPlanRemoteDataSource(this._client);

  final SupabaseClient _client;

  Future<AiStudyPlan> generate() async {
    final localNow = DateTime.now();
    final response = await _client.functions
        .invoke(
          'ai-study-planner',
          body: {
            'localDate': localNow.toIso8601String().substring(0, 10),
            'timeZoneOffsetMinutes': localNow.timeZoneOffset.inMinutes,
          },
        )
        .timeout(const Duration(seconds: 30));
    if (response.data is! Map) {
      throw const FormatException('AI planner returned an invalid response.');
    }
    final body = Map<String, dynamic>.from(response.data as Map);
    if (body['plan'] is! Map) {
      throw const FormatException('AI planner response has no plan.');
    }
    final planJson = Map<String, dynamic>.from(body['plan'] as Map)
      ..['id'] = body['id'];
    return AiStudyPlanModel.fromJson(planJson);
  }
}
