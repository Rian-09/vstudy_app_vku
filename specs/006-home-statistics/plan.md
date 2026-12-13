# Implementation Plan: Personalized Home and Learning Statistics

**Branch**: `006-home-statistics` | **Date**: 2026-12-11 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/006-home-statistics/spec.md`

## Summary

Replace Home and Statistics demo values with the signed-in user's real learning, foreground-usage, and schedule data while preserving the existing visual layout. Home will show up to five most recently updated unfinished reading/quiz items in Quick access, use popular published documents for a first-use fallback, show goal progress, and expose total foreground time with a non-overlapping activity breakdown. Statistics will retain its current week/month/semester layout but use real available data and explicit empty/error states. Reading, quiz, and AI Q&A/summary count toward learning goals; other foreground use does not. Foreground sessions synchronize by authenticated user through the existing Supabase queue.

## Technical Context

**Language/Version**: Dart / Flutter (existing user application)

**Primary Dependencies**: Riverpod, Supabase Flutter, SharedPreferences, existing document/quiz/schedule/progress services

**Storage**: Supabase PostgreSQL (`study_sessions`, `app_foreground_sessions`, `daily_learning_goals`, `quiz_attempts`, `document_progress`, schedule/deadline tables); local-first per-user outbox in SharedPreferences

**Testing**: Flutter unit and widget tests; focused sync/aggregation tests; `flutter analyze`; Supabase SQL/RLS validation if schema changes are required

**Target Platform**: Android, iOS, and Flutter Web

**Project Type**: Existing Flutter application with Supabase backend

**Performance Goals**: Home initial data should be paginated/aggregate-oriented and render without waiting on unrelated statistics; cap Quick access at five; avoid full activity-history queries when a bounded period is requested.

**Constraints**: All remote records scoped to `auth.uid()`; preserve current Statistics layout; Vietnamese empty/error states; exclude background time; do not double-count overlapping foreground categories; no fabricated analytics; maintain offline outbox and account isolation.

**Scale/Scope**: Existing Home and Statistics/Goals views, current schedule and document/quiz/AI activity services, and one activity breakdown interaction; no new client application.

## Constitution Check

*GATE: must pass before research and re-check after design.*

| Principle | Gate | Plan response |
|---|---|---|
| Preserve existing product boundaries | PASS | Implement user flows in `lib/`; reuse existing Supabase services. No React admin changes are needed. |
| Supabase data is user-scoped | PASS | Use the authenticated session, owner-filtered queries/RLS, user-keyed local persistence, and existing idempotent outbox. |
| Observable behavior | PASS | Preserve layout and explicitly define popular fallback, five-item ordering, drill-down, and empty/error states in the spec. |
| Learning metrics are defined and non-duplicated | PASS | Learning goal counts read/quiz/AI activity; foreground total is elapsed time, and breakdown allocation must not add overlapping seconds twice. |
| Protect student content | PASS | Home uses published/catalog documents only; no other user's private documents or activities are exposed. |
| Verify changed behavior | PASS | Focused aggregation, lifecycle, account-switch, Home and Statistics widget tests plus analysis; review any RLS/migration change. |

No constitution violations identified. Post-design gates remain PASS; the plan avoids new services and keeps the existing Flutter/Supabase boundary.

## Project Structure

### Documentation (this feature)

```text
specs/006-home-statistics/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
└── contracts/
    └── home-statistics.md
