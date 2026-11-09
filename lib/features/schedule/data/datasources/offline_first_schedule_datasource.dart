import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

import '../../../../core/database/app_database.dart';
import '../../domain/entities/schedule_conflict_resolver.dart';
import '../../domain/entities/schedule_event.dart';
import 'schedule_datasource.dart';
import 'schedule_local_datasource.dart';

class OfflineFirstScheduleDataSource implements ScheduleDataSource {
  OfflineFirstScheduleDataSource({
    required ScheduleLocalDataSource localDataSource,
    required SupabaseScheduleDataSource remoteDataSource,
    required this.connectivity,
    required this.onNetworkStatusChanged,
    required this.onSyncErrorChanged,
  }) : _local = localDataSource,
       _remote = remoteDataSource;

  final ScheduleLocalDataSource _local;
  final SupabaseScheduleDataSource _remote;
  final Connectivity connectivity;
  final void Function(bool isOnline) onNetworkStatusChanged;
  final void Function(String? message) onSyncErrorChanged;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  Timer? _retryTimer;
  bool _isSyncing = false;
  bool _syncAgain = false;

  void start() {
    _connectivitySubscription = connectivity.onConnectivityChanged.listen((
      results,
    ) {
      final isOnline = results.any(
        (result) => result != ConnectivityResult.none,
      );
      onNetworkStatusChanged(isOnline);
      if (isOnline) unawaited(syncPending());
    }, onError: (Object error) => onSyncErrorChanged(error.toString()));
    unawaited(syncPending());
  }

  void dispose() {
    _retryTimer?.cancel();
    _connectivitySubscription?.cancel();
  }

  @override
  Future<List<ScheduleEvent>> getEvents() async {
    await syncPending();
    return _local.getEvents(_remote.ownerId);
  }

  @override
  Future<ScheduleEvent?> getEventById(String id) =>
      _local.getEventById(_remote.ownerId, id);

  @override
  Future<void> addEvent(ScheduleEvent event) async {
    await _local.savePendingEvent(_remote.ownerId, event);
    await syncPending();
  }

  @override
  Future<void> updateEvent(ScheduleEvent event) async {
    await _local.savePendingEvent(_remote.ownerId, event);
    await syncPending();
  }

  @override
  Future<void> deleteEvent(String id) async {
    await _local.deletePendingEvent(_remote.ownerId, id);
    await syncPending();
  }

  @override
  Future<void> updateStatus(String id, ScheduleEventStatus status) async {
    final ownerId = _remote.ownerId;
    final event = await _local.getEventById(ownerId, id);
    if (event == null) return;
    await _local.savePendingEvent(ownerId, event.copyWith(status: status));
    await syncPending();
  }

  Future<void> syncPending() async {
    if (_isSyncing) {
      _syncAgain = true;
      return;
    }

    _isSyncing = true;
    try {
      final ownerId = _remote.ownerId;
      if (!await _hasNetwork()) return;

      try {
        await _mergeRemoteEvents(ownerId);
      } on Exception catch (error) {
        onSyncErrorChanged(error.toString());
        _scheduleRetry(const Duration(seconds: 2));
        return;
      }

      final operations = await _local.getDueOperations(ownerId);
      var hasFailure = false;
      for (final operation in operations) {
        try {
          await _applyOperation(ownerId, operation);
        } on Exception catch (error) {
          hasFailure = true;
          await _local.recordFailure(operation, error);
          onSyncErrorChanged(error.toString());
          _scheduleRetry(
            Duration(seconds: 1 << (operation.attempts + 1).clamp(1, 8)),
          );
        }
      }

      if (!hasFailure &&
          (operations.isEmpty ||
              (await _local.getDueOperations(ownerId)).isEmpty)) {
        onSyncErrorChanged(null);
      }
    } on Exception catch (error) {
      onSyncErrorChanged(error.toString());
    } finally {
      _isSyncing = false;
      if (_syncAgain) {
        _syncAgain = false;
        unawaited(syncPending());
      }
    }
  }

  Future<bool> _hasNetwork() async {
    final results = await connectivity.checkConnectivity();
    final isOnline = results.any((result) => result != ConnectivityResult.none);
    onNetworkStatusChanged(isOnline);
    return isOnline;
  }

  Future<void> _mergeRemoteEvents(String ownerId) async {
    final remoteEvents = await _remote.getEvents();
    final remoteIds = remoteEvents.map((event) => event.id).toSet();

    for (final remoteEvent in remoteEvents) {
      final operation = await _local.getOperation(ownerId, remoteEvent.id);
      final localEvent = await _local.getEventById(ownerId, remoteEvent.id);
      final localUpdatedAt = operation?.updatedAt ?? localEvent?.updatedAt;

      if (localUpdatedAt != null &&
          localScheduleChangeWins(
            localUpdatedAt: localUpdatedAt,
            remoteUpdatedAt: remoteEvent.updatedAt,
          )) {
        continue;
      }
      await _local.saveRemoteEvent(ownerId, remoteEvent);
    }

    await _local.removeEventsMissingFromRemote(ownerId, remoteIds);
  }

  Future<void> _applyOperation(
    String ownerId,
    PendingSyncOperation operation,
  ) async {
    final remoteEvent = await _remote.getEventById(operation.entityId);

    if (operation.operation == 'delete') {
      if (remoteEvent != null &&
          !localScheduleChangeWins(
            localUpdatedAt: operation.updatedAt,
            remoteUpdatedAt: remoteEvent.updatedAt,
          )) {
        await _local.saveRemoteEvent(ownerId, remoteEvent);
      } else {
        await _remote.deleteEvent(operation.entityId);
        await _local.removeOperation(operation.id);
      }
      return;
    }

    if (operation.operation != 'upsert' || operation.payloadJson == null) {
      throw const FormatException('Thao tác đồng bộ lịch không hợp lệ.');
    }

    final localEvent = _local.decodeEventPayload(operation.payloadJson!);
    if (remoteEvent != null &&
        !localScheduleChangeWins(
          localUpdatedAt: operation.updatedAt,
          remoteUpdatedAt: remoteEvent.updatedAt,
        )) {
      await _local.saveRemoteEvent(ownerId, remoteEvent);
      return;
    }

    await _remote.addEvent(localEvent);
    final savedEvent = await _remote.getEventById(operation.entityId);
    await _local.saveRemoteEvent(ownerId, savedEvent ?? localEvent);
  }

  void _scheduleRetry(Duration delay) {
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () => unawaited(syncPending()));
  }
}
