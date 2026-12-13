# Implementation Plan: User Document Library

**Branch**: `002-document-library` | **Date**: 2026-11-23 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/002-document-library/spec.md`

## Summary

Build the library on the current Flutter document repository and Supabase
tables. Keep `reading_progress` as the canonical reading-position store and
`document_progress` as the per-user favorite/download store, with a metadata
snapshot so unavailable favorites remain renderable. Scope Drift cache rows
and sync operations by authenticated user. Use a database-side conditional
save for offline reading progress: newer device-generated UTC timestamps win,
equal timestamps keep the larger `current_page`, and timestamps more than five
minutes ahead of server UTC are clamped to server `now()`. Restore the saved
page when the reader opens. Treat document removal as a soft delete so
foreign-keyed library and reading state remain intact; update both the Flutter
and admin delete flows.

## Technical Context

**Language/Version**: Dart `^3.13.2`; TypeScript for the existing admin document service.

**Primary Dependencies**: Flutter, Riverpod, `supabase_flutter ^2.9.1`, Drift `^2.35.4`, `drift_flutter`, `connectivity_plus ^7.3.2`.

**Storage**: Supabase Postgres and private `documents` Storage bucket; local Drift/SQLite cache and sync outbox.

**Testing**: `flutter_test` unit/widget tests; `flutter analyze`; Supabase SQL/RLS tests via `supabase test db`.

**Target Platform**: Existing Flutter mobile clients (Android/iOS), with remote-only behavior on Flutter Web where the native Drift executor is unavailable.

**Project Type**: Existing Flutter mobile application with a React/TypeScript administration application and Supabase backend.

**Performance Goals**: No numeric latency SLO is specified. Library hydration must use batched user-scoped reads rather than per-card requests; list rendering should continue to use lazy/scrollable Flutter widgets.

**Constraints**: Preserve Vietnamese UI conventions, existing navigation and document-card behavior, RLS ownership, offline cache/outbox behavior, and the specified latest-saved-progress conflict rule. Do not count document reading time as reading-position progress or change study-time aggregation.

**Scale/Scope**: One end-user library and its existing admin document lifecycle; no new application or service. No per-user document-count target is specified.

## Constitution Check

| Principle | Gate | Plan |
|---|---|---|
| I. Preserve product boundaries | PASS | Reuse Flutter document feature layers. Touch the admin document service only to preserve the same document lifecycle contract when an admin deletes a catalog item. |
| II. Supabase data is user-scoped | PASS | Keep `document_progress` and `reading_progress` owner-scoped; scope every local cache and outbox operation by `auth.currentUser.id`; retain and test RLS. |
| III. Specify observable behavior | PASS | The spec resolves all six clarifications and defines loading, empty, unavailable, offline, and save-failure outcomes. |
| IV. Learning metrics are defined | PASS | Reading position remains separate from activity-duration metrics; no study-time source or aggregation changes are planned. |
| V. Protect student content in AI flows | PASS | Keep AI selection on user-authorized, currently available repository results; unavailable snapshot-only entries cannot be opened or selected. |
| VI. Verify changed behavior | PASS | Add focused repository, cache, widget, conflict, and RLS tests; run targeted Flutter tests and analysis. |

No constitution violations are identified.

## Project Structure

### Documentation (this feature)

```text
specs/002-document-library/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
└── contracts/
    └── document-library-api.md
```

### Source Code (repository root)

```text
lib/features/documents/
├── data/
│   ├── datasources/
│   │   ├── document_remote_datasource.dart
│   │   ├── document_storage_datasource.dart
│   │   └── document_sync_queue.dart
│   ├── local/documents_database.dart
│   ├── models/document.dart
│   └── repositories/progress_repository.dart
├── domain/
│   ├── repositories/document_repository.dart
│   └── usecases/document_usecases.dart
└── presentation/
    ├── providers/document_providers.dart
    └── screens/
        ├── documents_screen.dart
        ├── library_screen.dart
        └── document_viewer_screen.dart

