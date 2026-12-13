# AI Gateway Contract

All requests require `POST` with the signed-in Supabase bearer token. The Edge Function derives `owner_id` from the validated token; callers cannot choose another owner. AI provider credentials remain server-side.

## Actions

| Action | Input | Success | Failure |
|---|---|---|---|
| `ask` | question, optional chat ID, optional selected document ID/context | answer, persisted user/assistant messages, chat ID | unauthorized, inaccessible source, empty/malformed answer, provider or persistence failure |
| `summarize` | authorized document ID from All/Favorites or transient PDF/image, DOCX/PPTX, or supported text payload | summary ID, brief and detailed content, structured mind-map root/nodes, source name, source ID when applicable | inaccessible/unreadable or unsupported source (including legacy DOC/PPT), upload >15 MiB, extracted text >100,000 chars, empty/malformed content or mind map, persistence failure |
| `summary_history` | none | current owner's summaries, newest first, capped page | unauthorized or query error |
| `roadmap` | goal (1–1000 chars) | validated roadmap, owner-scoped stats and schedule basis, insufficient-data flag | unauthorized, unavailable inputs, malformed model output, persistence failure |
| `generate-quiz` function | exactly one explicitly selected favorite document or transient PDF upload (≤15 MiB), quiz parameters | validated editable in-memory quiz draft for handoff | invalid source/options, unsupported upload, extraction failure, malformed output, provider failure |

## Security and data rules

- Validate the JWT and use it for all Supabase queries so RLS applies.
- Re-fetch the selected document at request time and verify the caller may read it.
- Never accept a client-supplied owner ID as an authorization decision.
- Keep uploads transient; persist generated history under the authenticated owner.
- Return a non-success HTTP status and stable error code when processing fails; never return fallback/fabricated content as successful output.
- The response may identify a document by title/source name. Page-level citations are omitted unless extraction supplies verifiable page offsets.

Quiz generation is a separate Supabase Edge Function (`generate-quiz`), not an `ai-gateway` action.
