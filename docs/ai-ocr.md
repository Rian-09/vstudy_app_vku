# OCR schedule import

The AI screen's **Quét lịch** action uses on-device ML Kit text recognition.
Images are not uploaded. The parser recognizes common numeric dates
(`dd/MM/yyyy`, `dd/MM`, and `yyyy-MM-dd`), Vietnamese date phrases, and times
such as `08:30` or `8h30`. Dates without a year use the next matching date;
missing times default to 09:00. Review and edit every detected item before
saving it through the offline-first schedule repository.

ML Kit OCR is available on Android and iOS, not Web or desktop. The iOS plugin
uses Swift Package Manager and requires the Latin OCR resource bundle in the
Runner target's **Build Phases > Copy Bundle Resources**. Download
`LatinOCRResources.bundle.zip` from the plugin's documented ML Kit release
(9.0.2), verify SHA-256
`c790283599f67708c06fd93de61d96823ce2ad984ad00bfda5922afda0861758`, extract
the bundle, and add it to the Runner target. The iOS project already sets the
required `-ObjC` and `-all_load` linker flags.
