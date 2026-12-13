# Feature Specification: Weekly Timetable Import and Editing

**Feature Branch**: `003-weekly-timetable-ocr`
**Created**: 2026-11-23
**Status**: Ready for implementation
**Input**: User request to scan the VKU weekly timetable image, review and correct recognized classes, and use the saved schedule for the learner and AI study roadmap.

## User Scenarios & Testing

### User Story 1 - Import a weekly timetable (Priority: P1)

As a learner, I want to take a photo of or upload my timetable so the app can recognize the weekly classes without requiring me to enter each class manually.

**Why this priority**: A saved weekly schedule enables upcoming-class reminders and schedule-aware study planning.

**Independent Test**: On Android or iOS, capture or select a readable VKU timetable image and verify that the result retains weekday, period, course, and location where visible. On web, verify that the user receives a clear unsupported-platform message, including when using a mobile browser.

**Acceptance Scenarios**:

1. **Given** the learner is using Android or iOS and starts timetable import, **When** they choose camera or photo library and provide a readable JPEG/PNG image, **Then** the app presents recognized weekly entries for review.
2. **Given** text or a cell is missing or uncertain, **When** the draft is shown, **Then** the uncertain fields are visibly editable and are not silently treated as confirmed.
3. **Given** recognition produces no usable entries or the image cannot be read, **When** processing ends, **Then** the learner can try another image or enter the schedule manually, and no empty result is saved as a successful import.
4. **Given** the learner uses the Flutter web app, including from a mobile browser, **When** they request timetable OCR, **Then** the app clearly explains that scanning is unsupported on web and does not start a broken camera/gallery OCR flow.

### User Story 2 - Correct and save the timetable (Priority: P1)

As a learner, I want to correct recognized entries and choose whether each class repeats before saving so my calendar and AI study plan use an accurate schedule.

**Why this priority**: OCR output may be imperfect; the learner must remain in control of persistent calendar data and recurrence.

**Independent Test**: Edit an incorrect course/time, choose a repeat setting, confirm the import, and verify the saved schedule shows the corrected values. Confirming a conflicting class displays a warning that identifies the overlapping study times.

**Acceptance Scenarios**:

1. **Given** the recognized draft is displayed, **When** the learner changes a course, day, period, time, or location and chooses whether it repeats, **Then** the draft reflects those corrections before save.
2. **Given** two classes overlap in time, **When** the draft is reviewed, **Then** the app warns the learner that study times overlap and leaves the entries visible for review; it does not silently remove or merge either entry.
3. **Given** the learner confirms the corrected draft, **When** the schedule is opened, **Then** saved classes appear in the weekly view with the approved weekday/period arrangement and chosen repeat behavior.
4. **Given** the learner cancels review, **When** the schedule is reopened, **Then** no entries from the unconfirmed draft have been persisted.

## Edge Cases

- The image is blurred, cropped, rotated, or missing one or more weekday columns.
- Multiple classes overlap or one class spans adjacent periods.
- A period number is recognized but its clock time is not.
- The image contains several weeks, dates, or class groups; the learner must review the selected weekly grid before saving.
- An imported class duplicates an existing recurring event; show it as a conflict for review rather than silently discarding it.
- The learner edits a draft but loses network connectivity before saving; preserve confirmed changes through the existing native offline queue.
- A file is not JPEG/PNG or cannot be decoded; show a Vietnamese error with retry and manual-entry actions.

## Requirements

### Functional Requirements

