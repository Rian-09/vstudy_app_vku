---

description: "Dependency-ordered implementation tasks for weekly timetable OCR"
---

# Tasks: Weekly Timetable Import and Editing

**Input**: Design documents from `specs/003-weekly-timetable-ocr/`

**Prerequisites**: [plan.md](./plan.md), [spec.md](./spec.md), [research.md](./research.md), [data-model.md](./data-model.md), [quickstart.md](./quickstart.md)

**Tests**: Focused tests are included because the project constitution requires tests for new business rules and edge cases.

## Phase 1: Setup

**Purpose**: No project or dependency setup is required; Flutter, OCR, image-picker, repository, and persistence infrastructure already exist.

---

## Phase 2: Foundational

**Purpose**: Establish and verify the shared weekly-draft domain contract before either user story.

- [X] T001 Add unit tests for weekly draft fields, recurrence choice, and import status transitions in `test/ai_planner/ocr_schedule_draft_test.dart`.
- [X] T002 Implement the import-session and weekly-draft entities in `lib/features/ai_planner/domain/entities/ocr_schedule_draft.dart`, following `data-model.md` definitions for `ImportSession.sourceImage`, `ImportSession.status`, `ImportSession.recognizedBlocks`, `ImportSession.draft`, `ImportSession.diagnostics`, `WeeklyScheduleDraft.days`, `WeeklyScheduleDraft.periods`, `WeeklyScheduleDraft.entries`, `WeeklyScheduleDraft.validationIssues`, `ScheduleEntryDraft.weekday`, `ScheduleEntryDraft.period`, `ScheduleEntryDraft.subject`, `ScheduleEntryDraft.location`, `ScheduleEntryDraft.note`, `ScheduleEntryDraft.repeat`, and `ScheduleEntryDraft.confidence/diagnostics`.

**Checkpoint**: Complete T001–T002 before user-story implementation.

---
## Phase 3: User Story 1 - Import a weekly timetable (Priority: P1)

**Goal**: Capture or upload a supported timetable image on Android/iOS and show a draft that preserves weekday/period relationships; report unsupported web usage clearly.

**Independent Test**: On Android/iOS, use a representative VKU image and verify each class is placed under the right weekday and occupied period(s). Verify uncertain or empty recognition offers retry/manual entry. On Flutter web, verify scanning shows an unsupported message without starting OCR.

### Tests for User Story 1

- [X] T003 [P] [US1] Add parser tests for Monday–Sunday columns, periods 1–10 and their clock labels, adjacent-period class blocks, missing columns, ambiguous text, overlapping entries, and no usable entries in `test/ai_planner/ocr_schedule_parser_test.dart`.
- [X] T004 [P] [US1] Add datasource tests proving OCR output retains text, reading order, and bounding boxes, and unsupported web use reports a controlled unsupported result in `test/ai_planner/mlkit_ocr_datasource_test.dart`.
- [X] T005 [P] [US1] Add widget tests for camera/library choice, JPEG/PNG validation, recognition progress, web unsupported messaging, retry/manual-entry recovery, and empty-result handling in `test/schedule/timetable_import_flow_test.dart`.

### Implementation for User Story 1

- [X] T006 [US1] Extend `MlKitOcrDataSource` to return ordered recognized blocks/lines and bounding boxes; keep native OCR limited to Android/iOS and provide a controlled unsupported-platform result for web in `lib/features/ai_planner/data/datasources/mlkit_ocr_datasource.dart`.
- [X] T007 [US1] Update `OcrScheduleParser` to map OCR geometry to Monday–Sunday and periods 1–10, associate class blocks with occupied periods, apply the approved time labels, and produce visible uncertainty/overlap diagnostics in `lib/features/ai_planner/domain/services/ocr_schedule_parser.dart`.
- [X] T008 [US1] Add timetable image selection state/provider for camera or photo library, JPEG/JPG/PNG validation, recognition progress, cancellation, and recoverable errors using existing Riverpod patterns in `lib/features/schedule/presentation/providers/schedule_providers.dart`.
- [X] T009 [US1] Connect the calendar import action to native camera/library selection, show the weekly draft, display the web unsupported message, and offer retry or the existing manual event-entry flow when OCR has no usable result in `lib/features/schedule/presentation/screens/calendar_screen.dart` and `lib/features/schedule/presentation/widgets/timetable_weekly_draft_view.dart`.

**Checkpoint**: User Story 1 is complete when the learner can capture/upload and review a correctly mapped weekly draft, with explicit unsupported/error recovery and no persistence.

---

## Phase 4: User Story 2 - Correct and save the timetable (Priority: P1)

**Goal**: Correct class information, choose repeat behavior, review overlap warnings, and explicitly save only the confirmed owner-scoped schedule for upcoming-schedule and AI-roadmap use.

**Independent Test**: Seed a draft, change day/period/time/course/location and repeat choice, confirm a visible overlap warning, cancel and verify no persistence; then confirm and verify the edited schedule appears for the signed-in learner and is used by the roadmap.

### Tests for User Story 2

- [X] T010 [P] [US2] Add widget tests for editing class fields, choosing no-repeat/weekly-repeat, displaying overlap and saved-schedule duplicate warnings without removing entries, and confirm/cancel behavior in `test/schedule/timetable_import_review_test.dart`.
- [X] T011 [P] [US2] Add repository tests for current-owner scoping, complete confirmed-draft persistence, selected repeat-rule mapping, and native offline queue behavior in `test/schedule/timetable_import_persistence_test.dart`.
- [X] T012 [P] [US2] Add widget tests that confirmed schedule entries appear in the upcoming/weekly view for the signed-in learner and cancelled drafts do not appear in `test/schedule/timetable_upcoming_view_test.dart`.
- [X] T013 [P] [US2] Add roadmap tests asserting only the signed-in learner's confirmed schedule is passed to roadmap generation and draft entries are excluded in `test/ai_planner/ai_roadmap_schedule_test.dart`.

