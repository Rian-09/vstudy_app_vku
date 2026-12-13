---
description: "Implementation tasks for the user document library"
---

# Tasks: User Document Library

**Input**: Design documents from `specs/002-document-library/`

**Prerequisites**: `plan.md`, `spec.md`, `research.md`, `data-model.md`,
`contracts/document-library-api.md`, and `quickstart.md`

**Tests**: Focused tests are included because the spec provides independent
test criteria and the project constitution requires behavior-focused tests.
Write tests before the corresponding implementation tasks.

**Organization**: Tasks are grouped by user story so browsing/opening and
favorites/resume remain independently testable increments.

## Phase 1: Setup

**Purpose**: Provide deterministic fixtures for repository and widget tests.

- [X] T001 Add builders for catalog-document, library-state, and reading-progress fixtures in `test/documents/support/document_library_fixtures.dart`

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Establish database authorization and account-scoped local persistence before implementing either user story.

- [X] T002 [P] Add SQL tests for owner-only library/progress access, denied hard deletes, document tombstones, and stale progress writes in `supabase/tests/document_library_rls.sql`
- [X] T003 Add the forward-only schema, RLS, and conditional `save_reading_progress` RPC migration in `supabase/migrations/202611230008_document_library.sql`; cite `data-model.md`: Catalog document.deleted_at, Catalog document.is_published; User document library state.owner_id, User document library state.document_id, User document library state.is_saved, User document library state.is_downloaded, User document library state.document_title_snapshot, User document library state.document_subject_snapshot, User document library state.document_category_snapshot, User document library state.updated_at, User document library state.progress; Reading progress.user_id, Reading progress.document_id, Reading progress.current_page, Reading progress.total_pages, Reading progress.percent, Reading progress.is_finished, Reading progress.last_opened_at
- [X] T004 [P] Add Drift upgrade tests for legacy records, account filtering, and the composite cache key in `test/documents/data/documents_database_test.dart`
- [X] T005 Update `CachedDocuments` and `DocumentSyncOperations` for account-scoped keys/operations, migrate v4 rows without assigning an unverified owner, and regenerate `documents_database.g.dart` in `lib/features/documents/data/local/documents_database.dart`; cite `data-model.md`: Local cached document.ownerId, Local cached document.id, Local cached document composite primary key, Sync operation.ownerId, Sync operation.updatedAt, Sync operation.status, Sync operation.payload

**Checkpoint**: SQL authorization and local account partitioning are ready; no user-story work starts before T003 and T005 pass their tests.

---

## Phase 3: User Story 1 - Browse and open available documents (Priority: P1)

**Goal**: Show the full authorized document collection using the existing search, course/exam, subject, and card patterns.

**Independent Test**: Sign in as account A, verify the unfiltered list contains every document in `repository.documents` that A may access, filter that same list by title/category/subject/favorite/download state, open an available document, and confirm another account's private document is absent. Empty and load-error states are distinguishable.

### Tests for User Story 1

- [X] T006 [P] [US1] Test repository hydration for authorized results, duplicate document IDs, empty results, and explicit load errors in `test/documents/data/document_repository_test.dart`
- [X] T007 [P] [US1] Test library title search, course/exam tabs, subject chips, favorite/download filters, document cards, and empty/error states in `test/documents/presentation/library_browse_test.dart`

### Implementation for User Story 1

- [X] T008 [US1] Update remote document selection and model mapping to exclude tombstones and retain metadata needed to display/open authorized rows in `lib/features/documents/data/datasources/document_remote_datasource.dart` and `lib/features/documents/data/models/document.dart`; cite `data-model.md`: Catalog document.id, Catalog document.user_id, Catalog document.title, Catalog document.subject, Catalog document.category, Catalog document.file_path, Catalog document.file_type, Catalog document.page_count, Catalog document.is_published, Catalog document.deleted_at
- [X] T009 [US1] Merge fetched document sources by document ID and preserve distinct loading, empty, and error states in `lib/features/documents/data/models/document.dart`
- [X] T010 [P] [US1] Build one unfiltered browse list with exactly one card per document ID from all authorized `repository.documents`; add title search, course/exam tabs, subject chips, favorite/download state markers, and independent filters that operate on this same complete list in `lib/features/documents/presentation/screens/library_screen.dart`; cite `data-model.md`: Catalog document.id, Catalog document.category, Catalog document.subject
- [X] T011 [P] [US1] Guard the viewer route and signed-URL request so only currently available documents open in `lib/features/documents/presentation/screens/document_viewer_screen.dart` and `lib/features/documents/data/datasources/document_remote_datasource.dart`; cite `data-model.md`: Catalog document.is_published, Catalog document.deleted_at

