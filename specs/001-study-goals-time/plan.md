# Implementation Plan: Study Goals and Time Tracking

**Branch**: `001-study-goals-time` | **Date**: 2026-11-23 | **Spec**:
[spec.md](./spec.md)

## Summary

Add date-specific learning goals and account-synchronized reading/quiz totals
to the existing Flutter/Supabase architecture. Reuse `study_sessions` as the
single source for bounded active reading and quiz intervals, `quiz_attempts`
for quiz outcomes, and existing local persistence/repository/provider
patterns. Separate general app foreground time from learning time. Use stable
client event ids, upserts, and local/remote reconciliation to prevent retries
and cross-device hydration from counting one session twice.

## Technical Context

**Language/Version**: Dart 3.13.2; Flutter

**Primary Dependencies**: Supabase Flutter 2.9.1, Riverpod 2.6.1,
SharedPreferences 2.5.4, connectivity_plus 7.3.2

**Storage**: Supabase PostgreSQL with RLS; SharedPreferences and existing
local persistence for offline queues

**Testing**: Flutter unit/widget tests, migration/RLS review, `flutter analyze`

**Target Platform**: Existing Android, iOS, web, Windows, Linux, and macOS
Flutter targets

**Project Type**: Mobile-first Flutter client with Supabase backend

**Performance Goals**: Aggregate hydrated events in one pass per refresh;
avoid per-widget database queries during screen rebuilds

**Constraints**: Offline writes, account-scoped RLS, local timezone calendar
days, Vietnamese errors, and no client secrets

**Scale/Scope**: One signed-in learner; per-date goals; reading/quiz sessions;
Home and Statistics

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Gate | Status | Rationale |
|---|---|---|
| Existing application boundaries | Pass | Keep changes in Flutter progress/documents/quiz features and Supabase migrations |
| User-owned data isolation | Pass | Goal, activity, and foreground rows use `user_id`/`owner_id` and RLS |
| Observable behavior | Pass | Per-date goals, offline feedback, and midnight splitting are specified |
| Distinct learning metrics | Pass | Reading/quiz feed learning totals; foreground is separate |
| AI protections | Not applicable | No AI content or workflow changes |
| Verification | Pass | Targeted tests, analysis, migration, and RLS validation are planned |

### Post-Design Re-check

The design remains compliant: it uses the existing Flutter feature boundaries,
Supabase RLS, stable event identities, local offline queues, and a shared
aggregation service. No exception to the constitution is required.

## Project Structure

### Documentation (this feature)

```text
specs/001-study-goals-time/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
└── contracts/
```

### Source Code (repository root)

```text
lib/
├── core/presentation/screens/home/
└── features/
    ├── documents/
    ├── progress/
    └── quiz/

supabase/migrations/
test/
├── core/
├── documents/
└── quiz/
```

**Structure Decision**: Extend existing Flutter feature boundaries and service/
repository/provider patterns. Add goal and offline synchronization logic to
the progress feature, document-session integration to `ProgressRepository`,
and quiz-session integration to `QuizService`.

## Complexity Tracking

No constitution violations require justification.
