# Feature Specification: AI Learning Workspace

**Feature Branch**: `004-ai-learning-workspace`
**Created**: 2026-11-23
**Status**: Draft
**Input**: User request for general and document-grounded Q&A, document
summaries, schedule-aware study roadmaps, AI quiz generation, and AI history.

## User Scenarios & Testing

### User Story 1 - Ask a general or document-based question (Priority: P1)

As a learner, I want to ask a general question or select one of my favorite
documents as context so the answer matches what I am studying.

**Why this priority**: Q&A is the main interactive AI learning flow.

**Independent Test**: Ask a general question, then ask a question with one
selected favorite document and verify that the chosen context is used.

**Acceptance Scenarios**:

1. **Given** the user enters a general question, **When** the request
   completes, **Then** the assistant displays the answer and conversation
   history.
2. **Given** the user selects a favorite document, **When** they ask a
   document-based question, **Then** the answer is grounded in that selected
   document and identifies the selected context where the UX supports it.
3. **Given** the user has no favorite documents or AI is unavailable,
   **When** they open or submit a document-based question, **Then** the app
   explains the issue and does not claim that a grounded answer was produced.

### User Story 2 - Summarize an available or uploaded document (Priority: P1)

As a learner, I want to summarize a favorite document or upload a file so I
can review its content in the designed summary views.

**Why this priority**: Summaries support review without requiring the user to
read the entire source each time.

**Independent Test**: Generate a summary from a document in the All tab, a
favorite document, and an uploaded file, then reopen each saved result from
history.

**Acceptance Scenarios**:

1. **Given** the user selects any document they are authorized to read from
   the All tab or Favorites, **When** they request a summary, **Then** the
   generated result is associated with that source and appears in summary
   history.
2. **Given** the user uploads a supported file, **When** summarization
   succeeds, **Then** the summary is shown and its source is clearly
   identified.
3. **Given** the file is unsupported, unreadable, or too large, **When**
   processing is attempted, **Then** the app gives an actionable error and
   does not show a fabricated summary.

### User Story 3 - Create a schedule-aware study roadmap (Priority: P2)

As a learner, I want the AI to consider my saved weekly schedule when
suggesting a study roadmap.

**Why this priority**: Schedule-aware suggestions can avoid class times and
make the plan usable.

**Independent Test**: Generate a roadmap with a saved schedule and verify
that its proposed study times do not conflict with confirmed class entries.

**Acceptance Scenarios**:

1. **Given** the user has a confirmed schedule, **When** they request a
   roadmap, **Then** the assistant uses only that user's schedule.
2. **Given** the user has no saved schedule, **When** they request a roadmap,
   **Then** the app explains that schedule-based availability is unavailable
   and does not invent class times.

### User Story 4 - Generate a quiz from selected learning content (Priority: P2)

As a learner, I want AI to create a quiz from a favorite document or supported
uploaded file so I can practice the material I selected.

**Independent Test**: Select one eligible source, generate a quiz, and verify
the validated draft opens in the current user's quiz flow without being
published or saved before the learner confirms.

**Acceptance Scenarios**:

1. **Given** the learner selects a favorite document or supported upload,
   **When** quiz generation succeeds, **Then** the questions use only that
   source and are handed to the user-owned quiz flow as an editable draft.
2. **Given** the source is inaccessible, unreadable, unsupported, or AI output
   is invalid, **When** generation is attempted, **Then** the app reports an
   actionable error and does not create a quiz.

## Edge Cases

- A favorite document is removed or becomes inaccessible before an AI request
  finishes.
- The uploaded file contains no extractable text or exceeds product limits.
- The AI service times out, returns malformed data, or returns no answer.
- A user has no saved schedule or has overlapping schedule entries.
- The user reopens history after signing into a different account.
- The AI response contains a claim not supported by the selected document.

## Requirements

### Functional Requirements

- **FR-001**: The assistant MUST support general Q&A without a document
  context.
- **FR-002**: The assistant MUST support Q&A grounded in a document selected
  from the current user's favorites.
- **FR-003**: Users MUST be able to generate summaries from favorite documents
  and supported uploaded files.
- **FR-004**: The summary experience MUST provide the three modes shown in
  approved UX/UI; the modes are not defined by this draft.
- **FR-005**: Users MUST be able to request a study roadmap that uses their
  confirmed schedule when available.
- **FR-006**: Chat and summary history MUST be associated with the current
  user and remain private to that user.
- **FR-007**: AI quiz generation MUST accept a favorite document or supported
  uploaded file as a source and hand the generated quiz to the user-owned
  quiz flow in [the quiz specification](../005-user-created-quizzes/spec.md).
- **FR-008**: AI requests MUST use only the content selected by the user and
  must not expose private content to another account.
- **FR-009**: AI, network, extraction, and upload failures MUST be shown
  explicitly; failed requests MUST NOT be presented as successful results.
- **FR-010**: AI provider credentials MUST remain server-side.

### Key Entities

- **AI conversation**: A user's chat and its ordered messages.
- **AI summary**: A generated summary associated with its source and owner.
- **AI source**: A user-selected favorite document or uploaded file.
- **Study roadmap**: A user-owned plan generated using learning context and,
  when available, the user's confirmed schedule.
- **Generated quiz draft**: AI output handed off for the user to save and
  optionally submit for moderation.

## Success Criteria

### Measurable Outcomes

- **SC-001**: A user can complete general Q&A and document-grounded Q&A
  without mixing the two source modes.
- **SC-002**: Successful summaries identify their source and can be reopened
  by their owner from history.
- **SC-003**: A roadmap never uses another user's schedule.
- **SC-004**: Unsupported files and failed AI responses are reported as
  failures rather than displayed as successful output.
- **SC-005**: Users cannot access another user's AI chats, summaries, or
  generated content history.

## Assumptions

- Existing Supabase AI Edge Functions and AI history tables are implementation
  evidence, not proof that every requested flow is complete.
- The favorites list is provided by the document-library feature.
- Quiz persistence and publication are owned by the user-created quiz flow.

## Resolved Design Details

- The three summary modes follow the existing UI: **Ngắn gọn**, **Chi tiết**,
  and **Sơ đồ**. Each mode must provide its corresponding generated output;
  **Sơ đồ** must render a generated mind map. If generation fails or the
  returned mind map is invalid or empty, show an actionable error and do not
  represent the mode as successfully generated.
- Uploaded source files are transient. Accept PDF/images up to 15 MiB and
  extract text from DOCX, PPTX, and supported text formats up to 100,000
  characters. Reject unreadable or unsupported content, including legacy
  binary DOC/PPT files; users can convert those to DOCX/PPTX or PDF. Persist
  the generated summary and source name, not the uploaded original.
- AI quiz generation accepts one explicitly selected favorite document or one
  transient PDF upload up to 15 MiB. A generated quiz remains an editable
  in-memory draft until the user confirms the handoff; persistence and
  moderation belong to feature 005.
- Document-grounded answers identify the selected source by title. Do not
  generate page or passage citations until extraction provides verifiable
  source offsets.
- Roadmaps use the learner's goal, their own recent study sessions and
  unfinished reading, plus confirmed schedule availability. Fewer than three
  study sessions is insufficient history and must be presented as such.
  Regeneration creates a new saved roadmap; editing an existing roadmap is
  outside this feature's current UI/API behavior.