- **FR-001**: On Android and iOS, users MUST be able to choose either camera capture or photo-library upload to provide a timetable image.
- **FR-002**: The recognition result MUST preserve weekday and period structure; it MUST NOT flatten the grid in a way that loses the association between a class and its day/period.
- **FR-003**: The app MUST present an editable draft before writing recognized entries to the user's schedule.
- **FR-004**: Users MUST be able to correct the recognized day, period, time, course name, and location when those fields are supported by the approved design.
- **FR-005**: The app MUST allow the user to confirm or cancel the import.
- **FR-006**: Saved schedule entries MUST be scoped to the current user and available to the user's upcoming-schedule view and AI roadmap.
- **FR-007**: Recognition failures and ambiguous fields MUST be surfaced for correction; the app MUST NOT silently save guessed entries.
- **FR-008**: The grid MUST follow the supplied VKU timetable reference: weekday columns Monday through Sunday, period rows 1 through 10, class blocks associated with their day and occupied period(s), and these period start times: 1=07:30, 2=08:30, 3=09:30, 4=10:30, 5=11:30, 6=13:00, 7=14:00, 8=15:00, 9=16:00, 10=17:00. Treat each period as 60 minutes when calculating overlaps. Use Vietnamese weekday and period labels consistent with the reference.
- **FR-009**: For each recognized class, the learner MUST be able to choose no repeat or weekly repeat. The selected behavior MUST be saved using the existing schedule recurrence mechanism.
- **FR-010**: When two draft classes have overlapping times, the app MUST warn the learner that study hours conflict and keep both entries available for review; it MUST NOT silently remove or merge an entry.
- **FR-011**: Image input MUST accept common JPEG/JPG and PNG files. If the file is unsupported, unreadable, or produces no usable entries, the app MUST offer retry with another image or manual schedule entry.
- **FR-012**: Timetable OCR MUST be available in the Android and iOS apps. On Flutter web, including mobile browsers, the app MUST show a clear unsupported message and MUST NOT try to run the native ML Kit OCR flow.
- **FR-013**: Before confirmation, the app MUST compare imported entries with the signed-in user's saved schedule, warn about duplicate classes and overlapping times, and MUST NOT silently remove or merge entries. A duplicate class is one with the same weekday, subject name normalized without case, Vietnamese diacritics, or whitespace, and exact occupied period range; any time intersection on the same applicable weekday is an overlap.

### Key Entities

- **Weekly timetable draft**: An unsaved collection of recognized weekly classes with fields the learner can correct and per-class repeat selection.
- **Timetable entry**: A user-owned class occurrence or weekly recurrence associated with a weekday, period/time, course, and optional location.
- **Recognition issue**: A missing, conflicting, overlapping, or low-confidence field that requires learner review.

## Success Criteria

### Measurable Outcomes

- **SC-001**: No imported schedule entry is persisted before explicit user confirmation.
- **SC-002**: Every saved class retains its weekday and period/time mapping when reopened in the weekly view.
- **SC-003**: Users can correct every recognized field required by the approved design and choose its repeat behavior before saving.
- **SC-004**: Upcoming-schedule and AI roadmap views use only the signed-in user's confirmed schedule.
- **SC-005**: Overlapping draft entries produce a visible conflict warning and remain available for user review.
- **SC-006**: Android/iOS offer camera and photo-library input; web displays the unsupported-platform message without invoking OCR.
- **SC-007**: A draft class that duplicates or overlaps the signed-in user's saved schedule produces a visible warning, and both entries remain available for review.

## Approved Decisions

- Repeat behavior is selected by the learner for each class: no repeat or weekly repeat, using the existing schedule recurrence mechanism.
- Overlapping study times are warned about; entries are not automatically removed or merged.
- The supplied VKU screenshot is the approved grid reference. Period starts are 07:30, 08:30, 09:30, 10:30, 11:30, 13:00, 14:00, 15:00, 16:00, and 17:00 for periods 1–10; each period occupies 60 minutes for overlap detection.
- A duplicate is the same weekday, subject name ignoring case, Vietnamese diacritics, and whitespace, and exact period range. Any time intersection on the same applicable weekday is an overlap.
- Accept JPEG/JPG and PNG. If an image cannot be read, allow retry or manual entry.
- Android/iOS use the normal native camera/photo-library OCR flow. Flutter web, including mobile web browsers, reports that OCR is unsupported.
