# Quickstart: Weekly Timetable OCR

Manual acceptance outline for the implemented feature.

## Android/iOS

1. Sign in as a learner and open the calendar/schedule screen.
2. Start timetable import and choose either camera capture or photo-library upload.
3. Provide a JPEG/JPG or PNG of the approved VKU timetable reference. The grid has Monday–Sunday columns and period rows 1–10. Period start times are 07:30, 08:30, 09:30, 10:30, 11:30, 13:00, 14:00, 15:00, 16:00, and 17:00; each period is 60 minutes for overlap checks.
4. Verify progress is visible and the recognized draft keeps each class in its weekday and period, including blocks spanning adjacent periods.
5. Verify uncertain fields, overlapping study times, and duplicates against the saved schedule are called out. A duplicate uses the same weekday, subject ignoring case/diacritics/whitespace, and exact period range. Conflicting entries remain available for review.
6. Edit class details and choose no-repeat or weekly-repeat for each class.
7. Cancel and verify no changes were persisted. Repeat, confirm, and verify the corrected entries appear in the weekly/upcoming schedule for the signed-in learner and in that learner's roadmap input.
8. Try an unsupported, unreadable, or non-JPEG/PNG file and an image with no usable entries. Verify a Vietnamese error offers retry with another image or manual entry, without a false successful import.
9. Confirm a schedule while offline and verify the native local queue syncs after connectivity returns.

## Web

Open the Flutter web app in a desktop or mobile browser and start timetable OCR. Verify the app displays a clear Vietnamese message that scanning is unsupported on web and does not invoke native ML Kit, camera, or gallery OCR.

## Automated validation

Focused test command covering the weekly-draft model, parser, OCR datasource, import flow, review, persistence, upcoming calendar, and roadmap:

```powershell
flutter test test/ai_planner/ocr_schedule_draft_test.dart test/ai_planner/ocr_schedule_parser_test.dart test/ai_planner/mlkit_ocr_datasource_test.dart test/ai_planner/ai_roadmap_schedule_test.dart test/schedule/timetable_import_flow_test.dart test/schedule/timetable_import_review_test.dart test/schedule/timetable_import_persistence_test.dart test/schedule/timetable_upcoming_view_test.dart
```

Result: **28 tests passed**. `flutter analyze` completed for the whole workspace with **No issues found**. Manual camera/OCR recognition still requires an Android or iOS device; web intentionally reports OCR as unsupported.
