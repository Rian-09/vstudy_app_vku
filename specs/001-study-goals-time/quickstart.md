# Quickstart Validation

## Prerequisites

- Supabase configured and migrated.
- Signed-in test account.
- Tables include goal, foreground, and stable event ids.

## Validation Scenarios

1. Set today's goal in Statistics and verify Home uses the same goal and minutes.
2. Set a future date goal and verify it does not affect another date.
3. Read a document, end it, retry synchronization, and verify it appears once.
4. Complete a quiz and repeat hydration; verify no duplicate minutes.
5. Start a reading or quiz active interval before midnight and end it after
   midnight; verify the active duration is split across both local dates.
6. Background the app and verify foreground pause time is excluded from learning.
7. End an activity offline, see pending status, reconnect, and verify one
   remote event.
8. Sign in with a second account and verify isolation.

## Targeted Commands

```powershell
flutter test test/progress test/documents test/quiz
flutter analyze
```
