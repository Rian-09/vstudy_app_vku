# Feature Specification: User Document Library

**Feature Branch**: `002-document-library`
**Created**: 2026-11-23
**Status**: Draft
**Input**: User request to show database documents using the designed UI, save
favorites, and preserve reading progress so users can continue later.

## Clarifications

### Session 2026-11-23

- Q: Which filters and document-card layout should the library use? → A: Use all authorized documents from `repository.documents` in one browse list; reuse title search, course/exam tabs, subject chips, and document cards. Favorites and downloads are filters and state markers on that same list; show reading progress.
- Q: When offline reading progress differs across devices, which update should be kept after sync? → A: "Latest save" means the device-generated UTC timestamp; newer timestamps win. If timestamps are equal, the larger `current_page` wins. Clamp a timestamp more than five minutes ahead to the server's current UTC time before comparing. Assume device clocks are roughly correct.
- Q: Where should downloaded but non-favorited documents appear in the library? → A: Include favorites and downloads in one list, with their states shown separately.
- Q: What should happen to cached private documents when a user signs out? → A: Keep them in an account-isolated cache and restore them only after that account signs in again.
- Q: How should a document available through both the shared catalog and the user's private library appear? → A: Show one card per document ID and combine its availability sources.
- Q: What should users see when a favorited document becomes unavailable? → A: Show it as unavailable, prevent opening it, and preserve favorite and reading-progress state.

## User Scenarios & Testing

### User Story 1 - Browse and open available documents (Priority: P1)

As a learner, I want the document library to show documents I am allowed to
read so I can open a selected document.

**Why this priority**: Reading documents is a primary user activity and a
source for AI and learning statistics.

**Independent Test**: Sign in, load the library, verify that it contains all
authorized documents, search/filter that same list, open a published catalog
document, and verify that another user's private document is not shown.

**Acceptance Scenarios**:

1. **Given** published documents are available, **When** the user opens the
   library, **Then** its single browse list contains every document returned
   by `repository.documents` that the user is authorized to access, with one
   card per document ID, and follows the approved document UI. Favorite and
   download filters and state markers operate on this same list.
2. **Given** a document is private to the current user, **When** the owner
   opens the library, **Then** the owner can see and open it.
3. **Given** the catalog is empty or fails to load, **When** the user opens
   the library, **Then** the UI shows an explicit empty or error state.

### User Story 2 - Save a favorite and resume reading (Priority: P1)

As a learner, I want to favorite a document and resume it at my last saved
reading position.

**Why this priority**: Favorites are the source list for AI document features,
and reading progress supports Home's continue-reading shortcut.

**Independent Test**: Favorite a document, read part of it, leave, reopen the
library, and verify favorite and progress state.

**Acceptance Scenarios**:

1. **Given** a document is not favorited, **When** the user favorites it,
   **Then** it appears in the user's favorites and remains so after
   re-authentication.
2. **Given** `reading_progress.current_page` has been saved for a document,
   **When** the user opens or reopens it, **Then** the reader loads that saved
   page and opens at that page while displaying progress.
3. **Given** the user removes a favorite, **When** the library reloads,
   **Then** the document is no longer marked as favorite but its reading
   progress is preserved.

## Edge Cases

- An unpublished or deleted favorite remains listed as unavailable; opening is
  disabled, but favorite and reading-progress state are preserved.
- A document has no known page count or the reader cannot determine a page.
- Network access is lost while saving progress or favorite state.
- Private documents remain cached after sign-out, but must be unavailable to
  other accounts and restored only when the same account signs in again.
- A document is available through both the catalog and the user's private
  library; it must appear only once for the same document ID.
- Offline progress updates for the same document conflict across devices:
  newer device-generated UTC timestamps win; on equal timestamps, the larger
  `current_page` wins; a timestamp more than five minutes ahead of server UTC
  is clamped to server `now()` before comparison.

## Requirements

### Functional Requirements

- **FR-001**: The library MUST display database documents the signed-in user
  is authorized to access from the full `repository.documents` collection,
  using the existing Documents screen's title search, course/exam tabs, subject
  chips, and document cards, with exactly one card per document ID. The browse
  list MUST NOT be limited to favorites or downloads; those filters operate on
  the same complete authorized list.
- **FR-002**: Users MUST be able to add and remove a document from their
  favorites.
- **FR-003**: Favorite state MUST be specific to the signed-in user and
  persist across sessions.
- **FR-004**: The reader MUST save reading position and progress when the
  document supports progress measurement. "Latest save" MUST use the
  device-generated UTC timestamp: a newer timestamp wins, and equal timestamps
  resolve to the larger `current_page` (an exact tie leaves the stored row
  unchanged). Before comparison, the server MUST clamp an incoming timestamp
  more than five minutes ahead of server UTC `now()` to `now()`. This assumes
  device clocks are roughly correct.
- **FR-005**: Users MUST be able to continue an unfinished document from its
  saved position.
- **FR-006**: Removing a favorite MUST NOT erase reading progress.
- **FR-007**: Private document rows and file contents MUST remain inaccessible
  to other users. Cached private files MUST remain isolated by account after
  sign-out and become available only when that same account signs in again.
- **FR-008**: Loading, empty, and save-failure states MUST be explicit; failed
  saves MUST NOT appear as confirmed server persistence.
- **FR-009**: AI document pickers MUST be able to query the current user's
  favorites without exposing documents outside that user's access.
- **FR-010**: The full authorized browse list MUST display favorite and
  download state separately and allow independent favorite/download filters.
  Applying or clearing a filter MUST NOT create a separate list or remove
  documents from the unfiltered browse list.
- **FR-011**: A document available through both the shared catalog and the
  user's private library MUST appear once per document ID.
- **FR-012**: If a favorited document is unpublished or deleted, the library
  MUST show it as unavailable, prevent opening it, and preserve favorite and
  reading-progress state.

### Key Entities

- **Catalog document**: A document managed in the shared catalog and
  available according to its publication and access state.
- **User document library entry**: A user's favorite/download state for a
  document.
- **Reading progress**: The user's last position and measured completion for
  a document.

## Success Criteria

### Measurable Outcomes

- **SC-001**: Favorite and reading-progress state remain correct after leaving
  and reopening the app.
- **SC-002**: A user can resume every supported in-progress document from its
  saved position.
- **SC-003**: A signed-in user cannot retrieve another user's private
  documents or user-library state.
- **SC-004**: A failed favorite/progress save is communicated as a failure,
  not shown as confirmed persisted state.

## Assumptions

- Published admin-managed documents are shared catalog content.
- A user's uploaded/private document remains private unless explicitly
  published through an approved workflow.
- The existing `documents`, `document_progress`, and `reading_progress`
  records are the starting data model; the plan must reconcile their
  overlapping progress/favorite fields.

