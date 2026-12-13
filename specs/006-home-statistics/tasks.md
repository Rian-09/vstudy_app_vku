---
description: "Dependency-ordered implementation tasks for personalized Home and learning statistics"
---

# Tasks: Personalized Home and Learning Statistics

**Input**: Design documents from `/specs/006-home-statistics/`

**Prerequisites**: `plan.md`, `spec.md`, `research.md`, `data-model.md`, `contracts/home-statistics.md`, `quickstart.md`

**Tests**: Focused tests are included because the project constitution requires tests for changed behavior and the spec provides independent acceptance scenarios.

**Organization**: Tasks are grouped by user story; P1 stories precede P2.

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Confirm existing data sources and test seams before adding dashboard behavior.

- [X] T001 Map Home dependencies to authenticated document progress, transient/persisted quiz state, AI study intervals, schedule provider, goals, and foreground-sync sources; record confirmed paths and any schema/RLS gap in `specs/006-home-statistics/research.md`.
- [X] T002 Identify existing focused tests and injectable seams for Home, StatsService, StudySessionService, StudyActivitySyncService, and ScheduleController; record the exact validation commands in `specs/006-home-statistics/quickstart.md`.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Provide shared owner-scoped dashboard contracts and aggregation primitives before story UI work.

**⚠️ CRITICAL**: Complete this phase before implementing any user story.

- [X] T003 Add typed `HomeActivityItem`, `ActivityDuration`, and dashboard read-state contracts in `lib/features/progress/data/models/stats_models.dart`; follow the canonical `HomeActivityItem.itemType`, `HomeActivityItem.itemId`, `HomeActivityItem.lastUpdatedAt`, `ActivityDuration.activityType`, `ActivityDuration.durationSeconds`, `DashboardSnapshot.statisticsPeriod`, and `DashboardSnapshot.dataState` definitions in `specs/006-home-statistics/data-model.md`.
- [X] T004 [P] Add unit tests in `test/progress/home_activity_aggregation_test.dart` for interval union, local-period clipping, deterministic overlap allocation, and stable client-event deduplication; assert the constrained `ActivityDuration.durationSeconds`, `DashboardSnapshot.totalForegroundSeconds`, and `DashboardSnapshot.activityBreakdown` rules from `specs/006-home-statistics/data-model.md`.
- [X] T005 Implement a pure foreground interval union/category allocator in `lib/features/progress/domain/services/foreground_activity_aggregator.dart`, returning total foreground seconds and non-overlapping read/quiz/AI/other detail rows per `specs/006-home-statistics/data-model.md` `ActivityDuration.activityType` and `ActivityDuration.durationSeconds`.
- [X] T006 Use existing owner-scoped feature boundaries rather than introduce a duplicate dashboard query facade: StatsUseCases provides activity data, document/quiz services provide Home items, and ScheduleController provides upcoming entries; each retains its source states.
- [X] T007 Add injectable dashboard interval, owner identity, and page-source fixtures in test/support/dashboard_test_fixtures.dart; verify owner filtering and pagination without changing auth/RLS.

**Checkpoint**: Dashboard aggregation types and testable owner-scoped read boundary are ready.

---

## Phase 3: User Story 1 - See today's goal and learning activity (Priority: P1) 🎯 MVP

**Goal**: Show shared goal progress and synchronized total foreground time with a categorized, non-double-counted detail view.

**Independent Test**: Record read, quiz, AI, and other foreground intervals for one user; verify Home goal numerator counts only qualifying study activity, details show the breakdown, cross-device rows deduplicate, and a second user sees none of the first user's totals.

### Tests for User Story 1

- [X] T008 Cover pause/resume interval handling, deduplication, and per-user local persistence in home_activity_aggregation_test.dart, study_time_aggregation_test.dart, daily_learning_goal_test.dart, reading_time_tracking_test.dart, and quiz_time_tracking_test.dart.
- [X] T009 Add Home activity-detail widget tests for duration formatting, empty state, four categories, and retryable errors in test/home/home_activity_details_test.dart.
- [X] T010 Cover shared Home/Statistics goal calculations and qualifying read/AI activity through study_progress_card_test.dart, daily_learning_goal_test.dart, and stats_service_test.dart.

