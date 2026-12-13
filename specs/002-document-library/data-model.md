# Data Model: User Document Library

## Entities and Sources of Truth

### Catalog document

Existing table: `public.documents`.

| Field | Type | Rules |
|---|---|---|
| `id` | `uuid` | Stable identity used to deduplicate all document sources. |
| `user_id` | `uuid?` | Owner of a private upload; null for shared catalog content. |
| `title`, `subject`, `category`, `file_path`, `file_type`, `page_count` | Existing metadata | Hydrated only when allowed by document RLS. |
| `is_published` | `boolean` | Shared documents are readable only while published. |
| `deleted_at` | `timestamptz?` | New soft-delete marker. A non-null value means unavailable and not openable. |

Availability is computed from an authorized document row: a row is available
only when it is not deleted and the signed-in user is permitted to read it.
Unpublishing or deleting a catalog document must not expose its metadata or
file to learners. A successful library hydration can still render the
user-scoped `document_progress` snapshot when the document is no longer
available.

### User document library state

Existing table: `public.document_progress`.

Primary key remains the existing row ID; enforce one state row per
`(owner_id, document_id)`.

| Field | Type | Rules |
|---|---|---|
| `owner_id` | `uuid` | Must equal `auth.uid()` under RLS. |
| `document_id` | `uuid` | References the retained document/tombstone row. |
| `is_saved` | `boolean` | Favorite state for this account. |
| `is_downloaded` | `boolean` | Account-level library/download intent; local bytes are determined separately. |
| `document_title_snapshot` | `text` | Required after migration backfill; refreshed on a successful favorite/library update. |
| `document_subject_snapshot` | `text` | Snapshot for rendering unavailable entries and subject filtering. |
| `document_category_snapshot` | `text` | Snapshot for course/exam filtering. |
| `updated_at` | `timestamptz` | Timestamp for the most recent accepted library-state update. |
| `progress` | Existing numeric field | Legacy compatibility only; not authoritative for reader position. |

The migration backfills snapshot fields from existing document rows before
making them required. Removing a favorite sets `is_saved = false`; it does not
delete the row or reading progress. A row is retained while either library
state or reading progress needs it.

### Reading progress

Existing table: `public.reading_progress`.

Unique key: `(user_id, document_id)`.

| Field | Type | Rules |
|---|---|---|
| `user_id` | `uuid` | Must equal `auth.uid()` under RLS and is derived server-side by the save RPC. |
| `document_id` | `uuid` | References `documents`; tombstones retain the referenced row. |
| `current_page` | `integer` | `>= 0`; clamp to `total_pages` when that count is known. |
| `total_pages` | `integer` | `>= 0`; unknown page count is represented by 0. |
| `percent` | `numeric(5,2)` | `0..100`; 0 when total pages are unknown. |
| `is_finished` | `boolean` | True only when a known positive total is reached. |
| `last_opened_at` | `timestamptz` | Canonical save timestamp, captured in UTC and used for last-write-wins comparison. |

`reading_progress` is the only authoritative remote source for resume position
and completion. The RPC first clamps an incoming device-generated timestamp to
server UTC `now()` when it is more than five minutes in the future. It then
compares the timestamp: a newer timestamp wins; equal timestamps resolve to
the larger `current_page`; an older timestamp or an exact timestamp/page tie
leaves the stored row unchanged. A no-op is still a processed operation, and
the client refreshes the authoritative row. This rule assumes device clocks
are roughly correct.

### Local cached document

Existing Drift table: `CachedDocuments` in `DocumentsDatabase`.

| Field | Type | Rules |
|---|---|---|
| `ownerId` | `text` | Authenticated account ID; required for all new rows. |
| `id` | `text` | Remote document ID. |
| `filePath`, `bytes`, metadata | Existing local fields | Accessible only through an `(ownerId, id)` lookup for the active account. |
| Primary key | `(ownerId, id)` | Same remote document may have separate account-local cache records. |

The Drift schema version must be incremented and its generated companion
updated. Legacy rows with no verifiable owner receive a reserved owner value
that cannot match a Supabase user ID; they are not returned by normal queries
and are never opened or synced automatically.

### Sync operation

Existing Drift table: `DocumentSyncOperations`.

Add required `ownerId` and index/filter pending operations by
`(ownerId, status, updatedAt)`. A reading-progress payload contains the
document ID, page values, calculated percent/finished values, and original
UTC save time. A library-state payload contains the document ID, favorite and
download state, and metadata snapshot. Sync only operations belonging to the
active account. Failed network operations remain pending with retry state and
must remain visibly pending or failed in the UI rather than appearing as
confirmed server persistence.

## Client Merge and State Transitions

1. Fetch authorized, non-deleted catalog rows and the current user's library
   and reading-progress rows.
2. Index each result by document ID. Merge shared/private availability and
   per-user state into one `StudyDocument`/library item per ID.
3. If hydration succeeds but a library row has no accessible catalog row,
   render its metadata snapshot as unavailable. If hydration fails, show the
   explicit load error; do not convert the failure into an unavailable
   tombstone.
4. Merge local download/cache state only from rows whose `ownerId` equals the
   active account. Keep `is_downloaded` distinct from the current device's
   actual cached-byte availability.
5. Disable open and continue actions for unavailable documents, even if a
   local byte cache exists.
6. On offline mutations, persist an owner-scoped outbox event with its
   original device-generated UTC save timestamp. On reconnect, process that
   account's events and use the RPC's future-time clamp and
   timestamp/`current_page` comparison for reading progress.
7. On logout or account change, clear repository memory and stop account-bound
   listeners, but retain each account's own cache and queued operations.

## Validation Rules

- Document ID is the merge/deduplication key; never produce two library cards
  for the same ID.
- A favorite/library mutation must include the authenticated owner and a
  metadata snapshot; RLS must reject another account's row.
- `current_page` and `total_pages` cannot be negative; when total pages are
  known, current page cannot exceed total pages.
- Completion percentage is bounded to 0–100 and is derived from page values
  when the reader has a known page count.
- A stale offline progress update must not overwrite a later saved update.
- Equal save timestamps use the larger `current_page`; an exact timestamp and
  page tie leaves the stored row unchanged.
- A timestamp more than five minutes ahead of server UTC is clamped to server
  `now()` before conflict comparison.
- A soft-deleted/unpublished document is unavailable regardless of whether
  its bytes remain in local cache.
- A save failure is surfaced as pending/error and is not labeled as confirmed
  remote persistence.
