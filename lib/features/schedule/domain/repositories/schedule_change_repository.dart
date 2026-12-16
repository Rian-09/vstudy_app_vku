import '../entities/schedule_change.dart';
import '../entities/schedule_occurrence_override.dart';

abstract interface class ScheduleChangeRepository {
  Future<void> savePending(String userId, List<ScheduleChange> changes);
  Future<List<ScheduleChange>> getPending(String userId);
  Future<void> setStatus(String id, ScheduleChangeStatus status);
}

abstract interface class ScheduleOccurrenceOverrideRepository {
  Future<List<ScheduleOccurrenceOverride>> getAll();
  Future<void> save(ScheduleOccurrenceOverride override);
}
