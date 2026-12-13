---
description: "Task list for study goals and time tracking"
---

# Tasks: Study Goals and Time Tracking

**Input**: Design documents from `specs/001-study-goals-time/`

**Prerequisites**: `plan.md`, `spec.md`, `research.md`, `data-model.md`,
`contracts/`, and `quickstart.md`

**Tests**: Focused tests are included because the project constitution requires
verification of new business rules and edge cases.

**Organization**: Tasks are grouped by user story after shared foundations.
The design uses the existing Flutter feature boundaries and Supabase schema.

## Phase 1: Setup

**Purpose**: No new project initialization or dependencies are required; the
Flutter app, Supabase migrations, and test harness already exist.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Establish secure persistence, offline retry behavior, and one
canonical aggregation path before implementing either user story.

- [X] T001 Create the forward-only Supabase migration for date-specific goals, stable learning-event identity, quiz interval linkage, and synchronized foreground sessions in `supabase/migrations/202611230007_study_goals_time_tracking.sql`; implement the constraints documented for `DailyLearningGoal.user_id`, `DailyLearningGoal.goal_date`, `DailyLearningGoal.goal_minutes`, `DailyLearningGoal.(user_id, goal_date)`, `StudyActivitySession.id`, `StudyActivitySession.client_event_id`, `StudyActivitySession.user_id`, `StudyActivitySession.activity_type`, `StudyActivitySession.quiz_attempt_id`, `StudyActivitySession.started_at`, `StudyActivitySession.ended_at`, `StudyActivitySession.duration_minutes`, `AppForegroundSession.id`, `AppForegroundSession.client_event_id`, `AppForegroundSession.user_id`, `AppForegroundSession.started_at`, `AppForegroundSession.ended_at`, and `AppForegroundSession.duration_seconds` in `data-model.md`; add owner-only RLS policies, same-owner quiz-attempt validation, and indexes without weakening existing policies.
- [X] T002 [P] Implement a user-scoped durable outbox, stable event-key generation, pending-sync state, and reconnect/auth-triggered retry in `lib/features/progress/data/datasources/study_activity_sync_service.dart`; persist locally before remote writes, retain failed items with visible errors, and make retries idempotent.
- [X] T003 [P] Add focused tests for local/remote duplicate reconciliation, cross-midnight splitting, sub-minute accumulation, and foreground exclusion in `test/progress/study_time_aggregation_test.dart`.
- [X] T004 Implement the shared date-based activity aggregation and local/remote identity reconciliation in `lib/features/progress/data/models/study_activity_interval.dart` and `lib/features/progress/data/datasources/stats_service.dart`; merge each event once, split bounded reading and quiz intervals across local midnights, exclude foreground intervals and `quiz_attempts.duration_seconds` from learning totals, and normalize sub-minute time once using `StudyActivitySession.started_at`, `StudyActivitySession.ended_at`, `StudyActivitySession.duration_minutes`, `StudyActivitySession.activity_type`, and `AppForegroundSession` fields as defined in `data-model.md`.

**Checkpoint**: Secure schema, retryable offline writes, and the shared
aggregation path are ready for story work.

---

## Phase 3: User Story 1 - Set and reuse a daily goal (Priority: P1) 🎯 MVP

**Goal**: Configure a goal per local date and show the same goal and progress
on Statistics and Home.

**Independent Test**: Save different goals for two dates, verify each date
loads its own goal, navigate between Statistics and Home to confirm matching
goal/progress values, then sign out and back in to verify account persistence.

### Tests for User Story 1

- [X] T005 [P] [US1] Add tests for per-date goal persistence, account isolation, and shared Home/Statistics values in `test/progress/daily_learning_goal_test.dart`; cover unset goals and save/load failures.

### Implementation for User Story 1

- [X] T006 [US1] Implement date-specific goal read/upsert and validation through the existing progress repository/domain layers in `lib/features/progress/data/datasources/stats_service.dart`, `lib/features/progress/data/repositories/stats_repository_impl.dart`, `lib/features/progress/domain/repositories/stats_repository.dart`, and `lib/features/progress/domain/usecases/stats_usecases.dart`; implement `DailyLearningGoal.user_id`, `DailyLearningGoal.goal_date`, and `DailyLearningGoal.goal_minutes` exactly as defined in `data-model.md`, using the outbox for offline writes.
- [X] T007 [US1] Add selected-date goal editing, pending-sync and explicit error states in `lib/features/progress/presentation/screens/goals_streak_screen.dart`; use the shared progress service and the field rules for `DailyLearningGoal.goal_date` and `DailyLearningGoal.goal_minutes` in `data-model.md`.
- [X] T008 [US1] Update `lib/core/presentation/screens/home/home_screen.dart` and `lib/features/progress/presentation/screens/study_stats_screen.dart` to read the same date-specific goal and qualifying total from the shared service, show an unset goal without false completion, and display visible loading/error/pending-sync states.

