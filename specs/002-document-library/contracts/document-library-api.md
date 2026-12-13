# Document Library Data Contract

The Flutter app uses the authenticated Supabase session for all remote
requests. No service-role key or cross-account lookup is permitted.

## `documents` catalog

- **Read**: Existing `documents` select policy remains the authority for
  published shared content and the signed-in user's private documents.
- **Active list**: Exclude rows with `deleted_at IS NOT NULL`; shared content
  must also be published. Never broaden document RLS to expose tombstones to
  learners.
- **Delete**: Authenticated Flutter/admin clients update `deleted_at` and set
  `is_published = false`; they do not hard-delete a referenced row. Remove the
  Storage object through the existing private bucket workflow. Restrict
  authenticated hard delete so cascade behavior cannot erase user state.
- **Unavailable item**: The library renders the title/subject/category
  snapshot from the current user's `document_progress` row and disables
  document and file access.

## `document_progress` user state

- **Select/upsert**: `owner_id` must equal `auth.uid()`.
- **Conflict key**: `(owner_id, document_id)`.
- **State**: `is_saved`, `is_downloaded`, and title/subject/category snapshots
  are account-specific. The existing `progress` field is not authoritative
  for reader position.
- **Failure**: Return database errors to the repository/UI. Offline local
  state may be displayed as pending, but not as confirmed remote persistence.

## `reading_progress` read and save

- **Read**: Select only rows with `user_id = auth.uid()`.
- **Save**: Call the authenticated `save_reading_progress` RPC rather than
  direct client upsert.
- **Inputs**:

  | Parameter | Type | Meaning |
  |---|---|---|
  | `p_document_id` | `uuid` | Document being read. |
  | `p_current_page` | `integer` | Current page, nonnegative and clamped to known total. |
  | `p_total_pages` | `integer` | Known total, or 0 when unknown. |
  | `p_saved_at` | `timestamptz` | Original UTC time the progress was saved, including for retries. |

- **Ownership**: Derive `user_id` from `auth.uid()` in the function; do not
  accept a user ID from the client. Keep the function invoker-scoped and retain
  the existing row-level checks for owner and document access.
- **Conflict behavior**: Clamp `p_saved_at` to server UTC `now()` when it is
  more than five minutes ahead of server time. Insert if absent. On conflict,
  a newer timestamp wins; for equal timestamps, the larger
  `p_current_page` wins. An older timestamp or exact timestamp/page tie is a
  processed no-op, not an error and not an overwrite.
- **Return**: Return the current authoritative row (or equivalent
  accepted/current result) so the client can reconcile local state and remove
  the outbox event.

## Local persistence

- Drift cache reads require both the active account ID and document ID.
- Pending sync reads require the active account ID; never replay another
  account's rows after account switching.
- Logout stops account-specific listeners and clears in-memory repository
  state but does not delete that account's local cache.
- Unscoped legacy rows use a non-user sentinel and are not exposed or synced.
