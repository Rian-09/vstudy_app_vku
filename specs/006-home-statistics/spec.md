# Feature Specification: Personalized Home and Learning Statistics

**Feature Branch**: `006-home-statistics`
**Created**: 2026-11-23
**Status**: Draft
**Input**: User request for a personalized Home screen, shortcuts based on
reading/quiz activity, upcoming user schedule and deadlines, app activity
duration, and Statistics based on real document and quiz data with goal
setting.

## Clarifications

### Session 2026-12-11

- Q: With no reading or quiz history, what should Home show as its first-use shortcut? → A: Suggest popular documents, without presenting them as personal history.
- Q: If several documents or quizzes are unfinished, where and how should Home show them? → A: Show the five most recently updated unfinished items in Quick access.
- Q: How should Statistics preserve its existing layout when real data is missing? → A: Keep the existing layout, use real data, and show empty states for unavailable values.
- Q: Should foreground app activity be synchronized between devices? → A: Yes; synchronize it for the signed-in account.
- Q: What should total foreground activity details show? → A: Show total app foreground time with a breakdown of time spent in each activity (reading, quiz, AI, and other), without double-counting overlapping seconds.

## User Scenarios & Testing

### User Story 1 - See today's goal and learning activity (Priority: P1)

As a learner, I want Home to show my goal and today's activity so I can see
what I have completed and what to continue.

**Why this priority**: Home is the main entry point and should reflect the
same learning data as Statistics.

**Independent Test**: Set a goal, read a document, complete a quiz, and verify
that Home and Statistics show consistent goal and activity totals.

**Acceptance Scenarios**:

1. **Given** the user has configured a goal, **When** Home loads, **Then**
   the goal and progress match Statistics.
2. **Given** the app has recorded foreground usage, **When** the user opens
   Home and opens the total-activity details, **Then** they see total
   foreground duration and a breakdown by reading, quiz, AI chat, and other
   foreground activity.
3. **Given** the user has no activity for the selected period, **When**
   Statistics loads, **Then** empty-state values are shown instead of
   hard-coded sample analytics.

### User Story 2 - Continue a document or quiz (Priority: P1)

As a learner, I want a Home shortcut to return to the document or quiz I was
reading or taking.

**Why this priority**: Resuming incomplete work reduces friction and makes
Home useful to returning users.

**Independent Test**: Leave a document partially read and a quiz in progress,
then verify the appropriate unfinished item is available from Home.

**Acceptance Scenarios**:

1. **Given** the user has unfinished reading or an in-progress quiz,
   **When** Home loads, **Then** up to five unfinished items appear in Quick
   access, ordered by most recently updated, with accurate progress.
2. **Given** the user has activity but nothing unfinished, **When** Home
   loads, **Then** a recently read document or attempted quiz is offered.
3. **Given** the user has no reading or quiz history, **When** Home loads,
   **Then** the first-use fallback follows the approved product rule.

### User Story 3 - See upcoming schedule and deadlines (Priority: P2)

As a learner, I want Home to show upcoming classes and deadlines that I have
added so I can plan the next steps.

**Independent Test**: Add a class and a deadline, then verify that upcoming
items appear in chronological order and completed/past items follow the
approved design rules.

**Acceptance Scenarios**:

1. **Given** the user has an upcoming class or deadline, **When** Home loads,
   **Then** the upcoming item and its scheduled time are shown.
2. **Given** the user has no upcoming schedule, **When** Home loads,
   **Then** the section shows the designed empty state and does not invent an
   event.

### User Story 4 - Review learning statistics (Priority: P1)

As a learner, I want Statistics to reflect my real reading and quiz activity
and allow me to set a learning goal.

**Independent Test**: Generate a reading session and quiz attempt, then verify
the corresponding period and subject statistics use those records.

**Acceptance Scenarios**:

1. **Given** reading and quiz records exist, **When** the user opens
   Statistics, **Then** displayed totals and quiz results derive from the
   user's records.