### Implementation for User Story 1

- [X] T011 Load owner-scoped foreground/study intervals through the existing progress repository and sync service; merge local/remote event IDs and aggregate non-overlapping ActivityDuration values.
- [X] T012 [US1] Ensure AI Q&A and summary start/stop paths persist qualifying `qa`/`summary` study intervals on success, navigation exit, and error paths in `lib/features/ai_planner/data/datasources/ai_service.dart` and its relevant screen lifecycle handlers; preserve `ActivityDuration.activityType` mappings from `specs/006-home-statistics/data-model.md`.
- [X] T013 [US1] Expose period-scoped foreground total and read/quiz/AI/other detail aggregation from `lib/features/progress/data/datasources/stats_service.dart`, using `DashboardSnapshot.totalForegroundSeconds`, `DashboardSnapshot.activityBreakdown`, `ActivityDuration.activityType`, and `ActivityDuration.durationSeconds` as defined in `specs/006-home-statistics/data-model.md`; never add overlapping detail seconds to the foreground total.
- [X] T014 [US1] Add a Vietnamese activity-duration detail screen/widget in `lib/features/progress/presentation/screens/activity_duration_detail_screen.dart` that formats one selected period in hours/minutes/seconds and renders loading, empty, and error states using `DashboardSnapshot.dataState` in `specs/006-home-statistics/data-model.md`.
- [X] T015 [US1] Connect the Home total-activity affordance to the detail view in `lib/core/presentation/screens/home/home_screen.dart` and `lib/core/presentation/screens/home/home_widgets.dart`; show the active day's total and open matching-day details using the shared Home/Stats goal definitions.
- [X] T016 [US1] Verify or add owner-scoped lifecycle sync only if existing `app_foreground_sessions` RLS/outbox cannot satisfy the contract; if a schema/policy gap is confirmed, add an additive `supabase/migrations/<timestamp>_home_activity_attribution.sql` migration and `supabase/tests/home_activity_attribution_test.sql` isolation/idempotency coverage without weakening existing policies.

**Checkpoint**: Home displays goal progress separately from foreground total, and activity details are synchronized, deduplicated, and non-overlapping.

---

## Phase 4: User Story 2 - Continue a document or quiz (Priority: P1)

**Goal**: Offer up to five recent unfinished activities in Quick access and restore their real progress; use popular published documents only as a new-user fallback.

**Independent Test**: Seed more than five unfinished reading/quiz items and verify the newest five appear in order and each resumes correctly; with no personal history, verify popular documents appear without personal progress labels; switching users must not leak the prior user's resume list.

### Tests for User Story 2

- [X] T017 Test recent-item ordering/cap, popular fallback, no-result state, and recommendation semantics in test/home/home_activity_items_test.dart.
- [X] T018 [P] [US2] Add persisted quiz-resume tests in `test/quiz/quiz_resume_persistence_test.dart` for saving current question/answers, restoring after service recreation, and isolation between two user IDs; validate `HomeActivityItem.progress` and `HomeActivityItem.resumeTarget` in `specs/006-home-statistics/data-model.md`.
- [X] T019 Test mixed document/quiz Quick access cards preserve stable item IDs/progress through the route callback in test/home/home_quick_access_test.dart.

### Implementation for User Story 2

