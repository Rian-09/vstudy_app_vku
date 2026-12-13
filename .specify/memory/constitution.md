# V-Study Constitution

## Core Principles

### I. Preserve the Existing Product Boundaries

The end-user application is Flutter/Dart under `lib/`; the administration
application is React/TypeScript under `src/`. Keep changes within the owning
application unless a user journey explicitly crosses the boundary, such as
user quiz moderation. Reuse the repository's existing feature, repository,
datasource, and provider patterns before introducing new abstractions.

### II. Supabase Data Must Be User-Scoped

Supabase is the shared source of truth for signed-in user and catalog data.
Every user-owned record must remain scoped to its authenticated owner and
protected by database policies. Database changes must use reviewed,
forward-compatible migrations. Never put service-role keys or AI provider
secrets in a client app, weaken row-level security to make a feature work, or
expose another user's private content.

### III. Specify Observable User Behavior

Specifications describe user goals, observable behavior, edge cases, and
acceptance scenarios before implementation details. Follow approved UX/UI
designs and preserve existing behavior unless a spec explicitly changes it.
Keep loading, empty, success, and error states explicit. Record unresolved
decisions as `[NEEDS CLARIFICATION: ...]`; do not silently turn guesses into
requirements.

### IV. Treat Learning Metrics as Defined Product Data

Reading time, quiz time, general app foreground time, quiz results, reading
progress, and daily goals are distinct data. A plan must identify which event
contributes to each displayed metric and prevent double counting across local
and remote records. Home and Statistics must read the same goal and activity
definitions.

### V. Protect Student Content in AI Flows

AI may use only content the signed-in user selected or uploaded, plus that
user's own schedule when the feature requires it. Do not silently include
unselected documents or another user's data. Surface AI, upload, parsing, and
network failures as errors; do not present fabricated output as a successful
response.

### VI. Verify the Behavior That Changed

Add focused tests for new business rules and edge cases. Run the smallest
relevant validation first, then `flutter analyze` and targeted Flutter tests
for Flutter changes; run the TypeScript build for admin changes. Review every
database migration and its RLS behavior when data access changes. Do not claim
a feature is complete based only on a successful build.

## Technical Constraints

- Flutter/Dart user app and React/TypeScript admin app remain separate clients.
- Reuse existing Supabase tables, Edge Functions, local persistence, OCR, and
  feature services when they satisfy the approved behavior.
- Keep secrets server-side. Client requests must use the authenticated
  Supabase session and existing authorization policies.
- Keep product copy and user-facing errors in Vietnamese, following existing
  localization and UI conventions.
- Treat repository code, migrations, tests, and approved design references as
  implementation evidence. Older README descriptions may be stale and must
  not override current code or database behavior.

## Development Workflow

For each bounded feature, review its spec, resolve required clarification,
create a plan and tasks, run consistency analysis, then implement and converge.
Work on one feature spec at a time. Do not start implementation while a
blocking `[NEEDS CLARIFICATION]` affects data ownership, security, or the
observable acceptance criteria.

## Governance

This constitution applies to all V-Study feature specifications and
implementations. A feature plan that conflicts with these principles must
revise the plan or explicitly propose a constitution amendment for review.
Keep the principles practical and update this document when the project
architecture or agreed product rules change.

**Version**: 1.0.0 | **Ratified**: 2026-11-23 | **Last Amended**: 2026-11-23
