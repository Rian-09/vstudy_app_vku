# Home and Statistics Data Contract

## Consumers

- Flutter Home (`lib/core/presentation/screens/home/`).
- Flutter Statistics, Goals, and day-detail screens (`lib/features/progress/presentation/`).

## Auth and ownership

- Requests use the current Supabase Auth session; clients never pass a trusted owner ID to authorize a query.
- Personal rows are queried with `user_id = auth.uid()` or their existing owner policy. RLS remains the authority.
- Local caches/outbox records are partitioned by user ID. On logout/account change, clear the old account's in-memory dashboard state before loading a new identity.

## Dashboard read behavior

1. Load saved goal and qualifying study duration for the current local day from existing progress synchronization.
2. Load at most five unfinished items, sorted by descending `lastUpdatedAt`; use their persisted progress when opening the existing route.
3. If no unfinished/personal history exists, query only published/authorized documents sorted by `download_count` descending and stable publication/create time. Label these as popular recommendations, never as personal activity.
4. Load up to three future, non-completed schedule/deadline entries ordered by start/due time from the existing schedule repository.
5. Load foreground activity intervals for the requested statistics period, deduplicated with pending local outbox events by `client_event_id`.

## Activity duration semantics

- `learningDuration`: sum of user-owned qualifying read/quiz/AI intervals under the shared activity aggregation rules; this is the goal numerator.
- `foregroundDuration`: elapsed union of foreground intervals; it is not added to learning duration.
- `breakdown`: reading, quiz, AI, and other foreground seconds; each second is allocated at most once and category totals must not exceed foreground total.
- Existing event values `qa` and `summary` map to display category AI.
- Persist intervals in UTC; group/render using local period boundaries.

## UI states and navigation

- Loading, valid empty, and failed reads are distinct states. A failed request must not be converted to zero/sample analytics.
- Opening an activity item navigates to its existing viewer/player with progress restoration.
- Tapping total activity opens duration details for the same user and period, formatted in hours/minutes/seconds as appropriate.
- Statistics retains its current week/month/semester layout and displays empty/unavailable state for unsupported or absent data.

## Schema changes

No schema change is assumed by this contract. Any proven data gap requires a reviewed additive migration, authenticated-user RLS, idempotent event identity, and database integration tests before implementation.