**Checkpoint**: A learner can save a goal for a chosen date and see consistent
goal/progress values in both screens.

---

## Phase 4: User Story 2 - Count reading and quiz time (Priority: P1)

**Goal**: Record only active document-reading and quiz time once, excluding
background time and keeping general foreground time separate.

**Independent Test**: Complete one reading session and one quiz attempt, retry
sync and refresh remote data, and verify each contributes once; also verify
midnight splitting, background exclusion, offline retry, and account isolation.

### Tests for User Story 2

- [X] T009 [P] [US2] Add tests for reading-session closure and offline retry in `test/documents/reading_time_tracking_test.dart`; verify pause/background intervals are not counted and retries do not create a second event.
- [X] T010 [P] [US2] Add tests for quiz attempt duration, lifecycle interruption, and idempotent persistence in `test/quiz/quiz_time_tracking_test.dart`; verify `QuizAttempt.id`, `QuizAttempt.started_at`, `QuizAttempt.completed_at`, and `QuizAttempt.duration_seconds` per `data-model.md`.

### Implementation for User Story 2

- [X] T011 [US2] Record bounded document-reading intervals and enqueue stable upserts through `lib/features/documents/data/repositories/progress_repository.dart` and `lib/features/documents/presentation/screens/document_viewer_screen.dart`; implement `StudyActivitySession.client_event_id`, `StudyActivitySession.user_id`, `StudyActivitySession.activity_type`, `StudyActivitySession.quiz_attempt_id`, `StudyActivitySession.started_at`, `StudyActivitySession.ended_at`, and `StudyActivitySession.duration_minutes` per `data-model.md`, using a null quiz-attempt link for reading.
- [X] T012 [US2] Persist quiz attempts with a stable client-generated UUID and enqueue the attempt result before its bounded active intervals from `lib/features/quiz/data/datasources/quiz_service.dart`; implement `QuizAttempt.id`, `QuizAttempt.owner_id`, `QuizAttempt.started_at`, `QuizAttempt.completed_at`, and `QuizAttempt.duration_seconds` per `data-model.md`, link each `StudyActivitySession.quiz_attempt_id`, use `StudyActivitySession.activity_type='quiz'`, preserve existing answer persistence and error visibility, and never add attempt duration separately from its interval rows.
- [X] T013 [US2] Synchronize general foreground intervals separately through `lib/features/progress/data/datasources/study_session_service.dart` and `lib/features/progress/data/datasources/study_activity_sync_service.dart`; implement `AppForegroundSession.client_event_id`, `AppForegroundSession.user_id`, `AppForegroundSession.started_at`, `AppForegroundSession.ended_at`, and `AppForegroundSession.duration_seconds` per `data-model.md`, without adding them to learning-goal totals.
- [X] T014 [US2] Wire reading and quiz active intervals plus foreground records to the canonical aggregation and expose pending synchronization status through `lib/features/progress/data/datasources/stats_service.dart` and `lib/features/progress/presentation/providers/stats_providers.dart`; ensure local/remote copies merge by stable identity, only bounded `study_sessions` rows with `read` or `quiz` activity count toward learning time, and `quiz_attempts.duration_seconds` is not counted again.

**Checkpoint**: Reading and quiz time count once, foreground time stays
separate, and failed writes synchronize without data loss.

---

## Phase 5: Polish & Cross-Cutting Concerns

**Purpose**: Verify the full flow, security boundaries, and migration behavior.

- [X] T015 Review the new schema, unique constraints, indexes, and owner-only RLS in `supabase/migrations/202611230007_study_goals_time_tracking.sql`; statically verify reads and writes cannot cross authenticated users and upsert conflicts resolve on the documented event keys.
- [ ] T016 Run the validation scenarios in `specs/001-study-goals-time/quickstart.md`, then run `flutter test test/progress test/documents test/quiz` and `flutter analyze`; fix only failures introduced by this feature and record any environment limitation in the implementation report.

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No project initialization is needed.
- **Foundational (Phase 2)**: T001 and T002 may proceed in parallel; run T003
  before T004. T004 depends on the event identity/schema contract from T001
  and the outbox from T002. Complete Phase 2 before either user story.
