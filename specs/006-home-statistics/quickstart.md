# Quickstart: Home and Statistics

## Preconditions

- Run with an authenticated test user whose goals, reading progress, quiz history, AI activity, and schedule can be varied independently.
- Prepare a second account to verify dashboard data isolation and account switching.
- Ensure test catalog has at least one published document with popularity counts; also test no-catalog-data behavior.
- If implementation adds a migration, apply it only to a disposable local Supabase stack and run its SQL/RLS tests before any remote release.

## Validation scenarios

1. New account, no personal history: Home shows popular published documents in Quick access without personal progress; no document is marked read. Empty catalog shows the empty state.
2. More than five unfinished documents/quizzes: Quick access shows exactly the five most recently updated in mixed order and opens each matching viewer/player with progress restored.
3. No unfinished items but personal history: show the latest personal document/quiz according to the documented recent ordering; do not show catalogue content as personal history.
4. Record reading, quiz, AI Q&A, and AI summary time: daily learning goal and Statistics include these qualifying activities consistently.
5. Keep the app foreground while idle and while reading/quiz/AI sessions occur: foreground total counts elapsed time once; detail breakdown allocates time to reading, quiz, AI, and other, and category seconds do not exceed total.
6. Pause/background the app: background duration does not accrue; resume starts a new foreground interval.
7. Use the same account on two devices: foreground sessions synchronize and deduplicate by event ID; switch accounts and verify no prior user's cache/queue data is shown.
8. Compare Home and Statistics goal/time for the same user/date: values agree; goal edits in Statistics are reflected in Home.
9. Open week/month/semester Statistics with real, empty, and failed reads: existing layout remains, real metrics render, empty state is explicit, and errors are not replaced with sample values.
10. Add schedule/deadline items: upcoming items are owner-scoped, exclude completed/past entries, sort chronologically, and opening “see all” reaches the schedule.
11. Test intervals crossing local midnight and duplicate local-pending/remote rows; totals remain correct and idempotent.

## Validation commands

- Focused Home/progress tests: run the repository's VS Code test discovery for `test/home/` and `test/progress/` with `runTests`; include the affected document, quiz, AI, and schedule regression tests listed below.
- Static checks: use the workspace Flutter analysis task (or `flutter analyze` when run by the developer in their configured Flutter environment).
- Focused regression coverage added/run: `test/progress/home_activity_aggregation_test.dart`, `test/home/home_activity_items_test.dart`, `test/home/home_upcoming_widget_test.dart`, `test/schedule/home_upcoming_items_test.dart`, and `test/quiz/quiz_resume_persistence_test.dart`; existing reading-resume and quiz-time tracking tests were included.
- If a migration is added: start a disposable Supabase local stack, apply migrations, and run the SQL/RLS integration tests in `supabase/tests/`. Never use production data for test fixtures.

## Expected result

No dashboard value is sourced from mock/sample metrics; user-specific totals remain isolated, foreground seconds are not double counted, and missing/failed data has a visible state.

## Implementation validation record

- Focused Home/progress/document/quiz/schedule regression coverage: **29 passed, 0 failed** (includes dashboard interval aggregation, recent Quick access ordering, activity detail states, upcoming selection/navigation, per-user quiz resume, goal metrics, and read/quiz timing).
- Full workspace test discovery: **110 passed, 10 failed**. Remaining failures are in legacy `widget_test.dart` Supabase/route/download/quiz-shell setups, document cache tests missing Flutter binding/path-provider setup, and `library_browse_test.dart` fixture expectations. These failures are outside feature 006; the feature-focused tests pass.
- `flutter analyze --no-pub`: **0 errors, 0 warnings, 2 info-level lints**, in `ai_pick_documents_screen.dart` and `ai_roadmap_screen.dart`.
- Workspace Problems panel reports unrelated platform Java-home diagnostics for `android/build.gradle.kts`; it does not affect Dart analysis.
- No database migration was introduced; existing owner-scoped records and RLS were reused.
- Android/iOS/Web manual walk-through was not performed in this environment; validate the listed scenarios on the target devices before release.