```

### Source Code (repository root)

```text
lib/core/presentation/screens/home/
├── home_screen.dart
├── home_data.dart
└── home_widgets.dart
lib/features/progress/
├── data/datasources/stats_service.dart
├── data/datasources/study_session_service.dart
├── data/datasources/study_activity_sync_service.dart
├── data/models/
├── domain/
├── presentation/screens/
└── presentation/widgets/
lib/features/documents/data/
lib/features/quiz/data/
lib/features/ai_planner/data/
lib/features/schedule/
test/home/
test/progress/
test/documents/
test/quiz/
test/ai_planner/
test/schedule/
supabase/migrations/  # only if an additive schema/RLS change is justified
supabase/tests/       # only if a database contract changes
```

**Structure Decision**: Extend the existing Flutter Home, progress, and activity services. Keep remote access in the existing data layer and presentation state in existing widgets/providers; do not create a parallel dashboard data store. Any needed database extension must be additive, owner-scoped, and tested independently.

## Design Approach

1. Define an owner-scoped dashboard snapshot for bounded real data: goal/progress, current and recent reading/quiz context, popular published-document fallback, next schedule/deadline entries, and activity totals.
2. Extend current foreground tracking and local-first synchronization only where necessary to attribute foreground intervals to read, quiz, AI, or other use. Deduplicate by client event ID and authenticated user; on account switch clear prior account's in-memory state before loading the next account.
3. Calculate foreground total from the union of foreground intervals, clipping to the requested local date/week/month and excluding paused/background intervals. Allocate overlapping seconds to at most one activity category; retain unclassified foreground as “Hoạt động khác.” Study-goal duration remains based on qualifying study intervals, not foreground total.
4. Build Quick access from unfinished items first, capped to five and sorted by latest update. For new users, show the most popular published documents by `download_count`; never label that fallback as personal progress. If there are no eligible published documents, show the designed empty state.
5. Replace hard-coded values in existing Statistics sections with real values already represented by user-scoped services. Preserve current tabs/cards/charts; show empty or unavailable states when a metric has no reliable backing data, and make activity total open the detailed duration breakdown.
6. Derive upcoming entries from the authenticated user's schedule/deadline source, exclude completed/past items, sort by start/due time, and keep the existing three-item preview with route to the full schedule.

## Data Access and Migration Decision

The current repository already has local-first per-user foreground records, an `app_foreground_sessions` table with owner RLS, and activity intervals for `read`, `summary`, `qa`, and `quiz`. The existing dashboard and Statistics code still contains sample metrics and currently only exposes one in-progress document/quiz shortcut. First implementation should reuse these tables and inspect current RLS before proposing a migration. Add a migration only if source inspection proves category attribution, user isolation, or required aggregation cannot be represented with existing columns and policies. Never broaden reads to make Home load.

## Risks and Mitigations

- **Foreground and study intervals overlap**: calculate elapsed foreground union independently; allocate breakdown with tested clipping/precedence so total is not the sum of overlapping counters.
- **Quiz progress is currently transient**: inspect whether a durable per-user in-progress quiz state exists before promising cross-session resume. If not, plan an owner-scoped resumable quiz-progress record; do not treat a completed attempt as unfinished.
- **AI activity event coverage**: verify both `qa` and `summary` sessions are recorded on all success/exit paths; handle failures and interrupted sessions without fabricating durations.
- **Mock-backed legacy Statistics cards**: show unavailable/empty instead of retaining plausible-looking demo numbers.
- **Schedule backend divergence**: confirm the schedule provider's canonical Supabase/local persistence source and use it rather than `CalendarService` sample events.
- **Large histories / pagination**: query only selected date ranges and deduplicate local pending events with remote rows by stable client event ID.

## Implementation Sequence

1. Map current event producers, sync/RLS, document progress, quiz resumability, AI intervals, and schedule/deadline owner scope.
2. Add unit tests for interval union, category allocation, local date boundaries, pending/remote dedupe, empty datasets, and account switching.
3. Implement data aggregation and bounded queries, then Home snapshot and drill-down.
4. Replace Home mock/fallback/quick-access logic and connect real navigation for up to five items.
5. Replace Statistics sample metrics while preserving layout and goal consistency; connect activity breakdown and empty/error states.
6. Verify focused widget/unit tests, `flutter analyze`, and existing goal, reading-time, quiz-time, AI-time, schedule, and sync regressions. Review any migration/RLS changes before local SQL validation.

## Complexity Tracking

No constitution violations. No new project boundary or client is introduced.