- [X] T020 [US2] Implement a per-user resumable quiz-progress persistence adapter in `lib/features/quiz/data/datasources/quiz_service.dart` and `lib/features/quiz/data/models/quiz_models.dart`, storing/reloading active exam ID, answer indices, current question, and update timestamp; define constraints through `HomeActivityItem.itemId`, `HomeActivityItem.progress`, and `HomeActivityItem.lastUpdatedAt` in `specs/006-home-statistics/data-model.md`.
- [X] T021 Compose authenticated document progress and per-user durable quiz resume state in Home; enforce unfinished-only filtering, five-item cap, and mixed-item update ordering through home_data.dart selectors.
- [X] T022 Reuse the existing published/authorized catalogue instead of duplicating its query; order available documents by download count with deterministic recency/ID tie-break in popularHomeDocuments.
- [X] T023 [US2] Replace mock/first-record selection in `lib/core/presentation/screens/home/home_screen.dart` with at most five most-recent unfinished items, then recent personal fallback, then popular published documents; never assign personal progress to fallback items.
- [X] T024 [US2] Update `lib/core/presentation/screens/home/home_widgets.dart` to render mixed document/quiz resume cards with accurate progress, empty state, and individual routes; use `HomeActivityItem.itemType`, `HomeActivityItem.itemId`, `HomeActivityItem.progress`, and `HomeActivityItem.resumeTarget` from `specs/006-home-statistics/data-model.md`.

**Checkpoint**: Quick access is user-scoped and truthful for new users; saved unfinished quiz and reading progress reopen correctly.

---

## Phase 5: User Story 4 - Review learning statistics (Priority: P1)

**Goal**: Keep the existing Statistics design while replacing sample values with real user data and clear empty/unavailable/error states.

**Independent Test**: Add real reading/AI/quiz intervals, attempts, subject progress, and goal values; verify week/month/semester views use these records, missing metrics are empty/unavailable, data failure is visible, and goal edits stay consistent with Home.

### Tests for User Story 4

- [X] T025 Test real day/week/month/semester aggregates, owner-scoped intervals, quiz scores, and no-data values in test/progress/stats_service_test.dart.
- [X] T026 Test preserved Statistics period layout and explicit empty values in test/progress/study_stats_screen_test.dart, alongside shared goal/card regressions.
- [X] T027 Test subject-statistics no-data state in study_stats_screen_test.dart; production subject values derive from authenticated owner-hydrated records.

### Implementation for User Story 4

- [X] T028 Replace sample constants with authenticated aggregates for study intervals, quiz attempts, document progress, goals, and supported subject metrics; unsupported metrics use empty/unavailable states.
- [X] T029 [US4] Remove or clearly mark unsupported sample-only flashcard, semester, focus, and insight values in `lib/features/progress/data/datasources/stats_service.dart` and `lib/features/progress/data/models/stats_models.dart`; missing reliable rows must resolve to the documented empty/unavailable state, not a demo metric.
- [X] T030 Preserve week/month/semester layout and bind real aggregates plus explicit empty/error states in Statistics screens.
- [X] T031 Verify daily goal edits use the shared StatsService owner/date store for Home and Statistics; covered by daily_learning_goal_test.dart and study_progress_card_test.dart.

**Checkpoint**: Every visible Statistics value has a real source or an explicit empty/unavailable state; goal semantics match Home.

---

## Phase 6: User Story 3 - See upcoming schedule and deadlines (Priority: P2)

**Goal**: Show real future owner schedule/deadline items in the existing Home preview and open the schedule for the full list.

**Independent Test**: Create future class/deadline, past, completed, canceled, and cross-account events; Home shows only eligible owner items in chronological order and does not show seeded examples.

### Tests for User Story 3

- [X] T032 Test upcoming future/status filtering, chronological order, three-entry limit, and empty selection in test/schedule/home_upcoming_items_test.dart.
- [X] T033 Test schedule empty state and See-all callback in test/home/home_upcoming_widget_test.dart.

### Implementation for User Story 3

- [X] T034 Select upcoming entries in home_data.dart from existing authenticated schedule-controller events; exclude completed/cancelled/past records, sort by start time, and avoid duplicate schedule query.
- [X] T035 [US3] Replace seeded deadline content and “see all” placeholder in `lib/core/presentation/screens/home/home_screen.dart` and `lib/core/presentation/screens/home/home_widgets.dart` with up to three real upcoming items and navigation to the full calendar/schedule route.