### Implementation for User Story 2

- [X] T014 [US2] Compare draft entries with the signed-in learner's saved schedule to identify duplicate classes and overlapping times; return review warnings without deleting or merging entries in `lib/features/schedule/domain/usecases/schedule_usecases.dart`.
- [X] T015 [US2] Implement the review editor for weekday, period/time, course, location, and per-class no-repeat/weekly-repeat choice; show overlap and duplicate warnings while leaving conflicting entries available for review, with explicit confirm/cancel actions in `lib/features/schedule/presentation/screens/timetable_import_review_screen.dart`.
- [X] T016 [US2] Add a confirmation use case that maps the complete reviewed draft and selected repeat rules to existing schedule events and persists only after confirmation through `ScheduleRepository` for the authenticated owner in `lib/features/schedule/domain/usecases/schedule_usecases.dart` and `lib/features/schedule/data/repositories/schedule_repository_impl.dart`.
- [X] T017 [US2] Route confirmed entries through the existing Supabase and native Drift/outbox datasource paths without bypassing owner scoping or persisting edits before confirmation in `lib/features/schedule/data/datasources/schedule_datasource.dart` and `lib/features/schedule/data/datasources/offline_schedule_datasource.dart`.
- [X] T018 [US2] Ensure the upcoming/weekly schedule view reads confirmed saved entries from the existing schedule repository and displays the chosen weekday/period arrangement in `lib/features/schedule/presentation/screens/calendar_screen.dart` and `lib/features/schedule/presentation/providers/schedule_providers.dart`.
- [X] T019 [US2] Replace static-only roadmap schedule input with confirmed, owner-scoped schedule data and exclude in-memory drafts in `lib/features/ai_planner/data/datasources/ai_service.dart` and `lib/features/ai_planner/presentation/providers/ai_planner_providers.dart`.

**Checkpoint**: User Story 2 is complete when cancellation leaves storage unchanged, confirmation persists the selected repeat behavior for the current owner, conflict detection warns about saved-schedule duplicates and overlapping times without discarding classes, and both upcoming-schedule and roadmap consume only confirmed data.

---

## Phase 5: Polish and Cross-Cutting Concerns

**Purpose**: Keep manual validation instructions aligned with the approved behavior and verify the integrated change.

- [X] T020 Update the manual acceptance flow for the VKU image, native camera/library, web unsupported messaging, retry/manual-entry recovery, repeat selection, overlap warnings, and owner-scoped consumers in `specs/003-weekly-timetable-ocr/quickstart.md`.
- [X] T021 Run `flutter analyze` and focused OCR, import-flow, review, persistence, upcoming-view, and roadmap tests; record results and any platform limitations in `specs/003-weekly-timetable-ocr/quickstart.md`.

---

## Dependencies and Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No setup task is needed; existing dependencies are reused.
- **Foundational (Phase 2)**: T001–T002 establish the shared weekly-draft model and block user stories.
- **User Stories (Phase 3+)**: US1 depends on T001–T002. US2 depends on the import/draft flow delivered by US1 and on T001–T002.
- **Polish (Phase 5)**: Depends on both user stories.

### User Story Dependencies

- **US1 (P1)**: Starts after T001–T002; delivers a correctly mapped reviewable weekly draft without saving.
- **US2 (P1)**: Starts after the draft/import flow from US1; can be tested independently using a seeded draft fixture.

### Parallel Opportunities

- T003, T004, and T005 use separate test files and can be prepared in parallel after T001–T002.
- T010–T013 use separate test files and can be prepared in parallel after the shared draft model is available.
- In US2, T015 review UI and T019 roadmap integration touch separate areas; they can proceed in parallel once repository/use-case contracts are agreed. T014 conflict detection feeds the review warnings. T016–T017 are required for persistence and offline verification.

### Parallel Example: User Story 1

```text
After T001–T002:
- T003: parser/grid mapping tests in test/ai_planner/ocr_schedule_parser_test.dart
- T004: OCR datasource/platform tests in test/ai_planner/mlkit_ocr_datasource_test.dart
- T005: image import flow tests in test/schedule/timetable_import_flow_test.dart
```

### Parallel Example: User Story 2

```text
After the shared draft contract is available:
- T010: review and conflict-warning tests in test/schedule/timetable_import_review_test.dart
- T011: owner/repeat/offline persistence tests in test/schedule/timetable_import_persistence_test.dart
- T012: upcoming schedule tests in test/schedule/timetable_upcoming_view_test.dart
- T013: roadmap input tests in test/ai_planner/ai_roadmap_schedule_test.dart
```

## Implementation Strategy

### MVP First

1. Complete T001–T002.
2. Complete US1: image capture/upload on Android/iOS, grid recognition, editable review draft, and explicit web unsupported/retry/manual-entry states.
3. Validate US1 independently against the supplied VKU timetable reference.

### Incremental Delivery

1. Complete US1 recognition and review draft.
2. Complete US2 correction, repeat selection, conflict warnings, and explicit owner-scoped save.
3. Connect confirmed schedule to upcoming-schedule and AI-roadmap consumers.
4. Run focused tests and `flutter analyze` after the integrated flow is complete.

## Notes

- Keep all user-facing copy and errors in Vietnamese.
- Tests precede the implementation they validate, consistent with the project constitution.
- No migration is included; revisit schema design only if the current recurrence field cannot represent the selected no-repeat/weekly-repeat behavior.
- Do not mark import successful or persist guessed/uncertain OCR values without user correction and confirmation.
