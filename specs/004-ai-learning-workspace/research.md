# Research: AI Learning Workspace

## Decisions

### Summary modes

- **Decision**: Use the existing three tabs: **Ngắn gọn**, **Chi tiết**, and **Sơ đồ**. Generate real brief, detailed, and structured mind-map outputs from the same selected source. If the mind-map output is missing or invalid, return an error rather than a successful empty mode.
- **Evidence**: `SummaryTabs` defines these labels in `lib/features/ai_planner/presentation/widgets/ai_widgets.dart`; `ai_summary_screen.dart` renders brief/detail tabs but the current gateway does not yet return structured mind-map data, so the gateway and UI need extending.
- **Rationale**: Preserve the existing product UI while satisfying the three-mode feature requirement with truthful output.
- **Alternatives considered**: Treating an always-empty tab as a completed mode does not satisfy FR-004.

### Upload formats, size, and retention

- **Decision**: Support PDF and common image bytes up to 15 MiB; extract text from DOCX/PPTX and common text formats up to 100,000 characters. Reject unsupported/unreadable sources, including legacy binary DOC/PPT files, with an actionable conversion hint. Uploaded bytes are transient and are not saved as a source file; the generated summary and its source name are persisted.
- **Evidence**: `ai-gateway/index.ts` enforces `MAX_UPLOAD_BYTES` (15 MiB) and `MAX_TEXT_CHARS` (100,000), extracts stored Office/text files, and sends supported PDF/images to Gemini; successful summaries insert into `ai_summaries`. `ai_pick_documents_screen.dart` extracts uploaded Office/text files before invoking the gateway.
- **Rationale**: Match enforcement already present on the server and avoid creating a new private file-retention lifecycle.
- **Alternatives considered**: Persisting uploaded originals would need storage lifecycle, deletion, and policy decisions not present in the current product flow.

### Document citations

- **Decision**: Identify the selected document by its title/source name in the UI. Page-number or passage citations are out of scope until extraction provides stable source offsets/page mapping; the answer must still be grounded only in the selected source.
- **Evidence**: Current `ai-assistant` accepts text context, and `ai-gateway` loads extracted text or a PDF. Neither contract returns page/segment offsets. The spec itself qualifies source identification by UX support.
- **Rationale**: Avoid fabricated citations while retaining truthful source identification.
- **Alternatives considered**: Asking the model to invent page citations cannot be verified and violates the AI content principle.

### Roadmap inputs and lifecycle

- **Decision**: Generate from the user's goal, their own recent study sessions and unfinished reading, and their confirmed schedule; treat fewer than three sessions as insufficient history and label the plan as basic. Persist each generated roadmap for its owner. Regeneration creates a new result; editing existing roadmap content is not part of the current screen/API contract.
- **Evidence**: `ai-gateway/index.ts` currently reads 60 days of `study_sessions` and unfinished `reading_progress`, persists `study_roadmaps`, and reports insufficient history. The existing `roadmap` gateway branch does not yet load confirmed schedule data; the Flutter schedule repository already provides owner-scoped events. Current UI has no saved-roadmap editor.
- **Rationale**: Extend the existing gateway rather than create a parallel roadmap API, add schedule constraints from the existing schedule source, and preserve prior generated results.
- **Alternatives considered**: Using static sample roadmap tasks or another account's schedule contradicts the spec and constitution.

### Owner privacy and failures

- **Decision**: Every gateway request uses the authenticated Supabase JWT; history queries and inserts must be protected by user ownership/RLS. Validate the selected favorite document at request time and return a failure if it is inaccessible or was removed. Never return a successful result for empty or malformed model output.
- **Evidence**: `ai-gateway` calls `auth.getUser`, applies the user JWT to its Supabase client, and `loadDocument` checks publication or ownership. Existing summaries insert only after validating generated content.
- **Rationale**: User selection does not replace server-side authorization, and stale selection must not widen data access.
- **Alternatives considered**: Client-only ownership checks are not a security boundary.

## Remaining unknowns

None block planning. Summary labels, gateway limits/storage behavior, source identification, and roadmap lifecycle were resolved from repository evidence. Mind-map output is now an explicit implementation requirement rather than an assumed existing capability; page citations remain out of scope until source offsets are available.