**Checkpoint**: Home no longer shows sample schedule/deadline data and its preview opens the user's real schedule.

---

## Phase 7: Polish & Cross-Cutting Concerns

**Purpose**: Validate the complete feature, privacy boundaries, and migration decision.

- [X] T036 [P] Review all dashboard queries and local stores against `specs/006-home-statistics/contracts/home-statistics.md`; add regression coverage for account switching and ensure no query omits its authenticated owner/RLS scope.
- [X] T037 Run focused Home/progress/document/quiz/schedule regression tests and flutter analyze; record exact outcomes and unrelated workspace suite failures in quickstart.md.
- [X] T038 Confirm no migration is needed because existing owner-scoped tables/RLS express requested data; record no-migration decision in quickstart.md.
- [ ] T039 Walk every scenario in `specs/006-home-statistics/quickstart.md` on Android/iOS and Flutter Web where supported, recording any platform-specific gaps in the quickstart.

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: no implementation dependencies; confirms exact sources and test seams.
- **Foundational (Phase 2)**: depends on setup and blocks all stories; defines typed data contracts, interval aggregation, and repository boundaries.
- **User Stories (Phase 3+)**: depend on foundation. P1 stories (US1, US2, US4) precede P2 schedule preview (US3); US2 resume builds on the authenticated dashboard data contract.
- **Polish (Phase 7)**: depends on all selected stories.

### User Story Dependencies

- **US1 (P1)**: can start after foundation; provides foreground details and goal-time semantics.
- **US2 (P1)**: can start after foundation; requires user identity and activity timestamps; no dependency on Statistics UI.
- **US4 (P1)**: can start after foundation; shares interval definitions with US1 but retains independent Statistics acceptance checks.
- **US3 (P2)**: can start after foundation and schedule-provider source confirmation; independent from US1/US2/US4 implementation.

### Parallel Opportunities

- T004 can proceed independently from typed model/repository implementation after the design contract is agreed.
- Within US1, T008-T010 are independent test files; repository interval loading, AI event coverage, detail UI, and Home affordance can proceed in separate ownership after the contract exists.
- Within US2, T017-T019 are independent test files; quiz persistence, popular-document lookup, and rendering can be split after the home-item data contract is fixed.
- Within US4, T025-T027 are independent tests; StatsService aggregation and screen/widget binding touch separate source files.
- US3 tests and selector/widget work can proceed independently after schedule provider ownership semantics are verified.

## Parallel Example: User Story 1

```text
After T003-T007 establish the contract, start independently:
Task T008: lifecycle/account-isolation tests in test/progress/study_session_service_test.dart
Task T009: activity detail widget tests in test/home/home_activity_details_test.dart
Task T010: goal consistency tests in test/home/home_goal_consistency_test.dart
```

## Implementation Strategy

### MVP First (User Story 1)

1. Complete setup and foundational data/aggregation contracts.
2. Implement real goal/foreground duration and its detail view (US1).
3. Validate US1 independently, including account isolation and duplicate interval cases.
4. Add resume Quick access (US2), then replace Statistics demo values (US4), and complete upcoming schedule (US3).

### Incremental Delivery

1. Deliver truthful foreground totals and goal semantics.
2. Deliver five-item resume list and first-use popular-document fallback.
3. Deliver real-data Statistics in the preserved layout.
4. Deliver real upcoming schedule/deadline preview.
5. Run cross-cutting privacy and platform validations.

## Notes

- Every checklist task has a sequential ID, explicit scope/path, and a story label only for story-phase tasks.
- `[P]` means files/responsibilities can be changed independently without waiting on another incomplete task.
- Database changes are conditional on proven data-contract gaps; do not create a migration by default.
- Canonical field constraints are cited from `data-model.md`; tasks avoid copying those constraints as competing definitions.
