# Quiz Moderation Contract

All operations use the signed-in Supabase JWT and RLS. User IDs supplied by clients are never authorization inputs.

## Learner operations

| Operation | Input | Result | Authorization |
|---|---|---|---|
| Save generated quiz | validated quiz draft and source metadata | owner-scoped private quiz plus questions/options | authenticated owner; initial state private, unpublished |
| Submit for review | quiz ID | status pending, submitted timestamp | creator owns eligible private/rejected quiz; valid active subject and complete MCQ set |
| Withdraw submission | quiz ID | private/unpublished state; audit event | creator owns pending quiz |
| Edit quiz | quiz ID and complete draft | updated private/rejected quiz | creator owns and status is not pending/approved; existing attempt safety rules apply |
| List creator library | paging/filter | own quiz metadata, question count, review status, note | authenticated owner; owner scope enforced in query and RLS |
| List attempts | paging/filter | own attempts and quiz references | authenticated learner; owner scope enforced in query and RLS |

## Administrator operations

| Operation | Input | Result | Authorization |
|---|---|---|---|
| List moderation queue | paging/filter | pending quizzes with creator, subject, questions and submitted time | server verifies `is_admin_user()` |
| Approve | pending quiz ID | approved/published state and review actor/time | admin-only database RPC; atomic transition |
| Reject | pending quiz ID and optional note | rejected/private state and review actor/time/note | admin-only database RPC; atomic transition |

Admin actions must be written to `admin_audit_logs`. Non-admin review requests fail without mutation. Public catalog reads must never expose private, pending, or rejected user quizzes.

## Question payload

Each question must be a supported four-option multiple-choice item: non-empty prompt; four non-empty options at indices 0-3; one valid correct index; explanation within current admin/generation limits. Invalid drafts are not persisted as successful records.
