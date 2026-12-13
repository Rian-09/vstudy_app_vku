# Research: User Document Library

## Decisions

### 1. Keep the existing tables, but assign each one a single source of truth

**Decision**: Use `reading_progress` as the authoritative source for page
position, completion percentage, and finished state. Use `document_progress`
for user-specific favorite/download state and a metadata snapshot. Keep its
existing `progress` column only as a compatibility field; do not merge it over
`reading_progress` during hydration.

**Rationale**: The current Flutter code already reads page and percentage
values from `reading_progress`, while `document_progress` carries favorite
and download flags. Treating both progress columns as writable authorities
allows stale values to overwrite the position the reader actually saved.

**Alternatives considered**:

- Move all reading fields into `document_progress`: rejected because it
  requires replacing existing reading-progress queries and changes the
  semantics of the table used by the current reader.
- Continue merging whichever table was fetched last: rejected because request
  order is not a valid conflict rule.

### 2. Make last-saved progress updates conditional in Postgres

**Decision**: Persist the save timestamp in `reading_progress.last_opened_at`
and write through a small authenticated Postgres RPC. The RPC derives the
owner from `auth.uid()`, clamps a timestamp more than five minutes ahead of
server UTC to server `now()`, then performs an upsert ordered by
`(last_opened_at, current_page)`. A newer timestamp wins; when timestamps are
equal, the larger page wins; an exact tie is a processed no-op. Keep the
original device-generated UTC save timestamp in the offline outbox when
retrying.

**Rationale**: Supabase Dart `upsert` accepts conflict columns and duplicate
handling, but does not expose a conditional `WHERE` for the conflict update.
A client-side read-then-upsert can race with another device. A single database
statement provides the required compare-and-save behavior while retaining the
existing `(user_id, document_id)` key.

**Alternatives considered**:

- Plain client upsert: rejected because a delayed offline update can overwrite
  a newer remote position.
- Fetch, compare, then upsert from Flutter: rejected because two devices can
  race between the read and write.
- Replace `reading_progress` with a new table: rejected because its current
  schema and repository already express the reading-position contract.

The timestamp reflects the saving device's UTC wall clock. The five-minute
future clamp prevents a materially future timestamp from dominating remote
state, but cannot reconstruct chronology for offline updates from devices
whose clocks are wrong by less than that threshold. The product assumption is
that device clocks are roughly correct.

### 3. Use tombstones for documents referenced by user state

**Decision**: Add nullable `documents.deleted_at`. Flutter and admin delete
flows set it and clear `is_published` instead of physically deleting the row;
they remove the private Storage object separately. Exclude tombstones from
learner document results and block reader access. Preserve the document
foreign key, `reading_progress`, and `document_progress` records. Store title,
subject, and category snapshots in `document_progress` so an unavailable
favorite can still be displayed after it becomes unpublished or deleted.
Authenticated client roles must not retain a hard-delete path that can cascade
away this state.

**Rationale**: Both existing progress tables reference `documents` with
`ON DELETE CASCADE`. A hard delete therefore destroys exactly the state the
spec requires to preserve. A tombstone keeps those records addressable without
exposing the document or its file.

**Alternatives considered**:

- Remove or relax foreign keys and retain orphan document IDs: rejected
  because it creates orphan data and weakens referential integrity.
- Copy all reading progress into local snapshots only: rejected because it
  would not survive device changes or re-authentication.

### 4. Partition local cache and outbox by authenticated account

**Decision**: Include the active `owner_id` in every Drift cached-document
row and sync operation. Use `(owner_id, document_id)` as the local cache key,
filter every read and sync by the authenticated user, and clear in-memory
repository state on logout/account change without deleting that user's cache.
Tag pre-existing rows and operations that have no provable owner with a
reserved legacy owner value; never expose or sync those rows automatically.

**Rationale**: The current local document table is keyed only by document ID,
and pending operations have no owner. Filtering only at the UI is insufficient:
an account switch could return cached bytes or submit another account's
pending favorite update. Drift schema changes require an explicit versioned
migration; the existing database is version 4.

**Alternatives considered**:

- Clear all cached documents at logout: rejected because the clarified
  behavior requires restoring the same account's cache after sign-in.
- Assign old unscoped rows to whichever account logs in after upgrade:
  rejected because the app cannot prove which account created those rows.

### 5. Reuse the current Flutter data and UI boundaries

**Decision**: Keep `DocumentRepository` as the merge point for catalog,
library, progress, cache, and availability state. Reuse the existing
Documents-screen title search, course/exam tabs, subject chips, and document
cards in the library. Keep AI pickers on the same authorized repository
results and exclude unavailable snapshot-only entries.

**Rationale**: This preserves the current feature boundaries and gives Home,
Statistics, the library, and AI selection consistent document state without
adding another data service.

**Alternatives considered**:

- Add a separate library repository and duplicate document state: rejected
  because mutations and list results could diverge from the existing
  repository.

## Security and Migration References

- Supabase documents RLS as database-enforced row filtering and requires both
  grants and policies to be reviewed; policies alone do not revoke table
  privileges. The guide recommends SQL policy tests with `supabase test db`:
  [Row Level Security](https://supabase.com/docs/guides/database/postgres/row-level-security).
- Supabase Dart `upsert` exposes `onConflict` and `ignoreDuplicates`, but no
  conditional conflict-update predicate:
  [Flutter upsert reference](https://supabase.com/docs/reference/dart/upsert).
- Drift requires versioned schema migrations when the table schema changes
  and provides migration tooling and tests:
  [Drift migrations](https://drift.simonbinder.eu/migrations/).

## Remaining Assumptions

- The UTC wall clock on each device is sufficiently accurate for the
  specified last-saved conflict rule; timestamp ordering cannot correct an
  offline device clock that is materially wrong.
- Existing remote schema and policies are applied through a new forward-only
  migration; no deployed migration is edited.
- A one-time upgrade can leave legacy unscoped local cache/outbox rows
  isolated under a reserved owner rather than guessing ownership. Those old
  cache entries may need to be downloaded again under the account-scoped
  schema.
