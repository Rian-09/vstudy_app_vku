# Data Model: Home and Learning Statistics

This feature derives a dashboard snapshot from existing user-owned records. It should not persist a second copy of totals unless implementation research shows a necessary durable aggregate.

## Dashboard Snapshot

| Field | Type | Source | Rules |
|---|---|---|---|
| userId | UUID | Supabase Auth | Required; every personal query and local cache is scoped to this identity. |
| goalMinutes | integer? | `daily_learning_goals` | Null when no goal exists; do not substitute a displayed goal as persisted data. |
| qualifyingStudySeconds | integer | `study_sessions` | Includes `read`, `quiz`, `qa`, and `summary`; clipped to the requested period and deduplicated by `client_event_id`. |
| totalForegroundSeconds | integer | `app_foreground_sessions` plus active local session | Union duration of intervals while the app is foregrounded, clipped to the requested period. Overlap counts once. |
| activityBreakdown | list of `ActivityDuration` | Foreground intervals + qualifying study intervals | Categories: reading, quiz, AI, other. Every foreground second is attributed to at most one category; “other” is the unclassified remainder. |
| quickAccessItems | list of `HomeActivityItem` | `reading_progress`/`document_progress`, quiz session progress, recent activity | At most five unfinished entries, sorted by most recently updated. Empty when no history and catalogue fallback unavailable. |
| popularFallbackItems | list of `StudyDocument` | Published/authorized document catalogue | Used only when no personal unfinished/history item exists; sorted by popularity (`download_count`) with stable tie-breaker (latest published/created). Must not claim the user read these. |
| upcomingItems | list of `CalendarEvent` | Authenticated schedule/deadline repository | Non-completed items with future start/due time; chronological ordering. Current Home preview displays at most three. |
| statisticsPeriod | enum | Presentation state | Week, month, semester. Queries and aggregates use a consistent local calendar boundary. |
| statisticValue | number? | User-owned activity/attempt/progress rows | Null/unavailable or zero according to metric semantics; never use sample constants for missing real data. |
| dataState | loading/ready/empty/error | Repository operation | Errors remain distinguishable from a valid empty period. |

## ActivityDuration

- `activityType`: `read`, `quiz`, `ai`, or `other`.
- `durationSeconds`: non-negative integer in the selected period.
- AI combines `qa` and `summary` source types for display, while source records retain the original type.
- Foreground total and breakdown are computed from clipped interval unions. When activity intervals overlap, apply deterministic allocation (most specific active study interval first; stable tie-break by start time then event ID); assign unclassified foreground to `other`.
- Study-goal progress is computed from qualifying study intervals and is not replaced by total foreground time.
- UTC timestamps are persisted; display/day grouping uses the user's local calendar day. Tests must cover intervals crossing midnight and DST/day-boundary changes where supported.

## HomeActivityItem

- `itemType`: document or quiz.
- `itemId`: stable document/quiz identifier.
- `title`: item title from the authorized source.
- `lastUpdatedAt`: timestamp used for recent ordering.
- `progress`: current page/total page or answered/total question as available.
- `resumeTarget`: route argument that restores the existing document/quiz context.
- Only unfinished content is in the resume list. A completed attempt is history, not unfinished quiz progress.
- If no unfinished item exists but personal history does, show the most recent personal item. If no history exists, use popular published-document recommendation fallback.

## Existing Persistence

- `study_sessions`: `user_id`, `client_event_id`, `activity_type`, `started_at`, `ended_at`, plus applicable document/attempt/subject references.
- `app_foreground_sessions`: `user_id`, `client_event_id`, `started_at`, `ended_at`, and duration; owner RLS and idempotent unique event identity.
- `daily_learning_goals`: `user_id`, local `goal_date`, and `goal_minutes`.
- Document/quiz progress and attempts remain in their existing user-scoped sources. Verify a durable resumable quiz state exists; otherwise add an owner-scoped draft-progress entity only after confirming migration needs.
- Schedule/deadline rows are read through the existing schedule repository and RLS; seeded `CalendarService` examples are never dashboard data.

## Relationships

- Auth user 1:N foreground sessions, study sessions, goals, document progress, quiz progress, quiz attempts, and schedule items.
- Study session optionally relates to a document, quiz attempt, or subject; category attribution uses the event type and interval.
- Dashboard snapshot is a derived projection and has no independent persistence identity.
