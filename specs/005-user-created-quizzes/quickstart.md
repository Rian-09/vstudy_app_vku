# Quickstart: User-Created Quizzes

## Preconditions
- Apply reviewed Supabase migrations to a disposable/test database and verify RLS with at least two learner accounts and one administrator.
- Configure authenticated Flutter and React admin Supabase clients; never use the service-role key in either client.
- Ensure an active subject and one supported favorite document exist for AI generation.

## Validation scenarios
1. Generate a valid four-option quiz, save it, and verify it appears as private in the creator library after reload/sign-in.
2. Read the quiz as a second learner and verify private content, questions, and answers are not returned.
3. Submit the quiz; verify its state is pending, the public catalog excludes it, and creator edits are blocked.
4. Withdraw a pending quiz; verify it becomes private and remains absent from the public catalog.
5. Submit again, approve in React admin, and verify status/audit actor/time plus public-catalog visibility.
6. Reject another quiz with and without a note; verify the note/state is visible only to its creator and content remains unpublished.
7. Attempt approve/reject as a non-admin and directly call the RPC; verify denial and no data change.
8. Complete an attempt on an approved quiz; verify attempt and answer rows are associated with the attempting user and correct quiz, not the quiz creator.
9. Exercise empty questions, wrong option count, missing correct answer, inactive subject, editing while pending, and AI/provider failure; no partial/success-shaped record is created.
10. Run existing admin quiz CRUD/generation, published catalog, quiz player, attempt, and statistics regression tests.

## Commands
- Flutter targeted tests: `flutter test test/ai_planner/ai_quiz_generation_test.dart test/ai_planner/ai_quiz_draft_flow_test.dart` plus new quiz-library/moderation integration tests.
- Admin type/build checks: `npm run build` and targeted test command configured by `package.json`.
- Database: run the repository's Supabase migration/test workflow against a disposable database; never apply test fixtures to production.

## Implementation validation record
- Flutter targeted validation: 14 tests passed, including saved-quiz reopen navigation, attempt-result navigation, quiz-draft validation, existing generation/draft flow, creator-library/history widgets, repository use-case forwarding, and quiz review-state models.
- Admin validation: `npm run build` passed (TypeScript check and Vite production build). This repository currently has no configured admin unit-test runner/script.
- Supabase SQL/RLS validation: test coverage is in `supabase/tests/user_quiz_moderation_test.sql`, but execution is pending because local Supabase cannot inspect/start the database without Docker or Podman. No migration was applied to the linked production project.
