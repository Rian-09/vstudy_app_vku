import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/database/database_provider.dart';
import '../../data/datasources/offline_first_schedule_datasource.dart';
import '../../data/datasources/schedule_datasource.dart';
import '../../data/datasources/schedule_local_datasource.dart';
import '../../data/datasources/reminder_service.dart';
import '../../data/models/calendar_event.dart';
import '../../data/repositories/schedule_repository_impl.dart';
import '../../domain/entities/schedule_event.dart';
import '../../domain/repositories/schedule_repository.dart';
import '../../domain/usecases/schedule_usecases.dart';
import '../../domain/usecases/filter_schedule_events_usecase.dart';

final scheduleNetworkStatusProvider = StateProvider<bool?>((ref) => null);
final scheduleSyncErrorProvider = StateProvider<String?>((ref) => null);

final scheduleRepositoryProvider = Provider<ScheduleRepository>((ref) {
  final dataSource = OfflineFirstScheduleDataSource(
    localDataSource: ScheduleLocalDataSource(ref.watch(appDatabaseProvider)),
    remoteDataSource: SupabaseScheduleDataSource(Supabase.instance.client),
    connectivity: Connectivity(),
    onNetworkStatusChanged: (isOnline) {
      ref.read(scheduleNetworkStatusProvider.notifier).state = isOnline;
    },
    onSyncErrorChanged: (message) {
      ref.read(scheduleSyncErrorProvider.notifier).state = message;
    },
  );
  dataSource.start();
  ref.onDispose(dataSource.dispose);
  return ScheduleRepositoryImpl(dataSource);
});

final getScheduleEventsUseCaseProvider = Provider(
  (ref) => GetScheduleEventsUseCase(ref.watch(scheduleRepositoryProvider)),
);
final addScheduleEventUseCaseProvider = Provider(
  (ref) => AddScheduleEventUseCase(ref.watch(scheduleRepositoryProvider)),
);
final updateScheduleEventUseCaseProvider = Provider(
  (ref) => UpdateScheduleEventUseCase(ref.watch(scheduleRepositoryProvider)),
);
final deleteScheduleEventUseCaseProvider = Provider(
  (ref) => DeleteScheduleEventUseCase(ref.watch(scheduleRepositoryProvider)),
);
final updateScheduleStatusUseCaseProvider = Provider(
  (ref) => UpdateScheduleStatusUseCase(ref.watch(scheduleRepositoryProvider)),
);
final filterScheduleEventsUseCaseProvider = Provider(
  (ref) => const FilterScheduleEventsUseCase(),
);

final scheduleControllerProvider = StateNotifierProvider<ScheduleController,
    AsyncValue<List<CalendarEvent>>>((ref) {
  final controller = ScheduleController(
    getEvents: ref.watch(getScheduleEventsUseCaseProvider),
    addEvent: ref.watch(addScheduleEventUseCaseProvider),
    updateEvent: ref.watch(updateScheduleEventUseCaseProvider),
    deleteEvent: ref.watch(deleteScheduleEventUseCaseProvider),
    reminderService: ReminderService.instance,
    updateStatus: ref.watch(updateScheduleStatusUseCaseProvider),
    filterEvents: ref.watch(filterScheduleEventsUseCaseProvider),
  );
  controller.load();
  return controller;
});

class ScheduleController extends StateNotifier<AsyncValue<List<CalendarEvent>>> {
  ScheduleController({
    required this._getEvents,
    required this._addEvent,
    required this._updateEvent,
    required this._deleteEvent,
    required this._reminderService,
    required this._updateStatus,
    required this._filterEvents,
  }) : super(const AsyncLoading());

  final GetScheduleEventsUseCase _getEvents;
  final AddScheduleEventUseCase _addEvent;
  final UpdateScheduleEventUseCase _updateEvent;
  final DeleteScheduleEventUseCase _deleteEvent;
  final ReminderService _reminderService;
  final UpdateScheduleStatusUseCase _updateStatus;
  final FilterScheduleEventsUseCase _filterEvents;

  Future<void> load() async {
    state = const AsyncLoading();
    try {
      final events = await _getEvents();
      state = AsyncData(_sortedModels(events));
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
    }
  }

  Future<bool> add(CalendarEvent event) async {
    final success = await _mutate(() => _addEvent(_toEntity(event)));
    if (success) await _reminderService.scheduleFor(_toEntity(event));
    return success;
  }

  Future<bool> update(CalendarEvent event) async {
    final success = await _mutate(() => _updateEvent(_toEntity(event)));
    if (success) await _reminderService.scheduleFor(_toEntity(event));
    return success;
  }

  Future<bool> delete(String id) async {
    final success = await _mutate(() => _deleteEvent(id));
    if (success) await _reminderService.cancelFor(id);
    return success;
  }

  Future<bool> updateStatus(String id, ScheduleEventStatus status) async {
    try {
      await _updateStatus(id, status);
      final events = await _getEvents();
      state = AsyncData(_sortedModels(events));
      return true;
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
      return false;
    }
  }

  Future<bool> _mutate(Future<void> Function() action) async {
    try {
      await action();
      final events = await _getEvents();
      state = AsyncData(_sortedModels(events));
      return true;
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
      return false;
    }
  }

  List<CalendarEvent> filteredEvents(ScheduleEventFilter filter) {
    final current = state.valueOrNull ?? const <CalendarEvent>[];
    return _filterEvents(current.map(_toEntity), filter).map(_toModel).toList();
  }

  List<CalendarEvent> _sortedModels(List<ScheduleEvent> events) =>
      _filterEvents(events, const ScheduleEventFilter())
          .map(_toModel)
          .toList(growable: false);
}

ScheduleEvent _toEntity(CalendarEvent event) => ScheduleEvent(
  id: event.id,
  title: event.title,
  subject: event.subject,
  type: ScheduleEventType.values.byName(event.type.name),
  format: ScheduleEventFormat.values.byName(event.format.name),
  startsAt: event.startsAt,
  endsAt: event.endsAt,
  location: event.location,
  note: event.note,
  repeat: event.repeat,
  reminder: event.reminder,
  checklist: event.checklist,
  status: ScheduleEventStatus.values.byName(event.status.name),
);

CalendarEvent _toModel(ScheduleEvent event) => CalendarEvent(
  id: event.id,
  title: event.title,
  subject: event.subject,
  type: CalendarEventType.values.byName(event.type.name),
  format: CalendarEventFormat.values.byName(event.format.name),
  date: DateTime(event.startsAt.year, event.startsAt.month, event.startsAt.day),
  startTime: TimeOfDay.fromDateTime(event.startsAt),
  endTime: TimeOfDay.fromDateTime(event.endsAt),
  location: event.location,
  note: event.note,
  repeat: event.repeat,
  reminder: event.reminder,
  checklist: event.checklist,
  status: CalendarEventStatus.values.byName(event.status.name),
);
