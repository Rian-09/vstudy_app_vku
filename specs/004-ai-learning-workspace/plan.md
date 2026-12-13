# Implementation Plan: AI Learning Workspace

**Branch**: `main` (current checkout) | **Date**: 2026-12-05 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/004-ai-learning-workspace/spec.md`

## Summary

Complete the existing Flutter AI learning flows for chat, document-grounded Q&A, three-mode summaries, saved roadmap generation, and quiz handoff. Reuse the AI Gateway and authenticated Supabase session, keep uploaded source files transient, persist only user-owned results/history, and use the current user's confirmed schedule and learning data for roadmap generation. Existing code provides implementation evidence for the currently unspecified mode labels, file constraints, source identification, and roadmap inputs; see [research.md](./research.md).

## Technical Context

**Language/Version**: Dart (Flutter; version pinned by `pubspec.yaml`), TypeScript/Deno for Supabase Edge Functions
**Primary Dependencies**: Flutter, Riverpod, Supabase Flutter, Supabase Edge Functions, file_picker
**Storage**: Supabase tables `ai_chats`, `ai_messages`, `ai_summaries`, `study_roadmaps`; existing `documents`, `reading_progress`, `study_sessions`, and schedule repository; uploaded bytes are request-scoped
**Testing**: `flutter test` focused AI feature tests and `flutter analyze`; Deno tests for gateway contracts/security where available
**Target Platform**: Flutter Android, iOS, and web; AI requests require authenticated network access
**Project Type**: Flutter mobile/web client with Supabase Edge Functions
**Performance Goals**: Respect existing 30-second AI request timeout and upload/text limits; show loading and retry/error states while requests run
**Constraints**: Provider credentials remain server-side; only authenticated owner data and explicitly selected document/file content may enter prompts; no fabricated success on failure
**Scale/Scope**: AI feature screens, providers/use cases, gateway actions, user-owned histories, quiz handoff, and focused tests; no admin UI change

## Constitution Check

*Gate before research*: **PASS**. The plan stays in Flutter and existing Supabase functions; user records remain owner-scoped; AI context is explicitly selected; Vietnamese loading/error states are required; tests cover changed business rules.

*Post-design gate*: **PASS with security verification required**. Reuse authenticated JWT/RLS and gateway ownership checks. Do not add client-side provider secrets. Any schema or RLS change must be delivered as a reviewed forward migration with cross-account tests. No migration is assumed unless current tables cannot support the specified owner-scoped history.

## Project Structure

### Documentation (this feature)

```text
specs/004-ai-learning-workspace/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
└── contracts/
    └── ai-gateway.md
```

### Source Code

```text
lib/features/ai_planner/
├── data/datasources/       # AI gateway client, file/document source loading
├── data/models/            # conversation, summary, roadmap and quiz draft models
├── data/repositories/      # owner-aware AI persistence and gateway calls
├── domain/                 # entities, repositories, use cases
└── presentation/           # chat, document picker, summary, roadmap, quiz UI

supabase/functions/
├── ai-assistant/           # chat action
├── ai-gateway/             # summary, history, roadmap and other AI actions
└── generate-quiz/          # quiz generation handoff

test/ai_planner/            # focused Dart model, use-case, and widget tests
supabase/tests/             # SQL/RLS tests when data policy changes
```

**Structure Decision**: Keep the user-facing Flutter feature in `lib/features/ai_planner`, use existing Supabase Edge Function boundaries for provider calls, and add only the tests/contracts needed for the changed flows.

## Complexity Tracking

No constitution violations identified.
