# Data Model: AI Learning Workspace

## AI Conversation

- `id`: string identifier; persisted as `ai_chats.id`.
- `ownerId`: authenticated Supabase user ID; required for every read/write.
- `title`: display title derived from the first user prompt, if available.
- `createdAt`, `updatedAt`: timestamps used for ordering and history.
- `messages`: ordered list of `AI Message` records.

## AI Message

- `id`, `chatId`, `ownerId`: identifiers and ownership boundary.
- `role`: `user` or `assistant`.
- `content`: non-empty message text.
- `createdAt`: ordering timestamp.
- `sourceDocumentId`: optional; only set when the user selected a favorite document for this request.

## AI Summary

- `id`, `ownerId`: persisted identifier and owner.
- `sourceType`: `saved` for a selected favorite document or `uploaded` for a transient file, matching the current database constraint.
- `sourceDocumentId`: nullable favorite document reference.
- `sourceName`: displayed document title or uploaded filename.
- `content`: non-empty generated summary content.
- `createdAt`: history ordering timestamp.
- `modes`: required outputs `brief`, `detailed`, and `mind_map` generated from the same source.
- `mindMap`: required structured output for `mind_map`, with a non-empty root label and nested topic nodes; missing or empty output is a generation failure.

## Study Roadmap

- `id`, `ownerId`: persisted identifier and owner.
- `goal`: user-provided goal, 1–1000 characters.
- `content`: validated object with `title`, `overview`, and ordered `weeks`; each week has `focus` and dated day entries (`YYYY-MM-DD`) with task strings, planned minutes, and a validated UTC `start_time`/`end_time` window that does not overlap confirmed class events.
- `basedOnStats`: owner-scoped generation inputs, including recent learning sessions, unfinished reading, and confirmed schedule availability.
- `createdAt`: generated result timestamp. Regeneration creates a separate record.

## Generated Quiz Draft

- `sourceDocumentId` or transient uploaded source descriptor: explicitly selected source.
- `ownerId`: current authenticated user, retained in the in-memory draft; persistent saving and moderation belong to feature 005.
- `questions`: validated generated questions with type, prompt, choices/answer/rationale as required by the quiz flow.
- `status`: local draft until the user confirms handoff; downstream user-created quiz flow owns persistence and moderation.

## Mind Map Node

- `label`: non-empty topic text.
- `children`: ordered list of child nodes; an empty list marks a leaf.

## Invariants

1. No content is added to a prompt unless selected by the user or explicitly authorized by the feature (current user's schedule/learning data for roadmap).
2. Every history record is queried and written under the current user; RLS remains authoritative.
3. Selected document access is rechecked on the server when the request is executed.
4. Uploaded source bytes are transient; size/type validation occurs before expensive model work.
5. Failed extraction, empty model output, malformed structured output, timeout, or persistence failure is an error state and cannot be shown as success.
6. Summary citations are limited to verifiable source title in this design; page/passage references require stable extraction offsets.
