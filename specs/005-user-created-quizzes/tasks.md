---
description: "Dependency-ordered implementation tasks for user-created quizzes and moderation"
---

# Tasks: User-Created Quizzes and Moderation

**Input**: Design documents from `/specs/005-user-created-quizzes/`

**Prerequisites**: `plan.md`, `spec.md`, `research.md`, `data-model.md`, `contracts/quiz-moderation.md`, `quickstart.md`

**Tests**: Focused tests are included for new validation, ownership, moderation, creator history, and regression behavior, as required by the project constitution.

**Organization**: Tasks are grouped by the three user stories in `spec.md`. Shared schema, authorization, and model prerequisites are foundational.

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Prepare the existing app/test boundaries for this cross-client feature without creating a parallel quiz subsystem.

- [X] T001 Verify quiz-creator and moderation test directories/fixtures under `test/quiz/`, `test/ai_planner/`, `src/features/quizzes/`, and `supabase/tests/` follow existing project conventions.
- [X] T002 Verify the focused validation commands and disposable Supabase test-database preconditions in `specs/005-user-created-quizzes/quickstart.md`.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Establish the shared persistence contract and database authorization that all three stories depend on.

**⚠️ CRITICAL**: Complete this phase before implementing any user story.

- [X] T003 Create `supabase/migrations/202612060001_user_quiz_moderation.sql` to add/backfill creator moderation metadata, safe indexes, owner/admin/published RLS, and atomic admin review RPCs; cite `data-model.md` definitions for `Quiz.review_status`, `Quiz.submitted_at`, `Quiz.reviewed_by`, `Quiz.reviewed_at`, `Quiz.rejection_note`, and `Quiz.is_published`.
- [X] T004 [P] Add database integration coverage in `supabase/tests/user_quiz_moderation_test.sql` for private/pending visibility, non-owner denial, non-admin moderation denial, and publication/audit behavior.
- [X] T005 [P] Add shared creator/moderation state and request/response types to `lib/features/quiz/data/models/quiz_models.dart`, mapping source metadata and nullable review fields to `data-model.md` definitions for `Quiz.source_type`, `Quiz.source_document_id`, `Quiz.review_status`, `Quiz.submitted_at`, `Quiz.reviewed_by`, `Quiz.reviewed_at`, and `Quiz.rejection_note`.
- [X] T006 Add owner-scoped quiz draft save/load/edit/submit/withdraw and attempt-history repository contracts to `lib/features/quiz/domain/repositories/quiz_repository.dart` and implement Supabase access in `lib/features/quiz/data/repositories/quiz_repository_impl.dart` only after T003 is in place.
- [X] T007 Add repository/provider behavior tests in `test/quiz/user_quiz_repository_test.dart` for owner scoping, lifecycle mapping, and error propagation without treating failed persistence as success.

**Checkpoint**: Existing published quiz reads and admin CRUD remain intact; the shared schema, authorization, models, and repository contracts are ready for story work.

---

## Phase 3: User Story 1 - Generate and save a private quiz (Priority: P1) 🎯 MVP

**Goal**: Let a learner generate a validated four-option MCQ quiz from a favorite system document or supported uploaded file, save it privately, and revisit it in their own library.

**Independent Test**: Generate and save from each supported source, reload/sign in as the creator and see the private quiz; sign in as another learner and verify neither quiz nor its questions/options are returned.

### Tests for User Story 1

- [X] T008 [P] [US1] Add quiz draft validation tests in `test/ai_planner/user_quiz_draft_validation_test.dart` covering title, active subject, positive duration, supported mode, bounded complete question set, four non-empty options, one valid correct answer, and invalid AI output not being persisted.
- [X] T009 [P] [US1] Add private save/source integration tests in `supabase/tests/user_quiz_moderation_test.sql` and source-validation tests in `test/ai_planner/user_quiz_draft_validation_test.dart` for favorite-document and uploaded source metadata, private persistence, and owner visibility.
- [X] T010 [P] [US1] Add creator-library widget tests in `test/quiz/user_quiz_library_screen_test.dart` for tapping/reopening a saved quiz and private, empty, and error states.

### Implementation for User Story 1

- [X] T011 [US1] Add a reusable validated generated-quiz draft/save operation in `lib/features/ai_planner/presentation/screens/ai_quiz_draft_screen.dart` and `lib/features/quiz/data/datasources/quiz_service.dart`, mapping the four-option draft and selected source to persisted rows; cite `data-model.md` definitions for `Quiz.title`, `Quiz.subject_id`, `Quiz.duration_minutes`, `Quiz.mode`, `Quiz.source_type`, `Quiz.source_document_id`, `Quiz Question.question_text`, `Quiz Option.option_text`, `Quiz Option.option_index`, and `Quiz Option.is_correct`.
- [X] T012 [US1] Add creator save/list/load operations in `lib/features/quiz/data/datasources/quiz_service.dart`, persisting private owner-scoped rows and questions/options; cite `data-model.md` definitions for `Quiz.created_by`, `Quiz.is_published`, and `Quiz.review_status`; implement paged owner-library queries.
- [X] T013 [US1] Add creator library and quiz-draft use cases in `lib/features/quiz/domain/usecases/quiz_usecases.dart` and expose them through `lib/features/quiz/presentation/providers/quiz_providers.dart`.
- [X] T014 [US1] Add the owner quiz library screen and private/review-state cards in `lib/features/quiz/presentation/screens/user_quiz_library_screen.dart`, preserving the existing quiz player navigation and showing Vietnamese loading, empty, and error states.
- [X] T015 [US1] Connect successful AI draft review/save actions to the creator library in `lib/features/ai_planner/presentation/screens/ai_quiz_draft_screen.dart`; preserve the selected favorite/uploaded source and show persistence errors without creating a success-shaped result.
- [X] T016 [US1] Add creator library navigation entry in `lib/features/quiz/presentation/screens/quiz_home_screen.dart` and register the route in `lib/main.dart`, ensuring existing catalog routes remain unchanged.

