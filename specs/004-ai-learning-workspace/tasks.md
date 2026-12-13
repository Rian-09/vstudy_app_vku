---
description: "Dependency-ordered implementation tasks for AI Learning Workspace"
---

# Tasks: AI Learning Workspace

**Input**: Design documents from `specs/004-ai-learning-workspace/`

**Prerequisites**: [plan.md](./plan.md), [spec.md](./spec.md), [research.md](./research.md), [data-model.md](./data-model.md), [contracts/](./contracts/), [quickstart.md](./quickstart.md)

**Tests**: Required by the project constitution for new behavior, security boundaries, and failure cases.

## Phase 1: Setup

**Purpose**: Reuse existing Flutter, Supabase Edge Functions, tables, and authenticated client configuration; no new dependency setup is planned.

## Phase 2: Foundational

**Purpose**: Establish owner-scoped request/source handling and reliable error contracts before feature flows.

- [X] T001 Add shared AI request/result/error models and source descriptors for selected favorite documents and transient uploads in `lib/features/ai_planner/data/models/ai_models.dart` and `lib/features/ai_planner/domain/entities/ai_answer.dart`, following `data-model.md` constraints for `AI Conversation.ownerId`, `AI Message.chatId`, `AI Message.ownerId`, `AI Message.role`, `AI Message.content`, `AI Message.createdAt`, `AI Message.sourceDocumentId`, `AI Summary.ownerId`, `AI Summary.sourceType`, `AI Summary.modes`, and `Generated Quiz Draft.status`.
- [ ] T002 [P] Add focused gateway contract tests for missing/invalid auth, malformed or empty model output, provider timeout, and transient upload validation in `supabase/functions/ai-gateway/index_test.ts` and `supabase/functions/ai-assistant/index_test.ts`.
- [X] T003 Verify owner-only SELECT/INSERT behavior for chat, messages, summaries, and roadmaps; add or update forward migrations and SQL policy tests only if existing policies do not satisfy these invariants in `supabase/migrations/` and `supabase/tests/ai_learning_workspace_rls_test.sql`.

**Checkpoint**: User story work can begin after shared result/error contracts are established and existing RLS behavior is verified.

## Phase 3: User Story 1 - Ask general or document-based questions (P1)

**Goal**: Support general chat and chat grounded only in a favorite document explicitly selected by the current user.

**Independent Test**: Ask without context, then select a favorite and ask with context; verify the correct source path is used, messages reopen in history, and stale/inaccessible sources fail explicitly.

### Tests

- [ ] T004 [P] [US1] Add widget tests for general chat, selected favorite context, loading/error states, and conversation history in `test/ai_planner/ai_chat_flow_test.dart`.
- [ ] T005 [P] [US1] Add repository tests proving current-owner history and selected-source requests are passed to the remote datasource without adding unselected context in `test/ai_planner/ai_chat_repository_test.dart`.

### Implementation

- [X] T006 [US1] Extend the chat document picker to list only the current user's eligible favorite documents and preserve the selected document identity through submission in `lib/features/ai_planner/presentation/screens/ai_chat_screen.dart` and `lib/features/ai_planner/presentation/screens/ai_pick_documents_screen.dart`.
- [X] T007 [US1] Revalidate selected document access server-side, use only selected document text, identify the source by title, and persist ordered user/assistant messages under the authenticated owner in `supabase/functions/ai-assistant/index.ts` and `supabase/functions/ai-gateway/index.ts`, honoring `data-model.md` fields `AI Conversation.ownerId`, `AI Conversation.messages`, `AI Message.chatId`, `AI Message.ownerId`, `AI Message.role`, `AI Message.content`, `AI Message.createdAt`, and `AI Message.sourceDocumentId`.
- [X] T008 [US1] Load/reopen the signed-in user's chat history and expose explicit retry/error/empty states for failed, empty, or malformed responses in `lib/features/ai_planner/data/datasources/ai_remote_datasource.dart`, `lib/features/ai_planner/data/repositories/ai_planner_repository_impl.dart`, and `lib/features/ai_planner/presentation/screens/ai_chat_screen.dart`, honoring `data-model.md` fields `AI Conversation.ownerId`, `AI Conversation.title`, `AI Conversation.createdAt`, `AI Conversation.updatedAt`, and `AI Conversation.messages`.

**Checkpoint**: General and document-grounded chat pass independently without mixing their source modes or exposing another owner's conversations.

