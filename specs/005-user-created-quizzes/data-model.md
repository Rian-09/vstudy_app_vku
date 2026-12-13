# Data Model: User-Created Quizzes

## Quiz

Extend `public.quizzes`:
- `id`: UUID primary key.
- `created_by`: authenticated creator UUID; existing field, required for user submissions.
- `subject_id`, `title`, `description`, `duration_minutes`, `mode`, `shuffle_options`: existing catalog metadata.
- `source_type`: `favorite_document | uploaded`; identifies the source selected for generation.
- `source_document_id`: nullable document UUID for favorite-document generation; null for an uploaded source.
- `is_published`: existing public-catalog gate; false until admin approval.
- `review_status`: `private | pending | approved | rejected`; default `private` for creator submissions. Existing administrator catalog rows must retain their behavior and receive a compatible approved/legacy state.
- `submitted_at`: nullable timestamptz.
- `reviewed_by`: nullable administrator UUID.
- `reviewed_at`: nullable timestamptz.
- `rejection_note`: nullable text, shown to creator only for rejected content.
- `created_at`, `updated_at`: existing timestamps.

### Rules and transitions
- A private quiz belongs to `created_by`, is invisible to other learners, and is not in public catalog.
- `private -> pending` requires creator ownership and valid complete quiz content.
- `pending -> private` allows creator withdrawal; retain audit trail and clear active submission fields.
- `pending -> approved` requires `is_admin_user()`, sets reviewer/time and `is_published=true` atomically.
- `pending -> rejected` requires `is_admin_user()`, stores reviewer/time and optional note, keeps `is_published=false`.
- Creator edits and deletion are denied while pending; the creator must withdraw to private before editing or deleting. Rejected content remains private; owner may revise and submit again.
- Only the moderation RPC may transition a user-created quiz to approved/published.

## Quiz Question and Option

Reuse `public.quiz_questions` and `public.quiz_options`:
- `quiz_questions.question_text`: non-empty question text; `quiz_id`, explanation, and stable sort order retain their existing schema semantics.
- Each question has exactly four `quiz_options` rows. `quiz_options.option_text` is non-empty; `option_index` is unique per question and ranges from 0 through 3; `is_correct` marks exactly one of the four options as correct.
- Question edits/deletion must retain existing protection where attempts or active sessions exist.

## Moderation Decision

Use quiz review fields plus existing `admin_audit_logs` for every submit, withdraw, approve, reject, and re-submit action. Audit records identify quiz, actor, action, timestamp, and rejection-note metadata; do not expose internal audit rows to ordinary users.

## Quiz Attempt

Reuse `public.quiz_attempts` and `public.attempt_answers`:
- `owner_id` is the authenticated learner who attempted the quiz (not necessarily its creator).
- `quiz_id` links attempt/results to the quiz.
- Results remain owner-scoped and continue contributing to existing statistics according to current quiz completion behavior.

## Authorization summary

| Actor | Quiz read | Edit private | Submit/withdraw | Review | Published catalog |
|---|---|---|---|---|---|
| Creator | Own private/review states | Own private or rejected only | Own eligible quiz | No | Normal published rows |
| Other learner | Published only | No | No | No | Published only |
| Administrator | All | Existing admin management | Administrative override per admin UX | Pending only | Published catalog |