**Checkpoint**: A learner can save and reopen an owner-private generated quiz from both supported source types, while another learner cannot read it.

---

## Phase 4: User Story 2 - Submit a quiz for publication review (Priority: P2)

**Goal**: Let creators submit eligible saved quizzes, withdraw pending submissions, and let authorized admins approve/reject them through the React moderation queue.

**Independent Test**: Submit a valid private quiz and verify pending/private catalog behavior; creator editing is blocked until withdrawal; approve/reject as admin and verify publication/status/audit; direct non-admin decisions are denied.

### Tests for User Story 2

- [X] T017 [P] [US2] Add learner moderation lifecycle integration coverage in `supabase/tests/user_quiz_moderation_test.sql` for submit, pending edit/delete denial, withdrawal to private, rejection/revision/resubmission, and rejection-note visibility.
- [X] T018 [P] [US2] Add admin moderation RPC integration assertions in `supabase/tests/user_quiz_moderation_test.sql` and verify service/queue TypeScript compilation with `npm run build`; this repo has no configured TypeScript unit-test runner.
- [X] T019 [P] [US2] Add cross-story SQL transition assertions in `supabase/tests/user_quiz_moderation_test.sql` for atomic approval/publication, rejection remaining private, audit actor/time, and non-admin RPC denial.

### Implementation for User Story 2

- [X] T020 [US2] Implement creator submit/withdraw/edit/delete guards in `lib/features/quiz/data/datasources/quiz_service.dart` and `lib/features/quiz/data/repositories/quiz_repository_impl.dart`; cite `data-model.md` definitions for `Quiz.review_status`, `Quiz.submitted_at`, `Quiz.is_published`, and the pending edit/delete-lock/withdraw transition rules.
- [X] T021 [US2] Add submit, withdraw, and revise use cases plus pending/rejected state actions in `lib/features/quiz/domain/usecases/quiz_usecases.dart` and `lib/features/quiz/presentation/providers/quiz_providers.dart`.
- [X] T022 [US2] Add creator submission controls, pending edit lock, withdrawal confirmation, and rejected note display in `lib/features/quiz/presentation/screens/user_quiz_library_screen.dart`; cite `data-model.md` definitions for `Quiz.rejection_note` and each review-state transition.
- [X] T023 [P] [US2] Add admin moderation types and authenticated RPC/list service in `src/features/quizzes/userQuizModerationService.ts`, implementing paged pending-queue queries, calling only database-authorized operations, and never accepting client-supplied actor identity.
- [X] T024 [P] [US2] Add pending moderation queue and decision detail/optional rejection-note UI in `src/features/quizzes/UserQuizModerationPage.tsx` with loading, empty, error, and success states.
- [X] T025 [US2] Register and protect the moderation route in `src/App.tsx`, requiring the existing admin authorization flow before rendering the queue.
- [X] T026 [US2] Write submit, withdrawal, approval, rejection, and resubmission events to the existing `admin_audit_logs` through `supabase/migrations/202612060001_user_quiz_moderation.sql`, retaining atomic state changes and admin-only approval/rejection.

**Checkpoint**: Only an authorized administrator can publish a submitted user quiz; all other review states remain private and visible to the creator.

---

## Phase 5: User Story 3 - Review quiz history and results (Priority: P2)

**Goal**: Keep creator-owned saved quizzes distinct from quizzes the learner attempted, and show owner-scoped attempt results linked to the correct quiz.

**Independent Test**: Create a quiz and complete an attempt on an available quiz; verify creator library and attempt history are separately labeled, results link to the right quiz/user, and another learner cannot read private creator content or attempts.

### Tests for User Story 3

- [X] T027 [P] [US3] Add attempt ownership/history integration assertion in `supabase/tests/user_quiz_moderation_test.sql` covering attempt owner and quiz reference.
- [X] T028 [P] [US3] Add history screen widget tests in `test/quiz/user_quiz_history_screen_test.dart` for created/attempted sections, empty states, and opening an attempt result.
- [X] T029 [P] [US3] Add SQL ownership regression assertions in `supabase/tests/user_quiz_moderation_test.sql` verifying attempts retain the attempting learner as owner even when the quiz creator differs.

