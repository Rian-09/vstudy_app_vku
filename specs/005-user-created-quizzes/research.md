# Research: User-Created Quizzes and Moderation

## Decisions

### Quiz schema and ownership
- **Decision**: Extend the existing `public.quizzes` catalog rows with owner/moderation metadata; keep question, option, quiz-attempt tables and the four-option MCQ player. Private rows remain `is_published=false`; only an approved review action can set them published.
- **Evidence**: `supabase/migrations/202611090002_create_core_schema.sql` defines `quizzes.created_by`, `is_published`, four indexed options, and owner-scoped `quiz_attempts`; `QuizService` loads published catalog quizzes only.
- **Rationale**: Reuses the player and catalog and avoids a parallel quiz/question store.
- **Alternatives considered**: Separate user quiz tables would duplicate question, option, and attempt flows.

### Moderation state machine
- **Decision**: Persist explicit `private`, `pending`, `approved`, and `rejected` review status with audit actor/time and optional rejection note. On submission freeze creator edits but allow withdrawal to private. A rejection remains private; edits/re-submission require a new submission action. Rejection note is optional and displayed in-app; no email/push notification.
- **Evidence**: These lifecycle choices were confirmed for this plan; existing `admin_audit_logs` and admin quiz RPC establish audit and privileged mutation patterns.
- **Rationale**: Keeps review snapshots stable while giving creators a safe way to withdraw.
- **Alternatives considered**: Allowing edits during review could change content while administrators inspect it; notifications beyond in-app require an unimplemented delivery system.

### Publication authorization
- **Decision**: Use a reviewed Supabase migration to scope quiz reads/writes and a server-side admin-only RPC for approve/reject. The React admin UI calls that RPC; never rely on hidden buttons or client role claims. Public catalog queries continue to require `is_published=true`.
- **Evidence**: Existing quiz RLS admits published rows and admin writes; `admin_save_quiz` checks `is_admin_user()` and is granted only to authenticated users.
- **Rationale**: Preserves published catalog isolation and centralizes decision authorization.
- **Alternatives considered**: Client-side updates or broad RLS policies would allow privilege escalation or expose private quizzes.

### Quality validation
- **Decision**: Accept only non-empty title, valid active subject, supported mode/duration, and a bounded non-empty question set. Every question must have prompt, exactly four non-empty options, one correct option index, and explanation text within existing limits. Reject incomplete AI output before persistence.
- **Evidence**: Existing `admin_save_quiz` enforces active subject, title, mode, duration, four options, correct index; `generate-quiz` validates a strict MCQ response schema.
- **Rationale**: Same quality bar as the existing quiz player and admin editor.
- **Alternatives considered**: Adding question types requires player, storage, admin-editor, and attempt changes outside this feature.

### Results and attempts
- **Decision**: Retain `quiz_attempts` and `attempt_answers` as the single attempt history. Extend quiz library/history queries to show creator-owned saved states separately from attempts; attempts remain owned by the attempting user and tied to quiz ID.
- **Evidence**: Existing schema and `QuizService` persist owner-scoped attempts and answers.
- **Rationale**: Avoids duplicating result storage and maintains existing statistics semantics.

## Implementation implications
- New migration(s) must preserve existing administrator-created quizzes and published catalog behavior, add owner/review fields and indexes, and replace or extend quiz RLS with owner/admin/published predicates.
- Flutter needs creator-library and submission-state UI plus persistence; React admin needs a pending-review queue, decision details, and audit feedback.
- Integration tests must cover cross-user visibility, inactive/non-admin rejection, publish transition, attempts, and existing admin catalog regression.
