# User App Feature Specs

These are draft, user-facing feature specifications for the existing V-Study
product. They are not implementation plans. Resolve the marked questions and
review the relevant UX/UI before generating a plan or changing application
code.

## Recommended order

| Order | Spec | Depends on |
|---|---|---|
| 1 | [Study goals and time tracking](001-study-goals-time/spec.md) | Existing auth and Supabase user identity |
| 2 | [Document library](002-document-library/spec.md) | Existing document catalog and user data |
| 3 | [Weekly timetable OCR](003-weekly-timetable-ocr/spec.md) | Existing schedule and OCR features |
| 4 | [AI learning workspace](004-ai-learning-workspace/spec.md) | Document favorites, uploads, and schedule |
| 5 | [User-created quizzes](005-user-created-quizzes/spec.md) | AI quiz generation and admin moderation |
| 6 | [Home and statistics](006-home-statistics/spec.md) | Goals, reading/quiz activity, documents, and schedule |

Specs 1–3 can be clarified independently. Spec 4 depends on the selected
document and schedule behavior. Spec 5 crosses the Flutter user app, Supabase,
and React admin app. Spec 6 composes data defined by the earlier specs.

## Use Spec Kit

In GitHub Copilot Chat, work on **one spec at a time**:

1. From PowerShell at the repository root, select the existing spec. For
   example, to activate the first spec:

   ```powershell
   .\.specify\scripts\powershell\create-new-feature.ps1 -AllowExistingBranch -Number 1 -ShortName "study-goals-time" "Track study time and daily learning goals"
   ```

   Use the number and slug from the table above for another spec.
2. Resolve its `[NEEDS CLARIFICATION]` items with `/speckit-clarify`.
3. Run `/speckit-plan` with the existing Flutter/Supabase architecture and
   relevant migrations as context.
4. Generate tasks with `/speckit-tasks`; check cross-artifact consistency with
   `/speckit-analyze`.
5. Implement a bounded batch with `/speckit-implement`, validate it, then use
   `/speckit-converge` before moving to the next feature.

Do not run `/speckit-implement` against all six specs as one batch. The current
drafts intentionally have no `plan.md` or `tasks.md`; those are generated only
after clarification and review.

## Decisions still needed

- What should the new-user Home fallback show: globally popular content,
  admin-curated content, or another recommendation?
- Which three summary modes are required by the approved UX/UI?
- Which file types and size limits are allowed for AI uploads, and how long
  are uploaded files retained?
- Which question types may an AI-generated quiz contain? The current
  administrator quiz schema has multiple-choice questions with four options.
- What are the exact timetable image/layout conventions, class-period times,
  and academic-term/repeat rules? The shared weekly screenshot is a reference,
  not yet the final OCR acceptance set.
- Should general app foreground time persist locally only or synchronize
  across devices? It must remain distinct from qualifying study time.
- What moderation states and rejection/editing actions should be available to
  quiz authors and administrators?
