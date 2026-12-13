# Feature Specification: Study Goals and Time Tracking

**Feature Branch**: `001-study-goals-time`
**Created**: 2026-11-23
**Status**: Draft
**Input**: User request to set a daily learning-time goal in Statistics, show
it on Home, and count time spent reading documents or taking quizzes.

## Clarifications

### Session 2026-11-23

- Q: How should daily learning-time goals be persisted? → A: User-configurable separately for each date
- Q: Should general app foreground time be synchronized across devices or remain device-local? → A: Synchronized across the signed-in user's devices
- Q: How should goal or activity saves fail while offline? → A: Save locally and synchronize automatically
- Q: How should an activity crossing midnight be attributed to daily totals? → A: Split the duration across local calendar days

## User Scenarios & Testing

### User Story 1 - Set and reuse a daily goal (Priority: P1)

As a learner, I want to set today's learning-time goal in Statistics and see
the same goal and progress on Home.

**Why this priority**: The goal is the target against which daily learning is
measured and shown.

**Independent Test**: Set a goal, navigate between Statistics and Home, and
verify that both screens show the same target and completed minutes.

**Acceptance Scenarios**:

1. **Given** a signed-in user has not set a goal, **When** they open goal
   settings, **Then** they can choose and save a goal without a false
   completion value being shown.
2. **Given** a user has saved a goal, **When** they open Home or Statistics,
   **Then** both screens show the same saved goal and today's qualifying study
   time.
3. **Given** the user signs out and signs back in, **When** the user opens the
   goal screens, **Then** their goal remains associated with their account.

### User Story 2 - Count reading and quiz time (Priority: P1)

As a learner, I want time spent reading a document or taking a quiz to count
toward the daily goal.

**Why this priority**: The goal is useful only when its progress reflects
actual learning activity.

**Independent Test**: Complete a reading session and a quiz attempt, then
compare the recorded durations with the daily total.

**Acceptance Scenarios**:

1. **Given** a user is reading a document, **When** the user leaves the reader
   or the app becomes inactive, **Then** the reading interval is closed and
   recorded once.
2. **Given** a user is taking a quiz, **When** the attempt ends, **Then** its
   duration is available to daily learning statistics.
3. **Given** the app is backgrounded, **When** the user returns later,
   **Then** background time is not counted as active reading or quiz time.

## Edge Cases

- A session crosses local midnight and must be attributed to the correct
  calendar day by splitting elapsed active time across each local calendar day.
- The app is closed, backgrounded, or interrupted during reading or a quiz.
- The same session exists in local and remote data; totals must not count it
  twice.
- A session is too short to produce a whole minute.
- The user is offline when an activity ends and data cannot be synchronized.
- No daily goal has been configured.

## Requirements

### Functional Requirements

- **FR-001**: Users MUST be able to set and update a daily learning-time goal
  for a selected date from Statistics.
- **FR-002**: Home and Statistics MUST display the same saved goal and
  qualifying daily study-time total.
- **FR-003**: Reading-document and quiz-attempt activity MUST contribute to
  the learning-time total according to a single, documented counting rule.
- **FR-004**: A qualifying activity interval MUST be closed when the activity
  ends or the app becomes inactive, and MUST NOT include background time.
- **FR-005**: The same activity MUST NOT be counted more than once when local
  and remote records are reconciled.
- **FR-006**: User-owned goals and sessions MUST be isolated by the signed-in
  user's identity.
- **FR-007**: General app foreground duration MUST remain a distinct metric
  from learning time and MUST be synchronized across the signed-in user's devices.
- **FR-008**: Failures to save or load goal/activity data MUST be visible and
  MUST NOT be replaced with success-shaped mock totals.
- **FR-009**: When a goal or qualifying activity cannot be saved remotely,
  the app MUST save it locally, indicate that synchronization is pending, and
  automatically synchronize it when connectivity returns.

### Key Entities

- **Daily learning goal**: A user's target duration for one local calendar day
  configured separately for each local calendar date.
- **Study activity session**: A bounded reading or quiz interval with owner,
  activity type, start/end timestamps, and duration.
- **App foreground session**: Time the app is foregrounded; separate from
  reading and quiz intervals.

## Success Criteria

### Measurable Outcomes

- **SC-001**: Home and Statistics show identical goal and daily study-time
  values for the same signed-in user.
- **SC-002**: A completed reading session and quiz attempt each appear once in
  the daily study total.
- **SC-003**: Background intervals contribute zero active reading or quiz
  minutes.
- **SC-004**: No user's goal or activity records are returned for a different
  authenticated user.

## Assumptions

- Only document reading and quiz attempts count toward the learning goal, as
  requested.
- General foreground app usage is shown separately from goal progress.
- Local calendar days use the user's device timezone unless the product
  specifies another timezone.
- The existing `study_sessions`, `quiz_attempts`, and `StudySessionService`
  are implementation evidence; the plan must reconcile their local and remote
  records rather than assume they already produce one correct total.

## Open Questions

- None.
