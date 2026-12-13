# Quickstart: Document Library Validation

## Prerequisites

- Flutter SDK compatible with Dart `^3.13.2`.
- Dependencies restored with `flutter pub get`.
- A local Supabase project and authenticated test accounts A and B.
- At least one published shared document and one private document owned by
  account A.
- Supabase migrations and `document_library_rls.sql` applied only to the
  local test database. `supabase db reset` is destructive to that local
  database; do not point it at staging or production.

## Build and Test

```powershell
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter test test\documents
flutter analyze
npm run build
supabase start
supabase db reset
supabase test db
```

Run the Supabase commands only when the Supabase CLI is installed and the
project is configured for a local instance. The Drift generation command is
needed when the database schema changes; omit it for UI-only iterations.
The focused reader-resume and conflict-resolution checks can be run alone:

```powershell
flutter test test\documents\presentation\reader_resume_test.dart
flutter test test\documents\data\reading_progress_sync_test.dart
flutter test test\documents\presentation\library_state_test.dart
```

## Acceptance Scenarios

1. **Catalog and filtering**: Sign in as A. Open the library and verify the
   unfiltered list contains every document returned by `repository.documents`
   that A may access. Search by title, switch course/exam tabs, select a subject
   chip, and filter favorites/downloads. Clearing filters restores the same
   complete list; each document ID still has one card.
2. **Favorite and resume**: Favorite a document, read to a known page, leave
   and reopen it. The favorite and saved position remain. Remove the favorite;
   the reading position remains.
3. **Shared/private deduplication**: Make a document reachable through both
   catalog and library sources. The library displays one card for its ID and
   combines availability and account state.
4. **Account isolation and restoration**: As A, cache a private document,
   save progress and a favorite, then create a pending offline favorite update.
   Sign out A and sign in as B. B cannot see or open A's cache, progress, or
   favorite and cannot sync A's outbox. Sign out B and sign A back in; A's
   cached document, progress, favorite, and pending outbox are restored.
5. **Offline progress conflict**: Verify that a newer device-generated UTC
   timestamp wins over an older queued update. For equal timestamps, verify
   that the larger `current_page` wins (and a lower/equal page does not
   replace it). Submit a timestamp more than five minutes ahead of server UTC
   and verify the RPC clamps it to server `now()` before comparing.
6. **Unavailable favorite**: Favorite and partially read a shared document,
   then unpublish/delete it through the admin flow. The library retains one
   unavailable card and progress, disables open/continue, and cannot return a
   signed URL for it.
7. **Failure state**: Make a favorite/progress write fail. The UI shows
   pending or an explicit error and does not report confirmed remote
   persistence.

## Expected Results

- Targeted Flutter tests pass and `flutter analyze` reports no issues.
- SQL tests prove that account A cannot read or mutate account B's
  `document_progress` or `reading_progress`, and that stale progress updates
  cannot replace newer ones.
- A successful library hydration produces no duplicate document IDs; a failed
  hydration remains an error rather than synthesizing unavailable cards.
- Reopening a supported document restores the saved `current_page`.
- No migration or validation command weakens RLS or reads local cache without
  the active account ID.