## Phase 4: User Story 2 - Summarize available or uploaded documents (P1)

**Goal**: Generate summaries from eligible favorite documents and transient supported uploads, render the three existing modes, and reopen owner-scoped history.

**Independent Test**: Summarize a favorite and supported PDF, image, DOCX/PPTX, and text sources; reopen each from history and verify source labels. Unsupported/oversized/unreadable inputs and AI failures show errors without success content.

### Tests

- [ ] T009 [P] [US2] Add widget tests for All/favorite/device-upload source selection, retaining a selected supported file after returning from summary, generated Ngắn gọn/Chi tiết/Sơ đồ outputs, invalid mind-map failure/retry, and summary history reopen in `test/ai_planner/ai_summary_flow_test.dart`.
- [ ] T010 [P] [US2] Add gateway tests for PDF size/type limits, extracted-text limits, inaccessible favorite documents, empty extraction, and persisted source metadata in `supabase/functions/ai-gateway/index_test.ts`.

### Implementation

- [X] T011 [US2] Validate upload type and size before submitting; support PDF/image bytes and extracted Office/text content under the limits in `research.md`, and do not retain uploaded originals in `lib/features/ai_planner/presentation/screens/ai_pick_documents_screen.dart` and `lib/features/ai_planner/data/datasources/ai_remote_datasource.dart`, honoring `data-model.md` fields `AI Summary.sourceType`, `AI Summary.sourceName`, and `AI Summary.sourceDocumentId`.
- [X] T012 [US2] Ensure gateway summary generation rechecks document read authorization (without requiring favorite state), extracts only the requested source, rejects unreadable/unsupported/oversized input, validates non-empty brief and detailed outputs plus a non-empty structured mind map (retry once to repair malformed model JSON), and stores the result under the authenticated user in `supabase/functions/ai-gateway/index.ts`, honoring `data-model.md` fields `AI Summary.content`, `AI Summary.modes`, `AI Summary.mindMap`, `Mind Map Node.label`, and `Mind Map Node.children`.
- [X] T013 [US2] Render the generated brief, detailed, and mind-map outputs with truthful failure states, identify the source, and reopen the selected owner-scoped summary from history in `lib/features/ai_planner/presentation/screens/ai_summary_screen.dart` and `lib/features/ai_planner/presentation/widgets/ai_widgets.dart`, honoring `data-model.md` fields `AI Summary.ownerId`, `AI Summary.sourceName`, `AI Summary.content`, `AI Summary.createdAt`, `AI Summary.modes`, and `AI Summary.mindMap`.
- [X] T014 [US2] Verify owner-scoped history query/insert and add pagination or retention behavior only if required by the current 30-item history contract in `lib/features/ai_planner/data/datasources/ai_remote_datasource.dart` and `supabase/tests/ai_learning_workspace_rls_test.sql`, honoring `data-model.md` fields `AI Summary.ownerId` and `AI Summary.createdAt`.

**Checkpoint**: Summary results are source-attributed, reopenable by their owner, and never fabricated for unsupported or failed processing.

## Phase 5: User Story 3 - Create a schedule-aware roadmap (P2)

**Goal**: Generate and persist a roadmap from the current user's goal, recent study activity, unfinished reading, and confirmed schedule availability.

**Independent Test**: Generate with a confirmed schedule and verify proposed study periods do not overlap classes; generate without a schedule and verify the UI explains the missing availability without inventing class times.

### Tests

- [ ] T015 [P] [US3] Add gateway tests for authenticated-owner input queries, schedule conflict avoidance, fewer-than-three-session messaging, valid structured output, and failed generation in `supabase/functions/ai-gateway/index_test.ts`.
- [ ] T016 [P] [US3] Add widget/repository tests for goal validation, roadmap generation, saved history, empty schedule, and retry states in `test/ai_planner/ai_roadmap_flow_test.dart`.

### Implementation

- [X] T017 [US3] Extend the roadmap gateway action to load only the current user's confirmed schedule alongside their recent study sessions and unfinished reading, request explicit non-overlapping study time windows, and include conflict constraints in the prompt in `supabase/functions/ai-gateway/index.ts`, honoring `data-model.md` fields `Study Roadmap.goal` and `Study Roadmap.basedOnStats`.
- [X] T018 [US3] Validate roadmap response structure, persist each generated roadmap for the authenticated user, and return an insufficient-history flag without inventing schedule events in `supabase/functions/ai-gateway/index.ts`, honoring `data-model.md` fields `Study Roadmap.content`, `Study Roadmap.ownerId`, and `Study Roadmap.createdAt`.
- [X] T019 [US3] Connect the roadmap screen to the gateway generation/history flow, support regeneration as a new saved result, and present loading/empty/error states in `lib/features/ai_planner/presentation/screens/ai_roadmap_screen.dart` and `lib/features/ai_planner/presentation/providers/ai_planner_providers.dart`.

