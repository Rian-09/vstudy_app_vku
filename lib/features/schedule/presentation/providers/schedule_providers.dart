import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';

import '../../../auth/presentation/providers/auth_providers.dart';

import '../../../ai_planner/data/datasources/mlkit_ocr_datasource.dart';
import '../../../ai_planner/domain/entities/ocr_schedule_draft.dart';
import '../../../ai_planner/domain/services/ocr_schedule_parser.dart';
import '../../data/datasources/calendar_service.dart';
import '../../data/datasources/ai_timetable_scanner.dart';
import '../../data/datasources/schedule_datasource.dart';
import '../../data/datasources/reminder_service.dart';
import '../../data/datasources/widget_updater.dart';
import '../../data/datasources/google_gmail_data_source.dart';
import '../../data/repositories/google_calendar_sync_service.dart';
import '../../data/repositories/shared_preferences_schedule_occurrence_override_repository.dart';
import '../../data/models/calendar_event.dart';
import '../../data/datasources/offline_schedule_datasource.dart';
import '../../data/local/schedule_database.dart';
import '../../data/repositories/schedule_repository_impl.dart';
import '../../domain/entities/schedule_event.dart';
import '../../domain/repositories/schedule_repository.dart';
import '../../domain/usecases/schedule_usecases.dart';
import '../../domain/usecases/filter_schedule_events_usecase.dart';

final scheduleRepositoryProvider = Provider<ScheduleRepository>((ref) {
  const url = String.fromEnvironment('SUPABASE_URL');
  const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  if (url.isEmpty || anonKey.isEmpty) {
    return ScheduleRepositoryImpl(
      LocalScheduleDataSource(CalendarService.instance),
    );
  }
  if (kIsWeb) {
    return ScheduleRepositoryImpl(
      SupabaseScheduleDataSource(Supabase.instance.client),
    );
  }
  final userId = ref.watch(currentUserProvider)?.id;
  if (userId == null) {
    return ScheduleRepositoryImpl(
      LocalScheduleDataSource(CalendarService.instance),
    );
  }
  final dataSource = OfflineScheduleDataSource(
    database: ScheduleDatabase.forUser(userId),
    client: Supabase.instance.client,
  )..startAutoSync();
  ref.onDispose(dataSource.dispose);
  return ScheduleRepositoryImpl(dataSource);
});

final timetableImportControllerProvider =
    StateNotifierProvider<
      TimetableImportController,
      AsyncValue<ImportSession?>
    >((ref) {
      const url = String.fromEnvironment('SUPABASE_URL');
      const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
      final scanner = url.isNotEmpty && anonKey.isNotEmpty
          ? AiGatewayTimetableScanner(Supabase.instance.client)
          : null;
      final controller = TimetableImportController(aiScanner: scanner);
      ref.onDispose(controller.dispose);
      return controller;
    });

typedef TimetableImagePicker = Future<XFile?> Function(ImageSource source);

class TimetableImportController
    extends StateNotifier<AsyncValue<ImportSession?>> {
  TimetableImportController({
    TimetableImagePicker? pickImage,
    MlKitOcrDataSource? ocr,
    this._aiScanner,
    this.parser = const OcrScheduleParser(),
  }) : _pickImage = pickImage ?? _defaultPick,
       _ocr = ocr ?? MlKitOcrDataSource(),
       super(const AsyncData(null));

  final TimetableImagePicker _pickImage;
  final MlKitOcrDataSource _ocr;
  final TimetableAiScanner? _aiScanner;
  final OcrScheduleParser parser;

  static Future<XFile?> _defaultPick(ImageSource source) =>
      ImagePicker().pickImage(source: source, imageQuality: 95);

  Future<ImportSession?> start(ImageSource source) async {
    state = const AsyncLoading();
    ImportSession? session;
    try {
      final image = await _pickImage(source);
      if (image == null) {
        session = const ImportSession(
          sourceImage: '',
          status: TimetableImportStatus.cancelled,
        );
        state = AsyncData(session);
        return session;
      }
      final extension = image.name.split('.').last.toLowerCase();
      if (!const {'jpg', 'jpeg', 'png'}.contains(extension)) {
        session = ImportSession(
          sourceImage: image.path,
          status: TimetableImportStatus.failed,
          diagnostics: const ['Chỉ hỗ trợ ảnh JPG, JPEG hoặc PNG.'],
        );
        state = AsyncData(session);
        return session;
      }
      session = ImportSession(
        sourceImage: image.path,
        status: TimetableImportStatus.recognizing,
      );
      state = AsyncData(session);
      final aiScanner = _aiScanner;
      final blocks = aiScanner == null
          ? await _ocr.recognizeBlocks(image.path)
          : const <RecognizedTimetableBlock>[];
      final result = aiScanner == null
          ? parser.parseWeekly(blocks)
          : WeeklyOcrParseResult(
              draft: await aiScanner.scan(image.path),
              diagnostics: const [],
            );
      final status = result.draft.entries.isEmpty
          ? TimetableImportStatus.failed
          : TimetableImportStatus.reviewing;
      session = session.copyWith(
        status: status,
        recognizedBlocks: blocks,
        draft: result.draft,
        diagnostics: result.diagnostics,
      );
      state = AsyncData(session);
      return session;
    } on UnsupportedError catch (error) {
      session = ImportSession(
        sourceImage: session?.sourceImage ?? '',
        status: TimetableImportStatus.failed,
        diagnostics: [
          error.message ?? 'Quét thời khóa biểu chưa hỗ trợ trên thiết bị này.',
        ],
      );
      state = AsyncData(session);
      return session;
    } catch (error) {
      session = ImportSession(
        sourceImage: session?.sourceImage ?? '',
        status: TimetableImportStatus.failed,
        diagnostics: [
          'Không thể mở hoặc đọc ảnh thời khóa biểu: $error',
          'Hãy thử chọn ảnh JPG/PNG khác hoặc nhập lịch thủ công.',
        ],
      );
      state = AsyncData(session);
      return session;
    } finally {
      await _ocr.dispose();
    }
  }
}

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
final confirmTimetableScheduleUseCaseProvider = Provider(
  (ref) =>
      ConfirmTimetableScheduleUseCase(ref.watch(scheduleRepositoryProvider)),
);
final filterScheduleEventsUseCaseProvider = Provider(
  (ref) => const FilterScheduleEventsUseCase(),
);