**Checkpoint**: The default browse view contains all authorized documents, filters operate on that same list, and a learner can open an available document without duplicate cards or ambiguous empty/error states.

---

## Phase 4: User Story 2 - Save a favorite and resume reading (Priority: P1)

**Goal**: Persist per-account favorite/download state and reading position, resume at the saved page, and preserve state when a document becomes unavailable.

**Independent Test**: Favorite and partially read a document as account A, remove and restore the favorite across sessions without losing progress, reopen at the saved page, exercise newer/equal/future-timestamp offline conflicts, then unpublish/delete the document and verify its state remains visible but it cannot be opened. Account B cannot access A's cache or pending writes.

### Tests for User Story 2

- [X] T012 [P] [US2] Test favorite add/remove, persistence, pending/error feedback, and preservation of reading progress in `test/documents/data/document_library_state_test.dart`
- [X] T013 [P] [US2] Test offline progress conflict resolution in `test/documents/data/reading_progress_sync_test.dart`: a newer device-generated UTC timestamp wins; equal timestamps keep the larger `current_page` (an exact timestamp/page tie leaves the stored row unchanged); an incoming timestamp more than five minutes ahead of server UTC is clamped to server `now()` before comparison.
- [X] T014 [P] [US2] Test account transition A sign-out → B sign-in → A sign-in in `test/documents/presentation/library_state_test.dart`: while B is signed in, B cannot see A's cached files or pending outbox; after A signs back in, A's reading progress, favorites, cached data, and pending outbox are restored.
- [X] T015 [P] [US2] Add a reader widget test that reopens a document with a saved `reading_progress.current_page` and asserts the reader opens at that exact page in `test/documents/presentation/reader_resume_test.dart`.

### Implementation for User Story 2

- [X] T016 [US2] Implement account-owned favorite/download updates, metadata snapshots, offline queueing, and visible pending/failure state in `lib/features/documents/data/models/document.dart`, `lib/features/documents/data/datasources/document_sync_queue.dart`, and `lib/features/documents/domain/repositories/document_repository.dart`; cite `data-model.md`: User document library state.owner_id, User document library state.document_id, User document library state.is_saved, User document library state.is_downloaded, User document library state.document_title_snapshot, User document library state.document_subject_snapshot, User document library state.document_category_snapshot, User document library state.updated_at
- [X] T017 [US2] Route reader saves through `save_reading_progress`, preserve the original device-generated UTC timestamp in the offline outbox, clamp timestamps more than five minutes ahead to server `now()`, resolve equal timestamps by larger `current_page`, and validate page values in `lib/features/documents/data/repositories/progress_repository.dart` and `lib/features/documents/data/datasources/document_sync_queue.dart`; cite `data-model.md`: Reading progress.user_id, Reading progress.document_id, Reading progress.current_page, Reading progress.total_pages, Reading progress.percent, Reading progress.is_finished, Reading progress.last_opened_at
- [X] T018 [US2] When opening a supported document, load `reading_progress.current_page` and initialize the reader at that saved page in `lib/features/documents/presentation/screens/document_viewer_screen.dart` and `lib/features/documents/data/repositories/progress_repository.dart`; cite `data-model.md`: Reading progress.current_page, Reading progress.total_pages
- [X] T019 [P] [US2] Pass the active account ID through cached-file reads, downloads, cache hydration, and logout/account changes while retaining each account's rows in `lib/features/documents/data/datasources/document_storage_datasource.dart`, `lib/features/documents/data/repositories/document_repository_impl.dart`, and `lib/features/auth/presentation/providers/auth_providers.dart`; cite `data-model.md`: Local cached document.ownerId, Local cached document.id, Local cached document.filePath, Local cached document.bytes
- [X] T020 [P] [US2] Combine all authorized documents with favorite, download/cache, and reading-progress state in the same list; render unavailable and pending/error states distinctly in `lib/features/documents/data/models/document.dart` and `lib/features/documents/presentation/screens/library_screen.dart`; cite `data-model.md`: User document library state.is_saved, User document library state.is_downloaded, Reading progress.percent, Reading progress.last_opened_at
- [X] T021 [P] [US2] Change Flutter and admin deletion to soft-delete rows, remove the associated Storage object, preserve user-state records, and block viewer access to tombstones in `lib/features/documents/data/datasources/document_remote_datasource.dart`, `lib/features/documents/data/models/document.dart`, `lib/features/documents/presentation/screens/document_viewer_screen.dart`, and `src/features/documents/documentService.ts`; cite `data-model.md`: Catalog document.deleted_at, Catalog document.is_published, User document library state.document_title_snapshot, Reading progress.document_id
- [X] T022 [P] [US2] Ensure the AI document picker queries the signed-in user's favorites and excludes unavailable snapshot-only entries in `lib/features/ai_planner/presentation/screens/ai_pick_documents_screen.dart`; cite `data-model.md`: User document library state.owner_id, User document library state.is_saved

