# Learning Goals and Activity Contract

The feature uses existing Supabase table access rather than a public HTTP API.

## Daily goal upsert

```text
from('daily_learning_goals').upsert({
  'user_id': currentUser.id,
  'goal_date': 'YYYY-MM-DD',
  'goal_minutes': value,
}, onConflict: 'user_id,goal_date')
```

## Reading session upsert

```text
from('study_sessions').upsert({
  'user_id': currentUser.id,
  'client_event_id': stableEventId,
  'document_id': documentId,
  'quiz_attempt_id': null,
  'subject': subject,
  'started_at': utcStartedAt,
  'ended_at': utcEndedAt,
  'duration_minutes': activeWholeMinutes,
  'activity_type': 'read',
}, onConflict: 'user_id,client_event_id')
```

## Quiz attempt and active intervals

Reuse `quiz_attempts` and `attempt_answers` for result data. For each bounded
active quiz interval, upsert one `study_sessions` row with
`activity_type: 'quiz'`, the attempt's `quiz_attempt_id`, and a stable
`client_event_id`. The interval rows are the only quiz time included in daily
learning totals; do not add `quiz_attempts.duration_seconds` a second time.
Keep the attempt UUID stable for retries.

## Foreground session upsert

```text
from('app_foreground_sessions').upsert({
  'user_id': currentUser.id,
  'client_event_id': stableEventId,
  'started_at': utcStartedAt,
  'ended_at': utcEndedAt,
  'duration_seconds': activeSeconds,
}, onConflict: 'user_id,client_event_id')
```

## Read contract

Home and Statistics must call the same progress aggregation service for:
date-specific goal, reading, quiz, foreground, and pending sync status.
