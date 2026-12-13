# Feature Specification: User-Created Quizzes and Moderation

**Feature Branch**: `005-user-created-quizzes`
**Created**: 2026-11-23
**Status**: Draft
**Input**: User request to create quizzes with AI from a favorite document or
uploaded file, save them in the creator's quiz library, and optionally submit
them for administrator review before publication.

## User Scenarios & Testing

### User Story 1 - Generate and save a private quiz (Priority: P1)

As a learner, I want to generate a quiz from a favorite document or uploaded
file and keep it in my own quiz library.

**Why this priority**: Users need to retain and revisit generated practice
material before choosing to publish it.

**Independent Test**: Generate a quiz from each supported source, save it,
sign back in, and verify that it appears only in the creator's library.

**Acceptance Scenarios**:

1. **Given** the user selects a favorite document, **When** quiz generation
   succeeds, **Then** the generated quiz is available for the user to review
   and save.
2. **Given** the user uploads a supported file, **When** quiz generation
   succeeds, **Then** the quiz records the correct source and can be saved to
   the user's library.
3. **Given** the quiz is saved but not submitted, **When** another user opens
   their library, **Then** that quiz is not visible to them.

### User Story 2 - Submit a quiz for publication review (Priority: P2)

As a quiz creator, I want to submit my quiz for administrator review so it
can be shared only after approval.

**Why this priority**: User-generated content must be moderated before it
becomes part of the shared quiz catalog.

**Independent Test**: Submit a saved quiz, verify it is pending and private,
approve it as an administrator, then verify the approved quiz is available
according to the published catalog rules.

**Acceptance Scenarios**:

1. **Given** a saved private quiz is eligible for submission, **When** the
   creator requests publication, **Then** its status becomes pending review
   and it is not publicly visible.
2. **Given** an administrator approves a pending quiz, **When** the catalog
   reloads, **Then** the quiz is visible to users under the approved
   publication rules.
3. **Given** an administrator rejects a quiz, **When** the creator views
   their library, **Then** the quiz remains private and its review status is
   visible.
4. **Given** a non-administrator attempts to approve a quiz, **When** the
   request is evaluated, **Then** it is denied.

### User Story 3 - Review quiz history and results (Priority: P2)

As a learner, I want to see quizzes I created and quizzes I attempted so I
can continue studying and review my results.

**Independent Test**: Create a quiz and complete an attempt, then verify the
creator's quiz history and attempt history are distinguishable.

**Acceptance Scenarios**:

1. **Given** the user has created quizzes, **When** they open their quiz
   library, **Then** their saved quizzes and publication states are shown.
2. **Given** the user has completed a quiz attempt, **When** they open quiz
   history, **Then** the attempt result is associated with the correct quiz
   and owner.

## Edge Cases

- Quiz generation fails or produces an invalid/incomplete question set.
- A creator tries to edit or delete a quiz while it is pending review; both actions are denied until the creator withdraws it to private.
- An administrator rejects or unpublishes a quiz after attempts already
  exist.
- A user tries to publish another user's quiz.
- The source document becomes unavailable before generation or review.
- The generated quiz uses a question type not supported by the quiz player.

## Requirements

### Functional Requirements

- **FR-001**: Users MUST be able to generate quiz drafts from a favorite
  document or supported uploaded file.
- **FR-002**: A generated quiz MUST be saved as user-owned content before it
  appears in the creator's persistent quiz library.
- **FR-003**: A user's private quiz drafts MUST be visible only to their
  owner and authorized administrators.
- **FR-004**: A creator MUST be able to request publication for an eligible
  quiz.
- **FR-005**: A submitted quiz MUST remain unavailable in the public quiz
  catalog until an administrator approves it.
- **FR-006**: Only an authorized administrator MUST be able to approve or
  reject a submitted quiz.
- **FR-007**: The creator MUST be able to see whether their quiz is private,
  pending, approved, or rejected.
- **FR-008**: Quiz attempts and their results MUST remain associated with the
  signed-in user.
- **FR-009**: The moderation flow MUST be reflected in the existing React
  admin application and protected by server-side authorization.
- **FR-010**: Generation or persistence errors MUST be explicit and MUST NOT
  create a success-shaped quiz record.
- **FR-011**: Saved and published quizzes MUST use the existing four-option
  multiple-choice format; every question MUST have four non-empty options and
  exactly one valid correct answer.
- **FR-012**: A creator MUST NOT edit or delete a quiz while it is pending
  review, but MUST be able to withdraw it to private status before editing or
  deleting it.
- **FR-013**: An administrator MAY include a rejection note; the note and
  review state MUST be visible to the creator in the application. No email or
  push notification is required.
- **FR-014**: The system MUST validate a non-empty title, active subject,
  positive duration, supported mode, and complete bounded question set before
  saving or submitting; invalid AI output MUST NOT be persisted.

### Key Entities

- **User quiz**: A quiz owned by its creator, with private/public visibility
  and review status.
- **Quiz question and option**: The question data supported by the approved
  quiz-player design.
- **Moderation decision**: An administrator's approval or rejection, actor,
  time, and optional feedback.
- **Quiz attempt**: A user's attempt, answers, score, and duration.

## Success Criteria

### Measurable Outcomes

- **SC-001**: A saved private quiz is visible to its owner and not to other
  ordinary users.
- **SC-002**: A submitted quiz is not publicly visible before administrator
  approval.
- **SC-003**: Every publication decision is attributable to an authorized
  administrator.
- **SC-004**: The creator can distinguish private, pending, approved, and
  rejected quizzes in their library.
- **SC-005**: Quiz attempts remain associated with the correct owner and
  quiz.

## Assumptions

- The existing administrator app already manages catalog quizzes, but the
  user-submission review queue may need additional admin UI, database fields,
  policies, and audit behavior.
- User-generated content is private by default.
- AI generation is part of the AI learning workspace; persistence and
  moderation are specified here.

## Decisions Confirmed for Planning

- Quiz questions use the existing four-option multiple-choice format.
- While pending review, creator editing is locked; creators may withdraw to
  private status. Rejected quizzes remain private and can be revised before
  resubmission.
- Rejection notes are optional and visible in-app; no email or push
  notification is required.
- Submission validation uses the existing strict question schema and active
  subject/title/duration/mode constraints.
