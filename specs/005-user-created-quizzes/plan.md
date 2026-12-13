# Implementation Plan: User-Created Quizzes and Moderation

**Branch**: `005-user-created-quizzes` (planning target; current checkout remains `main`) | **Date**: 2026-12-06 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/005-user-created-quizzes/spec.md`

## Summary

Allow learners to persist validated AI-generated four-option quiz drafts in a private owner-scoped library, submit stable snapshots to administrators, and expose a quiz publicly only after an admin-authorized approval. Reuse the existing quizzes/questions/options/attempts schema and player, add moderation metadata/RLS/RPC through reviewed forward migrations, add creator library/submission UI in Flutter, and a review queue in the existing React admin application.

## Technical Context

**Language/Version**: Dart/Flutter (existing project SDK), TypeScript/React, PostgreSQL/Supabase SQL
**Primary Dependencies**: Supabase Flutter client, existing `generate-quiz` Edge Function and Zod validation, React Query, existing `admin_save_quiz` RPC and `admin_audit_logs`
**Storage**: Supabase PostgreSQL (`quizzes`, `quiz_questions`, `quiz_options`, `quiz_attempts`, `attempt_answers`), Supabase Auth/RLS
**Testing**: Flutter unit/widget tests, Supabase SQL/RLS integration tests, admin TypeScript build and focused UI/service tests
**Target Platform**: Flutter Android/iOS/Web learner app; React admin app; Supabase Edge Functions/PostgreSQL
**Project Type**: Cross-client mobile/web application with admin web and hosted backend
**Performance Goals**: Owner-library and moderation list pages are paged; no full question-bank scan; moderation state transitions are atomic
**Constraints**: Four-option MCQ only; JWT/RLS ownership; only admin can approve/reject; no public visibility before approval; do not use client service-role keys; keep existing admin quiz CRUD/player/stats compatible
**Scale/Scope**: Existing quiz subsystem and two clients; one migration-backed moderation lifecycle, creator library, admin queue, and owner-scoped attempt history

## Constitution Check

*GATE: evaluated before design and re-evaluated after Phase 1.*

| Principle | Gate | Plan response |
|---|---|---|
| Preserve product boundaries | PASS | Flutter owns learner library/submission; React owns moderation queue; Supabase owns canonical state and authorization. |
| User-scoped Supabase data | PASS | Owner predicates and RLS for drafts, security-definer admin RPC validates `is_admin_user()`, migration adds no broad read/write policy. |
| Observable behavior | PASS | Private/pending/approved/rejected, withdrawal, edit lock, optional rejection note, loading/error/empty states are specified. |
| Learning metrics | PASS | Existing attempt records remain the source of quiz results; no duplicate result tracking. |
| AI content boundaries | PASS | Generate only from selected/favorite source or uploaded file; strict response validation precedes saving. |
| Verify changed behavior | PASS | Focused Flutter, admin, SQL/RLS tests plus existing catalog/player regression checks are in quickstart. |

No constitution violations identified. Migrations and RLS changes are expected and must be reviewed before implementation.

## Project Structure

### Documentation (this feature)

```text
specs/005-user-created-quizzes/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
└── contracts/
    └── quiz-moderation.md
```

### Source Code (repository root)

```text
lib/features/ai_planner/            # AI quiz draft generation and handoff
lib/features/quiz/                  # learner catalog, creator library, player, attempts
src/features/quizzes/               # React admin catalog and moderation queue
supabase/functions/generate-quiz/   # strict AI quiz generation/validation
supabase/migrations/                # quiz moderation columns, policies, RPC, indexes
supabase/tests/                     # moderation/RLS transition tests
test/ai_planner/                    # generation and draft-flow tests
test/quiz/                          # creator-library/player behavior tests
```

**Structure Decision**: Keep the Flutter learner app, React administration app, and Supabase backend separate per the constitution; extend existing quiz feature/service boundaries instead of creating another client or quiz subsystem.

## Phase 0: Research

Research decisions and code evidence are recorded in [research.md](./research.md). Key findings: the current quiz schema already supplies `created_by`, `is_published`, four options per question, attempt ownership, admin-only save RPC, strict AI output validation, and an audit log; current RLS admits only published quiz reads or administrators. Creator ownership and review lifecycle therefore require a narrowly scoped migration plus tests, not reuse of client-side admin privileges.

## Phase 1: Design & Contracts

- [data-model.md](./data-model.md) defines moderation states, quiz/question/option entities, audit metadata, attempts, and actor visibility.
- [contracts/quiz-moderation.md](./contracts/quiz-moderation.md) specifies learner and administrator operations and authorization.
- [quickstart.md](./quickstart.md) defines cross-client and RLS validation scenarios.

## Post-Design Constitution Check

All gates remain PASS. The design preserves the published-only public catalog and the existing attempt owner model. Admin approval is server-enforced and atomic; owner access is added only to that creator's private lifecycle. No service-role secret enters a client. A regression gate is required because the admin application currently manages both draft and published catalog rows under its own semantics.

## Risks and Mitigations

- Existing quizzes use `is_published` without moderation state: migration must backfill existing admin catalog rows as approved/legacy without changing their visibility.
- Existing policies and admin RPC assume admins own quiz writes: add creator-specific access without permitting creator approval or bypassing admin workflow.
- Attempts can outlive quiz visibility changes: preserve attempts and current question deletion safety; do not cascade-delete a quiz with history without explicit policy.
- Admin route authorization must match database checks: validate role server-side on every moderation RPC and protect the review page.

## Complexity Tracking

No constitution violations; no additional project boundary introduced.