- **User Stories (Phase 3+)**: Both stories depend on Phase 2. US1 is the MVP;
  US2 can then proceed, or the two story phases can be staffed in parallel
  after foundations because they touch separate UI/integration files.
- **Polish (Phase 5)**: Depends on both stories being implemented.

### User Story Dependencies

- **US1 (P1)**: Depends on T001-T004; can be validated independently using
  existing or seeded reading/quiz events.
- **US2 (P1)**: Depends on T001-T004; its tests can run against the shared
  aggregation contract without depending on US1 UI work.

### Within Each User Story

- Write and run the focused tests before implementing their behavior.
- Persistence/service changes precede UI integration.
- Reading, quiz, and foreground integrations can proceed in parallel after
  their tests and foundational outbox are ready.

### Parallel Opportunities

- T002 can run alongside T001 because the outbox implementation is in a
  separate Dart file; T004 waits for both and T003.
- T005 can run alongside US2 test authoring after Phase 2.
- T009 and T010 are separate test files and can be authored in parallel.
- After tests are ready, T011, T012, and T013 modify separate integration files
  and can proceed in parallel; T014 integrates the results afterward.

## Parallel Example: User Story 2

```text
Task: T009 reading lifecycle/offline tests in test/documents/reading_time_tracking_test.dart
Task: T010 quiz duration/idempotency tests in test/quiz/quiz_time_tracking_test.dart
```

After those tests are ready, implement reading, quiz, and foreground
integrations in parallel; then perform T014 aggregation wiring.

## Implementation Strategy

### MVP First (User Story 1)

1. Complete T001-T004 shared foundations.
2. Complete T005-T008.
3. Validate date-specific goal persistence and identical Home/Statistics
   progress before starting the activity-writing integrations.

### Incremental Delivery

1. Foundations: secure schema, offline outbox, and non-duplicating aggregation.
2. US1: per-date goals and shared display as the first independently testable
   delivery.
3. US2: reading/quiz tracking and separate synchronized foreground metric.
4. Polish: verify RLS, midnight, retry, and targeted Flutter checks.

## Notes

- `[P]` marks tasks that can proceed in parallel without editing the same file.
- `[US1]` and `[US2]` map to the priority user stories in `spec.md`.
- Data field constraints are cited at implementing tasks from their canonical
  definitions in `data-model.md`.
- No new dependency or public HTTP API is introduced.

## Phase 6: Convergence

**Purpose**: Close verification, scalability, and scope gaps found by comparing
the current implementation with the approved specification and plan.

- [X] T017 Add tests for per-date goal persistence, account isolation, unset goals, and shared Home/Statistics values, including local-save and remote-load failures, completing T005 per US1/AC1-AC3 (missing).
- [X] T018 Add document-reading lifecycle and offline-outbox tests for close/pause behavior, retry idempotency, and background exclusion, completing T009 per FR-004, FR-005, and FR-009 (missing).
- [X] T019 Add quiz tracking tests for active duration, lifecycle interruption, stable attempt identity, and duplicate-free retries, completing T010 per FR-003, FR-004, and FR-005 (missing).
- [X] T020 Cache and reuse a date-to-minutes aggregation snapshot across daily, weekly, monthly, and streak reads; invalidate it when local or remote activity data changes and verify one aggregation pass per refresh per the plan Performance Goals (partial).
- [X] T021 Paginate Supabase hydration of daily goals, study intervals, and foreground sessions so all account history is included beyond server response limits; verify totals and per-date goals across page boundaries per FR-001, FR-002, FR-007, and SC-001 (partial).
- [ ] T022 Run the Supabase-backed quickstart scenarios, including migration/RLS isolation, online/offline retry, cross-midnight totals, and duplicate reconciliation, and record results when a configured backend and test accounts are available per T016 and SC-004 (partial).
- [X] T023 Review the Home quiz-card action and remove its dependency on daily-goal configuration unless that prerequisite is an explicitly approved product behavior; preserve a goal-independent quiz action per Constitution III (unrequested).
