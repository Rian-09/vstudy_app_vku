# Research: Personalized Home and Learning Statistics

## Current implementation evidence

- Home is `lib/core/presentation/screens/home/home_screen.dart`; it already reads goal progress from `StatsService`, currently chooses at most one active quiz/reading item, then falls back to the first quiz/document. The fallback can therefore imply personal progress that does not exist.
- `home_data.dart` still declares mock quick-access, weekly-chart, and deadline data. `HomeScreen` renders existing Quick access, weekly chart, and upcoming-event sections.
- `StatsService` and `StudyActivitySyncService` already aggregate authenticated-user `study_sessions`, `daily_learning_goals`, and `app_foreground_sessions`. The sync service uses a user-keyed local outbox and deduplicates queued/remote foreground rows by `client_event_id`.
- Study intervals currently allow `read`, `summary`, `qa`, and `quiz`; these map to reading, AI summary, AI Q&A, and quiz learning activity. Foreground intervals are separate and close on app lifecycle pause/detach.
- `StudyStatsScreen` already has week/month/semester periods and chart/cards; however `StatsService` still exposes several fixed semester, focus, flashcard, quiz-insight, and progress values. Those without reliable records must become explicit empty/unavailable state, not remain demo-looking values.
- The document model includes download counts and document repository data. The new-user shortcut can use published catalogue documents ordered by download count, without attaching user-specific progress labels.
- `CalendarService` contains seeded examples; Home instead observes `scheduleControllerProvider`. Use the schedule feature's user-owned source and do not use seed events for dashboard output.
- Schedule events/deadlines have status/type and timestamps; eligible upcoming rows are non-completed and future. The existing Home preview takes three sorted entries.

## Decisions

### Decision: keep Flutter and existing client/data boundaries

- **Decision**: Implement Home/Statistics in Flutter and use existing progress, documents, quiz, AI, and schedule services.
- **Rationale**: The project constitution assigns the learner client to Flutter/Dart and existing services already encode user/session behavior.
- **Alternatives considered**: A parallel dashboard service or a React/Expo rewrite; both duplicate existing boundaries and are unnecessary for this feature.

### Decision: distinguish learning goal from total foreground activity

- **Decision**: Goal time includes read, quiz, AI Q&A and AI summary activity intervals. General foreground duration is shown separately as the total activity duration, with a detail breakdown for reading, quiz, AI, and other foreground use.
- **Rationale**: This preserves the user's distinction between study time and app-open time while making foreground duration auditable.
- **Alternatives considered**: Add all foreground time to the learning goal (would count idle use); show only study intervals (would omit the requested total app-use duration).

### Decision: count elapsed foreground time once and attribute details without overlap

- **Decision**: Use the union of foreground intervals as the total; clip intervals to the selected period and allocate each overlapping second to no more than one detail category. Unclassified foreground is reported as other activity.
- **Rationale**: Reading/quiz/AI sessions occur while foreground is active, so summing their durations with foreground duration would double count.
- **Alternatives considered**: Add counters directly (inflates total), or omit category detail (does not meet the clarified UX).

### Decision: user-specific quick access and non-personal fallback

- **Decision**: Show up to five unfinished reading/quiz entries sorted by last update. If none exist and the user has no history, recommend popular published documents by existing download count, explicitly as recommendations rather than reading history. If the catalogue has no eligible document, show the empty state.
- **Rationale**: Supports resume behavior without fabricating progress for a new account.
- **Alternatives considered**: Static first quiz/document fallback (misrepresents history), admin-curated collection (no evidence of a current curation model), or no shortcut (user selected popular-document recommendations).

### Decision: retain Statistics layout, replace values with real data

- **Decision**: Preserve existing period tabs and cards/charts, display actual user data, and show empty/unavailable values where no trustworthy source exists.
- **Rationale**: This is the explicit product clarification and minimizes UI rework.
- **Alternatives considered**: Redesign the page or keep fixed sample metrics (misaligned and misleading).

### Decision: synchronize foreground activity per user

- **Decision**: Reuse `app_foreground_sessions` and the current authenticated-user outbox for cross-device synchronization. Keep local data partitioned by user ID and do not expose rows across accounts.
- **Rationale**: User confirmed synchronization; the project already has an owner-scoped table and local-first queue.
- **Alternatives considered**: Device-only storage (would not satisfy sync), global device telemetry (breaks account scope).

### Decision: leave schema migration contingent on contract gap

- **Decision**: First verify whether existing event columns/policies can express needed attribution and resumability. Add a forward-only migration only if a demonstrated gap remains.
- **Rationale**: Existing foreground and study tables already support per-user interval sync; avoiding redundant schema reduces migration risk.
- **Alternatives considered**: Add dashboard-specific aggregate tables immediately (duplicates derivable data and increases consistency burden).

## Resolved implementation questions

- In-progress quiz state was transient, so it is now saved under a per-user SharedPreferences key and restored after the authenticated quiz bank loads. On logout, the active interval is closed and in-memory quiz history is cleared; the user's persisted resume remains available for the same account.
- AI Q&A already records `qa`; the summary screen now closes and persists `summary` intervals when it is covered, paused, resumed, or disposed.
- Schedule source is the existing schedule controller/repository. The Home selector filters future, not-done/not-cancelled events, sorts chronologically, and caps the preview at three. No seeded calendar examples are used by Home.
- Existing owner-scoped foreground/study tables are sufficient. Foreground duration is unioned in the client detail view and activity categories are allocated non-overlapping; no SQL migration was introduced.

## Implementation verification

- Confirmed Home listens to `QuizService`, `DocumentRepository`, `StudySessionService`, and `StatsService`; current quick access is assembled in `HomeScreen._quickAccessItems` and currently falls back to the first quiz/document.
- Confirmed local foreground records and study-activity outbox rows are keyed by user ID and remote hydration filters by `user_id`; existing schema supports activity intervals and idempotent client event IDs, so no migration is indicated by current evidence.
- Confirmed AI Q&A records `qa` intervals in `ai_chat_screen.dart`; inspect the summary producer separately before changing behavior.
- Confirmed document catalogue fetch only returns non-deleted published documents; document metadata exposes `download_count`. A dedicated popular query can reuse that access boundary and add a deterministic secondary order.
- Confirmed schedule currently comes through `scheduleControllerProvider` and its repository/use cases, not `CalendarService` for the Home preview. Status currently supports todo/in-progress/done; cancellation needs explicit representation if persisted records use it.
- Confirmed `.gitignore` exists; `.dockerignore`, `Dockerfile`, and `package.json` do not exist. This Flutter application does not publish as an npm package and does not require Docker ignore rules for this feature.

- Final architecture check: no duplicate dashboard aggregator/query repository was added. Home composes existing authenticated document/quiz repositories, the schedule provider, and StatsUseCases; tests cover each exposed projection and state. Popular documents are ordered client-side from the already authorized published catalogue.
