# Research: Study Goals and Time Tracking

## 1. Prevent duplicate learning time

- **Decision:** Give every locally originated event a stable
  `client_event_id`; enforce uniqueness per user in Supabase and upsert during
  synchronization. Aggregate by event identity, not by summing local and remote
  copies.
- **Rationale:** Retries and local/remote hydration would otherwise count the
  same reading or quiz interval twice.
- **Alternatives considered:** Time-window deduplication was rejected because
  it can merge distinct valid sessions.

## 2. Use one canonical source for reading and quiz time

- **Decision:** Keep bounded reading and quiz active intervals in
  `study_sessions` using its existing `read`/`quiz` activity types and add an
  optional `quiz_attempt_id` link for quiz intervals. Keep quiz score and
  answer data in `quiz_attempts`; its duration is not added separately.
- **Rationale:** This makes each active interval the single counted event and
  allows a quiz to split around background periods and local midnight.
- **Alternatives considered:** Adding `quiz_attempts.duration_seconds` to
  reading intervals would double count quiz duration; a separate event ledger
  would duplicate existing ownership and lifecycle structures.

## 3. Separate foreground and learning metrics

- **Decision:** Keep `StudySessionService` for general foreground intervals,
  add account-synchronized foreground rows, and exclude them from learning
  totals.
- **Rationale:** The constitution and specification distinguish foreground,
  reading, and quiz metrics.
- **Alternatives considered:** Counting foreground time was rejected because
  app navigation and other non-learning foreground use would inflate progress.

## 4. Store per-date goals

- **Decision:** Add `daily_learning_goals(user_id, goal_date, goal_minutes)`
  with unique `(user_id, goal_date)`.
- **Rationale:** This implements separately configurable goals for each local
  date and account synchronization.
- **Alternatives considered:** A repeated default goal was rejected because it
  cannot represent per-date configuration.

## 5. Offline behavior and midnight

- **Decision:** Queue failed writes locally with stable ids, show pending
  synchronization, and flush on reconnect/auth lifecycle. Store each active
  reading/quiz interval as a bounded `study_sessions` row; split any interval
  that crosses local midnight and aggregate overlaps with each local day.
- **Rationale:** This preserves data and makes cross-date totals deterministic.
- **Alternatives considered:** Assigning the whole session to start or end date
  was rejected because it overstates one day.