### Implementation for User Story 3

- [X] T030 [US3] Add paged owner-scoped attempt history queries and mapping in `lib/features/quiz/data/datasources/quiz_service.dart`, reusing `quiz_attempts` and `attempt_answers`; cite `data-model.md` definitions for `Quiz Attempt.owner_id` and `Quiz Attempt.quiz_id`.
- [X] T031 [US3] Add distinct created-quiz and attempted-quiz history use cases/providers in `lib/features/quiz/domain/usecases/quiz_usecases.dart` and `lib/features/quiz/presentation/providers/quiz_providers.dart`.
- [X] T032 [US3] Add separate created and attempted history sections with result navigation in `lib/features/quiz/presentation/screens/user_quiz_history_screen.dart`, preserving the existing quiz result/review screens.
- [X] T033 [US3] Add history entry navigation from `lib/features/quiz/presentation/screens/quiz_home_screen.dart` without changing published catalog or quiz-player behavior.

**Checkpoint**: Created content and attempted content are distinguishable; attempt results remain correctly owner-scoped and linked.

---

## Phase 6: Polish & Cross-Cutting Concerns

**Purpose**: Verify migration compatibility, privacy, and the complete cross-client flow.

- [X] T034 [P] Run and record the Flutter focused validation commands in `specs/005-user-created-quizzes/quickstart.md`, including existing quiz generation/draft-flow tests and new creator-library/history tests.
- [X] T035 [P] Run and record the admin TypeScript build and moderation RPC coverage status in `specs/005-user-created-quizzes/quickstart.md`.
- [X] T036 Review `supabase/migrations/202612060001_user_quiz_moderation.sql` and `supabase/tests/user_quiz_moderation_test.sql` against the disposable-database scenarios in `specs/005-user-created-quizzes/quickstart.md`; verify legacy admin CRUD, published catalog reads, quiz attempts, and admin audit behavior remain compatible by static inspection.
- [X] T037 Update `specs/005-user-created-quizzes/quickstart.md` with actual validation outcomes and the Docker/Podman prerequisite for SQL execution.

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No feature dependencies; confirms existing project boundaries and validation setup.
- **Foundational (Phase 2)**: Depends on Setup and blocks all user stories; schema, RLS, common types, and repository contracts must exist first.
- **User Story 1 (Phase 3)**: Starts after Foundational; delivers the P1 MVP.
- **User Story 2 (Phase 4)**: Starts after Foundational and uses saved owner quizzes from US1; execute after US1 persistence is integrated.
- **User Story 3 (Phase 5)**: Starts after Foundational and uses the saved quiz/attempt model; execute after US1 library and attempt integration.
- **Polish (Phase 6)**: Depends on all selected stories being complete.

### User Story Dependencies

- **US1 (P1)**: Depends only on Foundational; MVP increment.
- **US2 (P2)**: Depends on US1's persistent creator quiz records; moderation lifecycle requires a saved quiz.
- **US3 (P2)**: Depends on the shared attempt schema and US1's quiz references; can proceed after US1 persistence, independently of US2 moderation UI.

### Parallel Opportunities

- T004 and T005 can proceed in parallel after T003's migration contract is agreed; T006 follows schema/model boundaries.
- In US1, T008-T010 are independent test files; after the validation interface is fixed, T011-T016 can be split by AI handoff, data/repository, and UI/navigation files, respecting shared-file dependencies.
- In US2, T017-T019 are independent tests; T023-T024 are separate admin service/UI files, while learner lifecycle tasks T020-T022 proceed separately after US1.
- In US3, T027-T029 are independent tests; T030-T033 are sequenced data → use case/provider → UI/navigation.
- T034-T035 can run in parallel; T036/T037 follow their results.

## Parallel Example: User Story 1

```text
After the shared draft contract is agreed, run independently:
Task T008: validation and invalid-output tests in test/ai_planner/user_quiz_draft_validation_test.dart
Task T009: source/save flow tests in test/ai_planner/user_quiz_save_flow_test.dart
Task T010: creator library widget tests in test/quiz/user_quiz_library_screen_test.dart
```

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Setup and Foundational phases, especially migration/RLS and owner-scoped repository behavior.
2. Complete US1 generation validation, private persistence, and creator library.
3. Validate save/reload for both source types and cross-user privacy independently.
4. Stop for MVP review before adding moderation and history screens.

### Incremental Delivery

1. Deliver US1 private generation/library as the MVP.
2. Add US2 creator submit/withdraw and admin moderation; verify only approval publishes.
3. Add US3 separated creator/attempt history and result links.
4. Complete cross-client regression checks and update quickstart results.

## Notes

- Every task uses checklist syntax, sequential task IDs, a specific file path, and a story label only in user-story phases.
- `[P]` marks work that can proceed in parallel without touching the same file or depending on incomplete work.
- Implementing tasks that apply data-model constraints cite the canonical entity fields in `data-model.md`; avoid duplicating constraint prose outside the canonical definitions.
- Never weaken RLS or expose private/pending/rejected quiz content to other learners; keep admin decisions server-authorized.
- No implementation code is part of this task-generation step.
