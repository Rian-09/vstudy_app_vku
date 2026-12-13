# Implementation Plan: Weekly Timetable OCR

**Branch**: `003-weekly-timetable-ocr` | **Date**: 2026-12-02 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `specs/003-weekly-timetable-ocr/spec.md`

## Summary

On Android/iOS, let a signed-in learner capture a timetable photo or choose a JPEG/PNG from the photo library. Preserve OCR text geometry so the parser maps weekday columns Monday–Sunday and period rows 1–10 into one editable weekly draft using the approved period start times and 60-minute durations. Before confirmation, let the learner correct entries, choose no-repeat or weekly-repeat per class, and compare draft classes with saved schedule entries. Treat same weekday + normalized subject + exact period range as a duplicate; warn on any time intersection, and persist only after explicit confirmation through the existing owner-scoped schedule repository and native offline queue. Pass only confirmed schedule data to upcoming-schedule and AI-roadmap views. On Flutter web, including mobile browsers, show a clear unsupported message because the current OCR implementation uses native ML Kit.

## Technical Context

**Language/Version**: Dart 3.13.2 (`pubspec.yaml`)

**Primary Dependencies**: Flutter; `image_picker`; `google_mlkit_text_recognition`; Riverpod; Supabase Flutter; Drift

**Storage**: Existing owner-scoped Supabase `deadlines` rows and native Drift cache/outbox through `ScheduleRepository`. Reuse the existing recurrence mechanism. No migration is planned unless implementation proves it cannot represent one-time and weekly-repeat entries.

**Testing**: Flutter unit tests for OCR geometry/grid mapping, repeat choice, overlap and saved-schedule duplicate diagnostics, draft editing, repository scoping, and roadmap input; widget tests for camera/gallery selection, web unsupported messaging, review/edit/cancel/confirm, and retry/manual-entry states; focused integration coverage for upcoming-schedule and roadmap consumption.

**Target Platform**: Flutter Android/iOS support camera and photo-library OCR. Flutter web, including mobile web browsers, displays unsupported-platform messaging and does not invoke ML Kit.

**Project Type**: Flutter mobile/web application with Supabase backend

**Performance Goals**: Show recognition progress and a clear error/retry action; no numeric latency target is required by the approved product decisions.

**Constraints**: Preserve weekday-to-period relationships and the approved 60-minute period time map; never persist a recognized draft before explicit confirmation; keep data scoped to the authenticated owner; retain native offline queuing; expose uncertain OCR results and overlaps for review; do not silently guess missing values or discard conflicts. Accept JPEG/JPG and PNG only.

**Scale/Scope**: One selected weekly timetable image and one editable weekly draft per import session; reuse existing schedule persistence and AI roadmap feature. No new project/module or database migration is currently justified.

## Constitution Check

- Flutter student code remains in `lib/`; React admin code in `src/` is outside this feature: **PASS**.
- Schedule reads/writes remain authenticated and owner-scoped through the existing repository/RLS path: **PASS, design constraint**.
- Observable decisions are captured in the spec; uncertain OCR fields and overlaps are not silently converted into saved data: **PASS**.
- The draft is editable and saved only on explicit confirmation: **PASS**.
- Focused tests cover parser, user flow, ownership, and confirmed schedule consumers: **PASS, planned**.
- No implementation or migration is performed by this planning workflow: **PASS**.

## Project Structure

### Documentation

```text
specs/003-weekly-timetable-ocr/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── spec.md
└── tasks.md
```

### Source Code

```text
lib/features/ai_planner/
├── data/datasources/mlkit_ocr_datasource.dart
├── domain/entities/ocr_schedule_draft.dart
├── domain/services/ocr_schedule_parser.dart
└── data/datasources/ai_service.dart
lib/features/schedule/
├── domain/usecases/schedule_usecases.dart
├── data/datasources/schedule_datasource.dart
├── data/datasources/offline_schedule_datasource.dart
├── data/repositories/schedule_repository_impl.dart
└── presentation/screens/calendar_screen.dart
    presentation/providers/schedule_providers.dart
    presentation/widgets/timetable_weekly_draft_view.dart
    presentation/screens/timetable_import_review_screen.dart

test/ai_planner/
test/schedule/
```

**Structure Decision**: Extend the existing Flutter schedule and AI-planner feature boundaries. Keep OCR extraction/parsing in the AI-planner layer, review and confirmation in schedule presentation, and persistence behind `ScheduleRepository`. Tests use the repository's existing `test/ai_planner/` and `test/schedule/` layout. No new backend or direct widget-to-database access.

## Phase 0: Research

Completed in [research.md](./research.md). The current ML Kit source discards OCR geometry; the parser is date/time oriented; current import opens separate event forms; `ScheduleRepository` already supports owner-scoped Supabase persistence and native offline queuing; `AiService.roadmapTasks` is currently hard-coded. Decisions are recorded in the spec; web OCR remains unsupported.

## Phase 1: Design

- Domain entities and in-memory invariants are defined in [data-model.md](./data-model.md), including a per-entry repeat choice.
- Manual acceptance flows are in [quickstart.md](./quickstart.md).
- No external service contract or migration is currently required. Confirm the existing `repeat_rule` representation handles the approved no-repeat/weekly-repeat choice before adding schema changes.
- Proceed with `/speckit-analyze` and `/speckit-tasks` after updating these artifacts from the user's decisions.

## Complexity Tracking

No constitution violations or additional project/module layers are proposed.