**Checkpoint**: Favorites, downloads, and reading progress remain distinct, account-scoped, recoverable after reconnect, and preserved for unavailable documents; reopening restores the saved page.

---

## Phase 5: Polish and Cross-Cutting Validation

**Purpose**: Keep the validation guide aligned with implementation and verify Flutter, database, and admin changes.

- [X] T023 [P] Update runnable test commands and acceptance scenarios after implementation in `specs/002-document-library/quickstart.md`
- [X] T024 [P] Run `flutter test test\documents` and `flutter analyze` and resolve failures in `lib/features/documents/` and `test/documents/`
- [ ] T025 [P] Run `supabase test db` for `supabase/tests/document_library_rls.sql` and `npm run build` for `src/features/documents/documentService.ts` using the root `package.json`

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: T001 completes before the foundational phase.
- **Foundational (Phase 2)**: T002 and T004 can run in parallel. T003 depends on T002; T005 depends on T004. T003 and T005 must both complete before either user story.
- **User Story 1 (Phase 3)**: T006 and T007 can run in parallel; after tests, complete T008, then T009, followed by T010 and T011 in parallel.
- **User Story 2 (Phase 4)**: T012–T015 can run in parallel. Complete T016, T017, then T018. After T018, T019 and T020 can run in parallel; complete T020 before T021 and T022, which can run in parallel.
- **Polish (Phase 5)**: T023–T025 can run in parallel after both user stories are implemented.

### User Story Dependencies

- **User Story 1 (P1)**: Depends only on the foundational database/cache schema and is independently testable with authorized catalog fixtures.
- **User Story 2 (P1)**: Depends only on the same foundation, not on browsing behavior. In one worktree, schedule it after US1 because both stories modify `StudyDocument`, the shared repository, or `LibraryScreen`.

### Parallel Opportunities

- **Foundation**: T002 and T004 target separate SQL and Drift test files.
- **User Story 1**: T006 and T007 target separate repository and widget test files; T010 and T011 target separate UI files after T009.
- **User Story 2**: T012–T015 target separate test files; T019 and T020 can run in parallel after T018; T021 and T022 can run in parallel after T020.
- **Polish**: T023–T025 target documentation, Flutter, Supabase, and admin build validation.

### Parallel Example: User Story 1

```text
Run T006 and T007 in parallel.
After both tests are authored, complete T008, then T009, followed by T010 and T011 in parallel.
```

### Parallel Example: User Story 2

```text
Run T012, T013, T014, and T015 in parallel.
Then complete T016, T017, and T018 in order; run T019 and T020 in parallel, followed by T021 and T022 in parallel.
```

## Implementation Strategy

### MVP First

1. Complete T001 and foundational tasks T002–T005.
2. Complete User Story 1 (T006–T011) to deliver the complete authorized browse list, filters, deduplication, and opening.
3. Stop and validate the browse/open independent test before adding stateful library behavior.

### Incremental Delivery

1. Add User Story 1 and validate authorization, full-list filters, and explicit empty/error behavior.
2. Add User Story 2 and validate favorite/resume at the saved page, A→B→A account isolation, offline conflict resolution, and unavailable-document behavior.
3. Run all Flutter, SQL/RLS, and admin checks from Phase 5.

## Phase 6: Convergence

- [ ] T026 Revalidate selected documents' current availability before submitting an AI summary and add a regression test for a document becoming unavailable after selection per FR-009, FR-012, and the AI picker constraint in `plan.md` (partial).
- [ ] T027 Extend the reader resume widget test with a valid PDF payload or an injectable viewer test seam, then assert the PDF viewer initializes at the saved `reading_progress.current_page` rather than only checking the page label per US2 Acceptance Scenario 2 and T015 (partial).