2. **Given** the user changes their daily goal in Statistics, **When** they
   return to Home, **Then** Home displays the same goal.
3. **Given** data loading fails, **When** Statistics is shown, **Then** the
   app communicates the failure rather than substituting example results.

## Edge Cases

- The user is new and has no document, quiz, schedule, or statistics history.
- Several documents and quizzes are unfinished at once.
- A schedule event is canceled or a deadline is completed.
- The user is offline or changes accounts while the dashboard is loading.
- Local foreground sessions overlap with remote study sessions.
- A quiz exists but has no completed attempt or score.

## Requirements

### Functional Requirements

- **FR-001**: Home MUST display the current user's saved daily learning goal
  and qualifying progress using the same definitions as Statistics.
- **FR-002**: Home MUST display total app foreground activity duration; its
  details MUST break down time spent reading, taking quizzes, using AI chat,
  and in other foreground activity. The total is elapsed foreground time,
  not the sum of overlapping category counters.
- **FR-003**: Home MUST show up to five unfinished reading or quiz items in
  Quick access, ordered by most recently updated, and provide a route back to
  each activity.
- **FR-004**: If there is no unfinished activity but the user has history,
  Home MUST offer a recent document or quiz based on a documented ordering
  rule.
- **FR-005**: When the user has no reading or quiz history, the first-use
  shortcut MUST suggest popular documents and MUST NOT imply that the user has
  personally read content they have not accessed.
- **FR-006**: Home MUST show upcoming schedule items and deadlines owned by
  the current user, ordered by time and consistent with the approved UX.
- **FR-007**: Statistics MUST derive study duration from qualifying reading,
  quiz, and AI question-and-answer activity, and derive quiz results from the
  user's attempts.
- **FR-012**: Foreground activity duration MUST synchronize across devices
  for the authenticated user. Learning-goal progress MUST count only
  qualifying reading, quiz, and AI activity, not other foreground activity.
- **FR-008**: Statistics MUST allow the user to set and update the goal
  described in [the study-goals specification](../001-study-goals-time/spec.md).
- **FR-009**: Subject, week, month, and other statistics MUST use real
  available data and MUST show appropriate empty or unavailable states.
- **FR-010**: All dashboard and statistics data MUST be scoped to the
  authenticated user.
- **FR-011**: Failed data loads MUST be visible and MUST NOT be masked with
  sample or success-shaped data.

### Key Entities

- **Home activity item**: The user's unfinished or recent document/quiz
  context.
- **Upcoming item**: A user-owned schedule entry or deadline with a future
  time.
- **Learning statistic**: An aggregate derived from reading sessions, quiz
  attempts, and saved goals.
- **App usage duration**: Foreground time, distinct from qualifying learning
  duration.

## Success Criteria

### Measurable Outcomes

- **SC-001**: Home and Statistics display identical goal and qualifying
  learning-time totals for the same user and date.
- **SC-002**: Every displayed unfinished shortcut opens the matching
  document/quiz and restores its available progress.
- **SC-003**: A new user is not shown another user's personal reading or quiz
  history.
- **SC-004**: Upcoming items match the user's saved schedule/deadlines and
  appear in chronological order.
- **SC-005**: When no source data exists or data loading fails, the UI shows an
  empty/error state rather than invented statistics.
- **SC-006**: Foreground activity totals synchronize for the same account
  across devices, and the detail categories never sum to more than the
  deduplicated foreground total.

## Assumptions

- Home foreground duration means time while the app is in the foreground;
  background time is excluded.
- Learning-goal progress uses reading, quiz, and AI question-and-answer
  activity; other foreground app use appears in the activity breakdown but
  does not increase the learning goal. Foreground duration is deduplicated by
  elapsed time so concurrent activity categories do not inflate the total.
- A user's saved schedule and deadline records are the source for Home's
  upcoming section.
- Statistics may display only metrics for which reliable user data exists;
  unsupported mock metrics must not be presented as real results.


