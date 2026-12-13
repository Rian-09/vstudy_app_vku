# Data Model: Weekly Timetable OCR

## ImportSession

One attempt to import one timetable image; in-memory only.

| Field | Meaning |
|---|---|
| `sourceImage` | JPEG/JPG or PNG captured from camera or selected from photo library. |
| `status` | One of `selecting`, `recognizing`, `reviewing`, `saving`, `completed`, `cancelled`, or `failed`. |
| `recognizedBlocks` | OCR text, bounding boxes, and reading order needed to retain row/column position. |
| `draft` | Editable `WeeklyScheduleDraft` produced from the recognized layout. |
| `diagnostics` | Uncertain, missing, unsupported, or overlapping-cell findings shown to the learner. |

## WeeklyScheduleDraft

An in-memory Monday–Sunday grid with periods 1–10. It is never persistent until explicit confirmation.

| Field | Meaning |
|---|---|
| `days` | Weekday columns represented by the VKU timetable reference, Monday through Sunday. |
| `periods` | Ordered period rows 1 through 10. Start times are 07:30, 08:30, 09:30, 10:30, 11:30, 13:00, 14:00, 15:00, 16:00, and 17:00; each period occupies 60 minutes for overlap detection. |
| `entries` | Collection of `ScheduleEntryDraft` values associated with a weekday and one or more occupied periods. |
| `validationIssues` | Missing fields, ambiguous OCR, duplicate candidates, and overlap warnings. |

Invariant: editing, cancelling, unsupported-platform use, or OCR failure must not save any schedule entry. Confirmation commits the complete reviewed draft through the existing repository flow.

Duplicate comparison uses the same weekday, subject name ignoring case, Vietnamese diacritics, and whitespace, and exact occupied period range. Any time intersection on the same applicable weekday is an overlap; both entries stay in the draft for review.

## ScheduleEntryDraft

| Field | Meaning |
|---|---|
| `weekday` | Weekday column detected or selected by the learner. |
| `period` | Period row(s) detected or selected by the learner. |
| `subject` | Recognized subject/class label; editable and may remain unresolved in a draft with a visible issue. |
| `location` | Optional recognized room/location. |
| `note` | Optional source text retained for correction. |
| `repeat` | Learner-selected recurrence: no repeat or weekly repeat, mapped to the existing schedule recurrence mechanism. |
| `confidence/diagnostics` | OCR uncertainty metadata sufficient to highlight fields needing review. |

The confirmed entry maps to the existing schedule/deadline model and uses the authenticated owner's ID through `ScheduleRepository`.

## Persistence and ownership

- Reuse `ScheduleRepository` and its Supabase `deadlines`/native Drift pathways.
- The repository remains the only persistence boundary; widgets do not access tables directly.
- Supabase operations remain owner-scoped (`owner_id`) and subject to existing RLS.
- Native offline saves continue through the existing outbox. Confirmed user changes must not be dropped if temporarily offline.
- Do not add a migration unless the existing recurrence field cannot represent the learner's no-repeat/weekly-repeat choice.

## Roadmap and upcoming schedule

Only confirmed schedule entries for the authenticated learner are supplied to upcoming-schedule and AI-roadmap views. In-memory draft entries must never affect either consumer.