lib/features/auth/presentation/providers/auth_providers.dart
src/features/documents/documentService.ts
supabase/migrations/202611230008_document_library.sql
supabase/tests/document_library_rls.sql
test/documents/
├── support/document_library_fixtures.dart
├── data/
│   ├── document_repository_test.dart
│   └── documents_database_test.dart
│   ├── document_library_state_test.dart
│   └── reading_progress_sync_test.dart
└── presentation/
    ├── library_browse_test.dart
    ├── library_state_test.dart
    └── reader_resume_test.dart
```

**Structure Decision**: Extend existing Flutter document data/domain/presentation
layers and the existing shared repository/provider. Add one forward-only
Supabase migration and SQL policy tests. Update the existing TypeScript admin
document service only for the soft-delete operation; do not introduce a new
service or application boundary.

## Phase 0: Research

See [research.md](./research.md). The design resolves the overlapping progress
tables, offline last-write-wins behavior, account-scoped local persistence, and
the lifecycle needed to preserve unavailable favorites.

## Phase 1: Design

- [Data model](./data-model.md) defines the catalog document, user library
  state, reading progress, local account-scoped cache, and sync operation.
- [Supabase contract](./contracts/document-library-api.md) specifies
  user-scoped table access and the conditional reading-progress RPC.
- [Quickstart](./quickstart.md) defines Flutter, Drift, Supabase/RLS, and
  manual account-switch validation.

## Implementation Approach

1. Add a forward-only Supabase migration for document tombstones, library
   metadata snapshots, and conditional reading-progress saves. Preserve RLS;
   authenticated clients soft-delete documents rather than physically deleting
   rows referenced by user state.
2. Make Drift cache keys and queued mutations account-scoped. Keep each
   account's cache after logout, but only hydrate or sync rows for the active
   account. Do not infer the owner of existing unscoped local records; isolate
   those legacy records from normal reads and sync.
3. Update repository hydration to merge catalog records, user library state,
   reading progress, and cache state by document ID. A successful hydration
   that has a saved snapshot but no accessible catalog document produces one
   unavailable entry; failed hydration remains an explicit error instead.
4. Route progress writes through the conditional RPC and the local outbox.
    Keep the device-generated UTC timestamp from the original save when
    retrying; clamp timestamps more than five minutes ahead of server UTC to
    server `now()`, then compare timestamp first and `current_page` on ties.
    Only remove an outbox entry after the server confirms the operation was
    processed.
5. Build one unfiltered Library browse list from all authorized
   `repository.documents`, with exactly one card per document ID. Reuse the
   existing Documents search, course/exam tabs, subject chips, and
   document-card patterns. Favorite/download filters and indicators operate
   on this same complete list. Show progress, unavailable, and pending/error
   states distinctly.
    Disable every open/continue path for unavailable documents.
6. Update Flutter and admin deletion flows to mark documents unavailable and
   remove their Storage object without cascading away reading or favorite
   state. Keep reader routes and AI pickers constrained to currently
   accessible documents; unavailable snapshot-only entries cannot be selected.
7. Restore `reading_progress.current_page` when opening a supported document.
8. Add focused tests for repository merge/deduplication, favorites/progress
   persistence, a reader widget reopening at `reading_progress.current_page`,
   cache/outbox isolation and A→B→A restoration, newer-wins/equal-timestamp/
   future-timestamp progress conflict cases, tombstones, viewer blocking, and
   explicit save failures. Run the validation commands in
   [quickstart.md](./quickstart.md).

## Constitution Re-check

**PASS after design**: Database access remains owner-scoped and RLS-protected;
the RPC derives ownership from `auth.uid()` rather than accepting a client
owner ID. Soft deletion preserves the user's state without granting access to
unpublished content. Local cache and pending operations are partitioned by
account. The selected progress field remains distinct from activity duration.

## Complexity Tracking

None.
