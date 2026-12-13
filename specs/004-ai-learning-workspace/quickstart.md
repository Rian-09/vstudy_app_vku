# Quickstart: AI Learning Workspace

## Prerequisites

- Flutter app configured with Supabase URL and anon key.
- Signed-in learner with access to the AI Edge Functions.
- Server-side AI provider key configured for the Edge Functions.
- Apply `supabase/migrations/202612050001_ai_learning_workspace_updates.sql` before deploying the updated chat client/functions; it adds chat ordering and per-message source metadata.
- At least one published document for document-context and summary scenarios; it need not be favorited.

## Validation scenarios

1. **General chat**: ask a question without selecting a document; verify the response and ordered conversation history.
2. **Document-grounded chat**: select one favorite document, ask a question, and verify the answer identifies that source where supported. Remove/revoke the source before submitting and verify a clear failure.
3. **Summary modes**: summarize a published document from All (even when not favorited), then upload PDF/images, DOCX/PPTX, and supported text files (maximum 15 MiB); verify Ngắn gọn, Chi tiết, and a non-empty generated Sơ đồ mind map, source name, and saved history. Uploaded files remain selected in the device list after returning from their summary. Legacy DOC/PPT, unsupported type, unreadable content, empty text, invalid/empty mind map after one repair attempt, and over-limit files must fail with actionable guidance and no fabricated summary.
4. **Roadmap**: generate with a goal, learning history, unfinished reading, and confirmed class schedule; verify no proposed study task overlaps one-time or recurring classes or another proposed study window, and that the result is saved. With no schedule/history, verify the app explains the missing inputs and does not invent classes.
5. **Quiz handoff**: generate from exactly one explicitly selected favorite document or uploaded PDF (maximum 15 MiB); verify all generated questions and answer choices open in an editable draft. The draft remains in memory and no quiz is persisted or published when the learner confirms starting practice.
6. **Privacy**: sign into a second user and verify chats, summaries, roadmaps, and generated history from the first user are inaccessible.
7. **Failures**: simulate timeout, malformed/empty model response, extraction failure, and persistence failure; each must show an error and no success state.

## Focused automated validation

```powershell
flutter test test/ai_planner
flutter analyze
```

For Edge Function changes, run the repository's Deno tests if present and SQL/RLS tests for any migration. No provider secret belongs in Flutter build defines.

## Validation recorded during implementation

- `flutter test test/ai_planner`: passed.
- `flutter analyze`: passed with no issues.
- Deno Edge Function tests were not run because Deno is not installed in the current environment.
- The SQL/RLS test was authored but not executed because the local Supabase database is not running in this environment.