**Checkpoint**: Roadmaps use only owner data, account for confirmed classes, and persist separately on regeneration.

## Phase 6: User Story 4 - Generate a quiz from selected content (P2)

**Goal**: Turn one explicitly selected favorite or supported upload into a validated editable quiz draft in the user-owned quiz flow.

**Independent Test**: Generate from a selected source and verify it opens as an unsaved user-owned draft; invalid source or malformed output creates no quiz.

### Tests

- [X] T020 [P] [US4] Add tests for source-only quiz generation, question validation, editable handoff, no premature save/publication, and failure states in `test/ai_planner/ai_quiz_generation_test.dart`.

### Implementation

- [X] T021 [US4] Recheck selected favorite access or validate transient upload constraints, generate questions from only that source, and reject malformed or empty quiz output in `supabase/functions/generate-quiz/index.ts`, honoring `data-model.md` fields `Generated Quiz Draft.sourceDocumentId`, `Generated Quiz Draft.ownerId`, and `Generated Quiz Draft.questions`.
- [X] T022 [US4] Map the validated response to an editable in-memory draft and hand it to the shared quiz player only after confirmation; keep persistence and moderation outside this feature in `lib/features/ai_planner/presentation/screens/ai_create_test_screen.dart`, `lib/features/ai_planner/presentation/screens/ai_quiz_draft_screen.dart`, and `lib/features/quiz/`, honoring `data-model.md` fields `Generated Quiz Draft.ownerId`, `Generated Quiz Draft.questions`, and `Generated Quiz Draft.status`.

**Checkpoint**: The user can inspect and edit generated questions before the quiz flow saves or submits them.

## Phase 7: Polish and Cross-Cutting Concerns

- [X] T023 Update the manual validation steps for chat, summaries, roadmap, quiz handoff, account switching, file failures, and provider errors in `specs/004-ai-learning-workspace/quickstart.md`.
- [ ] T024 Run focused Flutter and Edge Function tests, validate SQL/RLS tests if policies changed, run `flutter analyze`, and record outcomes/platform constraints in `specs/004-ai-learning-workspace/quickstart.md`.
- [X] T025 Review all modified Edge Functions and migrations for secret handling, owner filters, prompt source boundaries, and failure status semantics in `supabase/functions/` and `supabase/migrations/`.

## Dependencies and Execution Order

### Phase Dependencies

- **Setup**: No package or project initialization is required.
- **Foundational**: T001–T003 precede the story flows because they define shared source/error contracts and verify the authorization boundary.
- **US1**: Depends on foundational work; provides chat/source selection behavior.
- **US2**: Depends on shared source handling; may proceed in parallel with US1 after foundation.
- **US3**: Depends on owner-scoped schedule and learning-data contracts; independent of chat and summary UI.
- **US4**: Depends on source validation and quiz handoff contracts; independent of roadmap.
- **Polish**: T023–T025 follow all desired stories.

### Parallel Opportunities

- T004 and T005 can be authored independently after T001–T003.
- US1 and US2 can proceed in parallel after foundation; their UI/test files are separate.
- US3 and US4 can proceed in parallel after shared ownership/source rules are established.
- In US2, T009 and T010 can proceed in parallel before T011–T014.

### Parallel Example: User Story 1

```text
After T001–T003:
- T004: chat widget behavior tests
- T005: repository/source-boundary tests
Then implement T006–T008.
```

### Parallel Example: User Story 2

```text
After T001–T003:
- T009: summary UI tests
- T010: gateway upload/security tests
Then implement T011–T014.
```

## Implementation Strategy

1. Complete shared source and owner authorization checks.
2. Deliver **MVP: User Story 1** for general and document-grounded Q&A.
3. Add User Story 2 summaries and owner-scoped history.
4. Add User Story 3 schedule-aware roadmap generation.
5. Add User Story 4 quiz generation and handoff.
6. Run story-specific validation as each phase completes, then the full focused suite and `flutter analyze`.
