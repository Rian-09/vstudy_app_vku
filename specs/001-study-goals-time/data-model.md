# Data Model

## DailyLearningGoal

| Field | Type | Rules |
|---|---|---|
| `user_id` | UUID | Required; equals `auth.uid()` |
| `goal_date` | DATE | Local user calendar date |
| `goal_minutes` | INTEGER | `30..240` |
| Unique key | `(user_id, goal_date)` | One target per date/account |

## StudyActivitySession

Reading and quiz active intervals use `public.study_sessions`. A quiz attempt
may produce multiple bounded session rows when the app is backgrounded or the
user pauses and resumes.

| Field | Type | Rules |
|---|---|---|
| `id` | UUID | Server record identity |
| `client_event_id` | TEXT | Required stable offline id; unique per user |
| `user_id` | UUID | Required; equals `auth.uid()` |
| `activity_type` | TEXT | `read` or `quiz`; both contribute once |
| `quiz_attempt_id` | UUID nullable | References an attempt owned by the same `user_id`; null for reading or attempts without a persisted result |
| `started_at` | TIMESTAMPTZ | UTC storage |
| `ended_at` | TIMESTAMPTZ nullable | Existing open rows may remain null; countable intervals must end after start |
| `duration_minutes` | INTEGER | Existing stored summary; interval timestamps are authoritative for aggregation |

## QuizAttempt

Quiz sessions use `public.quiz_attempts`:

| Field | Type | Rules |
|---|---|---|
| `id` | UUID | Stable attempt identity |
| `owner_id` | UUID | Required; equals `auth.uid()` |
| `started_at` | TIMESTAMPTZ | UTC storage |
| `completed_at` | TIMESTAMPTZ | UTC storage |
| `duration_seconds` | INTEGER | Attempt summary; not independently added to learning totals |

## AppForegroundSession

Separate from learning totals:

| Field | Type | Rules |
|---|---|---|
| `id` | UUID | Server record identity |
| `client_event_id` | TEXT | Required stable offline id; unique per user |
| `user_id` | UUID | Required; equals `auth.uid()` |
| `started_at` | TIMESTAMPTZ | UTC storage |
| `ended_at` | TIMESTAMPTZ | Must be after start |
| `duration_seconds` | INTEGER | Active foreground time only |

## Aggregation Rules

- Learning time = bounded `study_sessions` intervals whose
  `activity_type` is `read` or `quiz`; foreground rows and
  `quiz_attempts.duration_seconds` are excluded from this sum.
- Merge local and remote copies by stable event identity; never add both copies.
- Split every reading or quiz interval at local midnight and sum each day's
  overlap. Background time is excluded because each row is one active interval.
- Keep quiz results and attempt duration in `quiz_attempts`, but do not count
  that duration separately from its active interval rows.
- Sum interval seconds first and normalize to whole minutes once per date.