final scheduleControllerProvider =
    StateNotifierProvider<ScheduleController, AsyncValue<List<CalendarEvent>>>((
      ref,
    ) {
      final controller = ScheduleController(
        getEvents: ref.watch(getScheduleEventsUseCaseProvider),
        addEvent: ref.watch(addScheduleEventUseCaseProvider),
        updateEvent: ref.watch(updateScheduleEventUseCaseProvider),
        deleteEvent: ref.watch(deleteScheduleEventUseCaseProvider),
        reminderService: ReminderService.instance,
        widgetUpdater: const WidgetUpdater(),
        updateStatus: ref.watch(updateScheduleStatusUseCaseProvider),
        filterEvents: ref.watch(filterScheduleEventsUseCaseProvider),
        syncCalendar: () async {
          final google = GoogleGmailDataSource();
          if (!await google.restoreConnection()) return;
          await GoogleCalendarSyncService(
            google: google,
            schedules: ref.read(scheduleRepositoryProvider),
            overrides: SharedPreferencesScheduleOccurrenceOverrideRepository(
              ref.read(currentUserProvider)?.id ?? 'guest',
            ),
            client: Supabase.instance.client,
          ).sync();
        },
      );
      controller.load();
      return controller;
    });

class ScheduleController
    extends StateNotifier<AsyncValue<List<CalendarEvent>>> {
  ScheduleController({
    required this._getEvents,
    required this._addEvent,
    required this._updateEvent,
    required this._deleteEvent,
    required this._reminderService,
    required this._widgetUpdater,
    required this._updateStatus,
    required this._filterEvents,
    required this._syncCalendar,
  }) : super(const AsyncLoading());

  final GetScheduleEventsUseCase _getEvents;
  final AddScheduleEventUseCase _addEvent;
  final UpdateScheduleEventUseCase _updateEvent;
  final DeleteScheduleEventUseCase _deleteEvent;
  final ReminderService _reminderService;
  final WidgetUpdater _widgetUpdater;
  final UpdateScheduleStatusUseCase _updateStatus;
  final FilterScheduleEventsUseCase _filterEvents;
  final Future<void> Function() _syncCalendar;

  Future<void> load() async {
    state = const AsyncLoading();
    try {
      final events = await _getEvents();
      state = AsyncData(_sortedModels(events));
      await _widgetUpdater.update(events);
      // Restore pending reminders for existing calendar items after app start.
      // The Android boot receiver also restores alarms after a device reboot.
      if (await _reminderService.notificationConsent == true) {
        for (final event in events) {
          if (event.status == ScheduleEventStatus.done ||
              event.status == ScheduleEventStatus.cancelled) {
            continue;
          }
          await _reminderService.scheduleFor(event);
        }
      }
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
    }
  }

  Future<bool> add(CalendarEvent event) async {
    final success = await _mutate(() => _addEvent(_toEntity(event).copyWith(updatedAt: DateTime.now().toUtc())));
    if (success) unawaited(_syncCalendar().catchError((_) {}));
    if (success) await _reminderService.scheduleFor(_toEntity(event));
    return success;
  }

  Future<bool> update(CalendarEvent event) async {
    final success = await _mutate(() => _updateEvent(_toEntity(event).copyWith(updatedAt: DateTime.now().toUtc())));
    if (success) unawaited(_syncCalendar().catchError((_) {}));
    if (success) await _reminderService.scheduleFor(_toEntity(event));
    return success;
  }

  Future<bool> delete(String id) async {
    final success = await _mutate(() => _deleteEvent(id));
    if (success) unawaited(_syncCalendar().catchError((_) {}));
    if (success) await _reminderService.cancelFor(id);
    return success;
  }

  Future<bool> updateStatus(String id, ScheduleEventStatus status) async {
    try {
      await _updateStatus(id, status);
      final events = await _getEvents();
      state = AsyncData(_sortedModels(events));
      await _widgetUpdater.update(events);
      unawaited(_syncCalendar().catchError((_) {}));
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
      _filterEvents(
        events,
        const ScheduleEventFilter(),
      ).map(_toModel).toList(growable: false);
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
