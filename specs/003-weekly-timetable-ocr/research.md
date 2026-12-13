# Research: Weekly Timetable Import and Editing

## Existing implementation

- **OCR dependency and platform:** `pubspec.yaml` already includes `google_mlkit_text_recognition` and `image_picker`. The current ML Kit datasource supports Android/iOS and rejects web. On web—including mobile browsers—the feature will show an explicit unsupported message and will not invoke OCR.
- **Current parser:** `OcrScheduleParser` recognizes date/time/subject/location patterns and creates dated drafts. It cannot preserve weekday-column or period-row relationships because the datasource discards OCR geometry.
- **Current import UX:** `CalendarScreen._scanTimetable` currently picks a photo-library image, parses flattened text, and opens a separate event form for each result. Replace this flow with camera/gallery selection and a single weekly review draft.
- **Persistence:** `ScheduleRepository` uses owner-scoped Supabase `deadlines` rows on web and local-first Drift cache/outbox on native platforms. Existing rows carry `repeat_rule`; preserve this repository and authorization boundary.
- **AI roadmap:** `AiService.roadmapTasks` is currently hard-coded and does not consume the user's schedule. Confirmed schedule data must be passed to upcoming-schedule and AI-roadmap consumers; unconfirmed draft data must not be used.

## Decisions from the user

- The learner chooses per class whether it repeats: no repeat or weekly repeat, using the existing schedule recurrence mechanism.
- Overlapping study hours produce a warning. Keep both entries available for review; do not silently remove or merge them.
- The supplied VKU screenshot is the approved design reference: Monday–Sunday columns, periods 1–10, and period start times 07:30, 08:30, 09:30, 10:30, 11:30, 13:00, 14:00, 15:00, 16:00, and 17:00. Each period is treated as 60 minutes for overlap checks.
- A duplicate means the same weekday, subject ignoring case, Vietnamese diacritics, and whitespace, and exact period range. Any time intersection on the same applicable weekday is a conflict; keep both entries for review.
- Allow camera capture or photo-library upload on Android/iOS. Accept JPEG/JPG and PNG. If unreadable or empty, let the learner retry with another image or enter the schedule manually.
- The Flutter web app reports OCR unsupported, including when opened from a mobile browser.

## Decisions grounded in the repository

- Reuse the current image picker, on-device ML Kit recognizer, Riverpod schedule controller, event editor patterns, and local-first repository.
- Extend OCR output to preserve text blocks/lines and bounding boxes before parsing a weekly grid; do not reconstruct grid columns from flattened text alone.
- Produce one editable weekly draft and persist only after explicit user confirmation. Persistence uses the existing owner-scoped schedule repository and retains native offline queuing.
- Keep unsupported-platform, unreadable-image, OCR, and ambiguity errors visible with retry/manual-entry paths.
- Do not add OCR dependencies, new backend services, direct widget-to-database calls, or schema migrations unless review proves the current storage model cannot represent one-time/weekly-repeat behavior.

## Alternatives considered

- **Add a new OCR package:** rejected for now because ML Kit already exists and the missing capability is retaining layout geometry.
- **Save each recognized class immediately:** rejected because it violates the edit/review/confirm flow and can leave a partially imported week if the learner cancels.
- **Use AI to infer a complete schedule from flattened text:** rejected because day/period association must be preserved and uncertain cells need user correction.
- **Run native ML Kit from Flutter web:** rejected because the current dependency is unsupported there; the product explicitly displays a web unsupported message.
