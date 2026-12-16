# Tài liệu kỹ thuật dự án V-Study

> Tài liệu được tổng hợp từ mã nguồn và cấu hình trong repository. Các giới hạn ghi dưới đây là giới hạn được thể hiện trong mã hiện tại; quota thực tế còn phụ thuộc cấu hình Supabase đã deploy và gói dịch vụ.

## 1. Tổng quan

V-Study là hệ thống học tập gồm ba phần chính:

| Thành phần | Công nghệ | Vị trí |
|---|---|---|
| Ứng dụng người học | Flutter/Dart, Riverpod, Drift | `lib/`, `android/`, `ios/`, `web/`, `windows/`, `macos/`, `linux/` |
| Dashboard quản trị | React 19, TypeScript, Vite, React Router, TanStack Query | `src/` |
| Backend | Supabase Auth, PostgreSQL/RLS, Storage, Edge Functions (Deno/TypeScript) | `supabase/` |

Ngoài ra, `specs/` lưu đặc tả và kế hoạch chức năng; `docs/` lưu tài liệu kỹ thuật; `test/` chứa Flutter tests. Đây là monorepo: ở root có cả `pubspec.yaml` lẫn `package.json`.

## 2. Cấu trúc mã nguồn

### Flutter (`lib/`)

Mã Flutter chia theo feature và các lớp kiểu presentation/domain/data. Những feature lớn gồm `auth`, `documents`, `schedule`, `quiz`, `ai_planner`, `progress`, `profile`. `lib/core/` chứa thành phần dùng chung (router/shell, database cục bộ, sync, lỗi, widget). Mỗi feature thường có `data/datasources`, `data/repositories`, model; `domain/entities`, `repositories`, `usecases`; `presentation/screens`, `providers`, `widgets`.

- Điểm vào: `lib/main.dart`.
- Quản lý state/dependency: Flutter Riverpod.
- CSDL offline: Drift/SQLite; schema/migration nằm trong `lib/core` và các feature.
- Điều hướng: router và shell trong `lib/core/presentation`.
- Tài nguyên giao diện: `assets/`, khai báo trong `pubspec.yaml`.

### Dashboard quản trị (`src/`)

`src/main.tsx` khởi động React; `src/App.tsx` cấu hình app/routes. `src/features/` chia theo `auth`, `dashboard`, `documents`, `quizzes`, `catalog`, `users`. Các service ở từng feature truy cập Supabase qua `src/lib/supabase/client.ts`; `src/components/ui/` và `src/lib/` là thành phần dùng chung. Cấu hình build nằm ở `vite.config.ts`, `tsconfig.json`, Tailwind/PostCSS.

### Supabase

- `supabase/migrations/`: schema, RLS, function SQL, Storage policies; phải áp dụng theo thứ tự thời gian/tài liệu migration.
- `supabase/seed/`: dữ liệu mẫu nội dung.
- `supabase/functions/`: `ai-gateway`, `ai-assistant`, `generate-quiz`.
- `supabase/tests/`: SQL tests cho RLS và moderation.
- `supabase/config.toml`: cấu hình phát triển Supabase local; không phải toàn bộ cấu hình runtime production.

## 3. Cài đặt, chạy và build

### Flutter app

Cài Flutter SDK phù hợp với Dart constraint `^3.13.2`, sau đó từ root:

```powershell
flutter pub get
flutter run -d chrome
# hoặc flutter run trên emulator/thiết bị đã kết nối
```

Build phát hành (chọn target phù hợp môi trường đã cài toolchain):

```powershell
flutter build apk --release
flutter build appbundle --release
flutter build web --release
flutter build ios --release
flutter build windows --release
```

Để kết nối backend, app nhận `SUPABASE_URL` và `SUPABASE_ANON_KEY` qua Dart defines; xem `.env.example` và `lib/main.dart`. Không đưa service-role key hoặc Gemini key vào app. Ví dụ:

```powershell
flutter run --dart-define=SUPABASE_URL=https://<project>.supabase.co --dart-define=SUPABASE_ANON_KEY=<anon-key>
```

iOS/Android/Desktop cần toolchain native tương ứng. ML Kit OCR chỉ hoạt động trên Android/iOS; xem `docs/ai-ocr.md` về resource bundle OCR Latin trên iOS.

### Admin web

```powershell
npm ci
npm run dev
npm run build
npm run preview
```

Build script thực hiện TypeScript project build rồi Vite production build. Cấu hình Supabase phía web lấy từ biến môi trường Vite (xem `.env.example` và `src/lib/supabase/client.ts`); chỉ dùng anon key ở client, còn thao tác nhạy cảm phải kiểm tra role/RLS/backend.

### Supabase local / triển khai backend

Cần Supabase CLI/Docker cho local stack. Kiểm tra `supabase/config.toml`, migration và secrets; chạy local bằng Supabase CLI theo môi trường phát triển, sau đó kiểm tra SQL/RLS trước khi áp dụng production. Các Edge Functions dùng Deno APIs và biến môi trường do Supabase inject. Gemini API key được cấu hình thành Function secret, không phải biến Flutter/web public. Tên secrets/deploy cụ thể cần theo từng function và tài liệu tương ứng.

## 4. Cơ sở dữ liệu và cách xây dựng

### PostgreSQL/Supabase

Supabase Auth quản lý danh tính; `public.profiles.id` liên kết với `auth.users.id` (không có bảng app-facing `public.users`). Migration tạo schema theo giai đoạn: profiles; schema nội dung/lịch/quiz; Storage; dữ liệu học của user; audit/admin; folders, catalog/major; quiz RPC/settings; tài liệu; moderation; AI workspace; avatar. Danh sách chi tiết và ERD hiện có ở `docs/database.md`.

Các nhóm dữ liệu chính:

- `profiles`, `majors`, `subjects`: hồ sơ và danh mục.
- `deadlines`: lịch/deadline của người dùng.
- `quizzes`, `quiz_questions`, `quiz_options`: ngân hàng đề/câu hỏi.
- `quiz_attempts`, `attempt_answers`: lịch sử làm bài.
- `documents`, `document_folders`, `document_progress`: metadata thư viện, phân loại và tiến độ đọc/tải; nội dung file nằm trong Storage.
- `ai_plans`: kế hoạch AI đã lưu theo chủ sở hữu.

### Quy trình thêm/thay đổi schema

1. Tạo migration SQL mới có timestamp trong `supabase/migrations/`; không sửa migration đã áp dụng ở môi trường dùng chung.
2. Khai báo khóa ngoại, constraint, index, trigger và chính sách RLS tối thiểu cần thiết.
3. Với dữ liệu user, kiểm tra ownership bằng `auth.uid()`; với admin, dùng cơ chế `is_admin_user()`/RPC có kiểm soát thay vì tin role do client gửi.
4. Bổ sung/điều chỉnh SQL test trong `supabase/tests/` và cập nhật `docs/database.md`/seed nếu cần.
5. Thử trên môi trường local/dev, xác minh migration order, sau đó mới triển khai staging/production theo quy trình vận hành.

### Offline-first

Drift lưu dữ liệu cục bộ để hỗ trợ offline; repository/data source có thể đọc cache rồi đồng bộ Supabase. Khi thêm bảng local cần tăng schema version và viết migration không làm mất dữ liệu người dùng. Một số chức năng có fallback/cache riêng, do đó không phải mọi dữ liệu local tự động được đồng bộ hai chiều.

## 5. AI/ML: thư viện và luồng hoạt động

### Công nghệ

- **Google ML Kit Text Recognition** qua package Flutter `google_mlkit_text_recognition` (`^0.13.1`): OCR lịch trên thiết bị Android/iOS. Ảnh OCR không cần upload để trích chữ.
- **Gemini API**: được gọi từ Supabase Edge Functions, model mặc định trong nhiều function là `gemini-3.8-flash` (có thể override bằng secret `GEMINI_MODEL`). API key chỉ ở server.
- **`http`**, `archive`, Dart `convert` và parser riêng: giao tiếp backend, giải nén DOCX/PPTX và diễn giải stream/JSON.
- Không thấy package TensorFlow Lite hay model ML tự huấn luyện được khai báo trong `pubspec.yaml`; ML trên thiết bị ở đây chủ yếu là OCR ML Kit. Sinh nội dung AI dùng model Gemini server-side.

### Gateway / trợ lý / planner

Flutter `ai_remote_datasource.dart` gọi `ai-gateway`; function xác thực JWT, kiểm tra quyền/giới hạn payload, chuẩn hóa yêu cầu tới Gemini và hỗ trợ phản hồi streaming. `ai-assistant` là endpoint trợ lý riêng. `ai-study-planner` (được mô tả trong `docs/ai-planner.md`) lấy dữ liệu học đã được phép từ Supabase qua JWT người dùng, yêu cầu Gemini tạo kế hoạch, chỉ trả về các ID hợp lệ và lưu vào `ai_plans`. App cache kế hoạch trong Drift; khi mạng/function lỗi, dùng kế hoạch cache hoặc fallback deterministic từ dữ liệu cục bộ.

### Tóm tắt và tạo quiz

Tóm tắt/quiz nhận tài liệu đã có hoặc file người dùng chọn. `generate-quiz` đọc file được cấp quyền, trích text TXT/DOCX/PPTX; PDF được gửi để Gemini đọc; nội dung dài được lấy mẫu/chunk, JSON trả về được kiểm tra và thử lại một lần nếu sai định dạng. Dashboard quản trị cũng gọi function này, sau đó admin duyệt/lưu quiz theo RPC và quyền tương ứng.

### Nhập lịch bằng OCR

Ảnh được xử lý local bằng ML Kit, parser nhận dạng ngày phổ biến (`dd/MM/yyyy`, `dd/MM`, `yyyy-MM-dd`), cụm ngày tiếng Việt và giờ. Mục nhận diện được đưa ra màn review để người dùng sửa trước khi lưu qua schedule repository. Ngày thiếu năm chọn lần tới phù hợp; giờ thiếu mặc định 09:00. Không hỗ trợ Web/Desktop theo plugin hiện tại.

## 6. Tệp: chọn, upload, download và giới hạn

### Các giới hạn được tìm thấy trong code

| Luồng | Giới hạn phía app/function | Lưu ý |
|---|---:|---|
| Tệp đưa vào AI (tóm tắt/tạo quiz/gateway) | 15 MiB (15 × 1024² bytes) | Có kiểm tra ở Flutter và một số Edge Functions; function tạo quiz cũng kiểm tra file tải từ Storage. Thường chỉ một tài liệu được xử lý cho mỗi request tóm tắt. |
| Ảnh gửi AI / scan lịch | 15 MiB | Gateway/scan kiểm tra kích thước; OCR ML Kit tại thiết bị. |
| Avatar | 5 MiB | Bucket `profile-avatars` trong migration, chỉ JPEG/PNG/WebP. |
| Upload tài liệu thường (admin/web, Flutter) | Không thấy giới hạn app thống nhất trong các luồng upload được rà soát | Supabase local config ghi `50MiB` là default storage; cấu hình này không khẳng định giới hạn production của bucket `documents`. Cần xác minh cấu hình bucket production. |
| Tải file | Không thấy trần MB do app đặt | Phụ thuộc dung lượng object và network/platform/browser. |

Các con số 15 MiB là giới hạn do ứng dụng tự kiểm tra, không phải tuyên bố quota của Gemini/Supabase. Storage có thể có trần riêng theo project/bucket/gói và giới hạn request. Với upload tài liệu thường, nên bổ sung giới hạn client/server/bucket rõ ràng nếu cần cam kết con số. Picker của thư viện user lọc PDF/DOCX/PPT/PPTX; AI picker hiện chọn loại bất kỳ nên định dạng không được hỗ trợ có thể bị từ chối khi xử lý.

### Luồng file

1. **Tài liệu quản trị**: chọn file → upload vào private bucket `documents` → lưu metadata/path trong bảng `documents` → RLS/policy xác định quyền đọc/xuất bản.
2. **Tài liệu local cho AI**: FilePicker đọc bytes vào bộ nhớ app, kiểm tra 15 MiB, mã hóa/gửi tới Edge Function; file local này không nhất thiết được upload vào thư viện Storage.
3. **File đã lưu trong Storage cho AI**: function dùng JWT/RLS để lấy object, kiểm tra kích thước, trích xuất nội dung rồi gọi Gemini.
4. **Avatar**: upload bucket riêng `profile-avatars`, tên object gắn với UUID user; policy giới hạn owner.
5. **Download**: ứng dụng lấy file qua datasource/Storage rồi lưu hoặc mở theo nền tảng; Web dùng File System Access API nếu có, nếu không dùng picker/save fallback.

## 7. Biến môi trường và bảo mật

- Flutter: `SUPABASE_URL`, `SUPABASE_ANON_KEY` qua dart-defines.
- Admin web: biến Vite cho Supabase URL/anon key.
- Edge Functions: `GEMINI_API_KEY`, tùy chọn `GEMINI_MODEL`; Supabase inject URL/keys server-side.
- Không commit `.env` có secrets. `.env.example` là mẫu; file `.env` local không nên chia sẻ.
- Anon key có thể nằm ở client nhưng RLS là bắt buộc. Không bao giờ đóng gói Supabase service-role key hoặc Gemini key trong ứng dụng.

## 8. Mốc mã nguồn tham khảo

- Flutter dependencies: `pubspec.yaml`.
- Admin dependencies/scripts: `package.json`.
- Database/ERD/migration: `docs/database.md`, `supabase/migrations/`.
- AI planner và fallback: `docs/ai-planner.md`.
- OCR platform setup: `docs/ai-ocr.md`.
- OCR package: `lib/features/ai_planner/data/datasources/mlkit_ocr_datasource.dart`.
- AI client: `lib/features/ai_planner/data/datasources/ai_remote_datasource.dart`.
- Edge Functions: `supabase/functions/ai-gateway/`, `ai-assistant/`, `generate-quiz/`.
- Upload tài liệu Flutter: `lib/features/documents/data/datasources/document_remote_datasource.dart`.
- Upload file quản trị: `src/features/documents/documentService.ts`.
- Giới hạn avatar: `supabase/migrations/202612130001_profile_avatars.sql`.

## 9. Ghi chú độ chính xác

README gốc có một số nội dung lịch sử/mock và sơ đồ thư mục cũ; khi cần biết hành vi hiện tại ưu tiên mã `lib/`, `src/`, migrations và Edge Functions. Tài liệu này không khẳng định các migration/function đã được deploy trên mọi Supabase project, cũng không khẳng định quota storage production. Trước khi vận hành môi trường mới, đối chiếu project Supabase thực tế và secrets đã cấu hình.

## 10. Mic và Speech-to-Text

Trong app có hai luồng giọng nói cần phân biệt:

1. **Mic nhập deadline/lịch bằng lời nói** dùng package `speech_to_text` (`^7.5.0`), được bọc trong singleton `DeadlineSpeechService` ở `lib/features/schedule/data/datasources/deadline_speech_service.dart`. Screen gọi `initialize`, lấy danh sách locale, chọn `localeId`, bắt đầu `listen`, nhận transcript từng phần/kết quả cuối, rồi đưa chuỗi sang parser deadline (`deadline_voice_parser.dart`) để điền gợi ý tiêu đề/ngày/giờ. Người dùng vẫn cần xem/sửa trước khi lưu. Thời lượng nghe tối đa 30 giây, tự dừng sau 5 giây im lặng, chế độ dictation và hủy khi lỗi. Trạng thái/error được chuyển về giao diện để báo quyền microphone hoặc dịch vụ nhận dạng không khả dụng.
2. **OCR/quét thời khóa biểu** là nhận dạng chữ trong ảnh bằng `google_mlkit_text_recognition`, không phải Speech-to-Text. Ảnh xử lý local; sau OCR, parser tạo các bản nháp lịch để review.

Speech recognition đi qua dịch vụ speech của hệ điều hành/nền tảng, không phải model Gemini và không có nghĩa là âm thanh được gửi tới Edge Function AI. Khả năng ngôn ngữ/nhận dạng tùy thiết bị và locale cài đặt. Cần khai báo quyền microphone trong cấu hình Android/iOS và xử lý trường hợp người dùng từ chối quyền; test parser được chạy độc lập, còn test nhận giọng thật cần thiết bị có mic/dịch vụ speech.

## 11. Các form AI, đầu vào và chỉ dẫn (prompt)

Prompt trong các function là chỉ dẫn hệ thống/nội bộ phía server; người dùng thường không nhập hay sửa trực tiếp prompt. Form giao diện thu thập tham số có cấu trúc, kiểm tra dữ liệu, sau đó datasource đóng gói request. Không nên nhầm prompt với form: form là dữ liệu đầu vào (mục tiêu, tài liệu, số câu...), còn prompt là chỉ dẫn mà backend ghép với dữ liệu đó để yêu cầu model trả kết quả theo định dạng mong muốn.

| Công cụ AI | Form/đầu vào người dùng | Chỉ dẫn xử lý ở backend |
|---|---|---|
| Hỏi đáp/chat | Nội dung câu hỏi; có thể chọn câu hỏi gợi ý/tạo hội thoại | Trả lời tiếng Việt, rõ và đúng trọng tâm; dựa trên context/tài liệu nếu có; không chắc thì nêu rõ. Gateway lưu message user/assistant gắn với user và chat đã xác thực. |
| Tóm tắt tài liệu | Chọn tài liệu thư viện hoặc file từ thiết bị; chọn hành động tóm tắt | Chỉ dựa vào tài liệu, tạo `brief`, `detailed`, `mind_map`; không tự bịa; yêu cầu JSON đúng schema, kiểm tra node sơ đồ tư duy. |
| Tạo đề ôn | Chọn một nguồn tài liệu/file; chọn số câu (mặc định UI 10; request có giới hạn server), độ khó (UI: Dễ/Vừa/Khó), và chế độ/lựa chọn liên quan | Vai trò chuyên gia tạo câu trắc nghiệm cho sinh viên VKU; tạo số câu yêu cầu, lựa chọn/đáp án/giải thích theo schema; parse/validate trước khi trả về. Nếu JSON lỗi, thử sinh lại một lần với chỉ dẫn chỉ trả JSON đúng định dạng. |
| Lộ trình học | Mục tiêu học, môn và dữ liệu học tập liên quan (deadline, kết quả quiz, tài liệu đã xuất bản) | Lập kế hoạch theo dữ liệu Supabase được JWT/RLS cho phép; không nhận dữ liệu học tùy ý từ client; ràng buộc ID kết quả vào record được phép đọc; lưu kế hoạch theo owner. Khi lỗi, app có cache/fallback. |
| Quét lịch từ ảnh | Chọn/chụp ảnh bảng lịch | Không có prompt Gemini: ML Kit OCR + parser quy tắc tách ngày/giờ/sự kiện; người dùng kiểm tra bản nháp. |
| Mic deadline | Bấm mic, nói nội dung deadline bằng ngôn ngữ/locale thiết bị | Không có prompt LLM: Speech-to-Text tạo transcript, parser quy tắc diễn giải deadline và form cho phép xác nhận/sửa. |

Ví dụ ý nghĩa chỉ dẫn (diễn giải, không phải chuỗi prompt đầy đủ): “Bạn là trợ lý học tập V-Study; trả lời bằng tiếng Việt; chỉ dùng tài liệu đã cung cấp; trả đúng JSON schema”. Các prompt chi tiết đang nằm trong `supabase/functions/ai-gateway/index.ts`, `ai-assistant/index.ts`, `generate-quiz/index.ts`; chỉnh prompt cần giữ tương thích với validator/parser phía client và function.

**Form tạo đề hiện tại** trong `ai_create_test_screen.dart` có chọn số câu, độ khó, tài liệu đã chọn hoặc upload từ máy; chấp nhận PDF/ảnh/DOCX/PPTX và các định dạng văn bản phổ biến theo nhánh trích nội dung. Tệp tối đa 15 MiB. Sau khi sinh, app không lưu thẳng output chưa kiểm tra: đưa sang màn hình draft để người dùng duyệt/chỉnh.

**Form duyệt đề (human-in-the-loop)** trong `ai_quiz_draft_screen.dart` cho phép sửa tiêu đề/thông tin đề, nội dung câu hỏi, các lựa chọn, chọn đáp án đúng và sửa giải thích. Trước khi tiếp tục, app kiểm tra trường bắt buộc/đáp án/lựa chọn; sau đó người dùng lưu draft vào thư viện quiz cá nhân hoặc đi tiếp theo luồng tương ứng. Vì output model có thể sai, bước duyệt này là một phần quan trọng của chức năng.

## 12. Clean Architecture 3 lớp: cấu trúc và quy tắc áp dụng

Feature Flutter đang thể hiện rõ cách chia **Presentation – Domain – Data**, tức mô hình Clean Architecture 3 lớp ở mức cấu trúc thư mục. Ví dụ `ai_planner`:

```text
presentation/  Screen, widget, Riverpod provider; nhận input và hiển thị state
      ↓ gọi use case
domain/        Entity, repository interface, use case, quy tắc nghiệp vụ thuần
      ↑ implement interface
data/          Repository implementation, DTO/model, remote/local datasource,
               adapter tới Supabase, Drift, ML Kit hoặc plugin nền tảng
```

Quy tắc phụ thuộc: Presentation → Domain; Data → Domain (implement interface); Domain không import Flutter UI, Supabase, Drift hay plugin. Repository interface nằm ở Domain; implementation và chuyển đổi DTO/entity nằm ở Data. Dependency injection/provider tạo implementation và cấp cho use case. Luồng điển hình: screen gọi provider/use case → domain repository contract → data repository → datasource/plugin/API → map kết quả về entity → UI cập nhật state. Lỗi từ datasource nên được chuyển thành lỗi miền/thất bại có ý nghĩa, không để SDK exception rò rỉ xuyên tầng.

Đây là **mô tả kiến trúc áp dụng theo feature**, không phải cam kết rằng mọi file trong toàn repository đã tuân thủ tuyệt đối. Có feature/lớp cũ hoặc screen có thể còn xử lý logic/data trực tiếp. Khi mở rộng, ưu tiên chuyển logic nghiệp vụ sang use case/domain service, giữ widget trình bày và điều phối UI, đặt I/O ở datasource/repository data; không thêm import ngược từ domain lên data/presentation.

## 13. Kiểm thử tự động hiện có và quy định đề xuất

Repo có Flutter test suite trong `test/` với cả **Unit Tests** và **Widget Tests**. Unit test kiểm thử parser, model, repository, use case/service và logic đồng bộ/offline độc lập; widget test dựng màn hình/provider với fixture hoặc fake backend rồi kiểm tra hiển thị, tương tác, validate và chuyển trạng thái. Một số test tiêu biểu:

- AI: `test/ai_planner/ai_stream_parser_test.dart`, `ai_offline_fallback_test.dart`, `ai_quiz_generation_test.dart`, `ai_quiz_draft_flow_test.dart`, `ocr_schedule_parser_test.dart`, `user_quiz_draft_validation_test.dart`.
- Lịch/giọng nói: `test/schedule/deadline_voice_parser_test.dart`, cùng các test review/persistence/import lịch.
- Quiz: `test/quiz/quiz_models_test.dart`, `user_quiz_repository_test.dart`, `user_quiz_library_screen_test.dart`.
- Tài liệu: repository/database/state và widget tests dưới `test/documents/`.

Lệnh chạy theo quy ước Flutter:

```powershell
flutter test
# Chạy một file test cụ thể:
flutter test test/ai_planner/ai_quiz_draft_flow_test.dart
```

### Ma trận kiểm thử cần duy trì khi thêm chức năng

| Lớp | Nội dung tối thiểu | Kiểu test |
|---|---|---|
| Domain | Quy tắc nghiệp vụ, boundary, lỗi, fallback; không phụ thuộc mạng/UI | Unit test cho use case/service/parser với fake repository |
| Data | Mapping DTO↔entity, repository điều phối, lỗi datasource, cache/sync | Unit test với fake Supabase/Storage/Drift hoặc test DB riêng |
| Presentation | Loading/success/error/empty, validation form, thao tác nút, hiển thị kết quả | Widget test với provider override, fixture và fake repository |
| AI integration | Payload/schema, giới hạn file, parse stream/JSON, malformed response, retry/fallback | Unit test fake HTTP/function; không gọi API trả phí trong test thường |
| Platform plugin | Quyền mic, locale, ML Kit, file picker/save | Mock platform channel cho logic; smoke/integration test trên thiết bị cho plugin thật |

**Quy định phát triển được đề xuất:** mỗi logic mới phải kèm Unit Test ở tầng domain/data; mỗi form/màn có tương tác quan trọng phải có Widget Test; kiểm thử lỗi và dữ liệu biên, không chỉ happy path. Test phải độc lập, deterministic, không dùng secrets hoặc backend production; external service được fake/mock. Các thay đổi migration/RLS thêm SQL tests tương ứng ở `supabase/tests/`. Test hiện có cho thấy nền tảng kiểm thử đã được xây dựng, nhưng không đồng nghĩa toàn bộ chức năng đã có coverage đầy đủ hoặc CI bắt buộc đang chạy.

## 14. Checklist khi thêm một công cụ AI mới

1. Định nghĩa form: trường nhập, mặc định, validation, kiểu/giới hạn file, empty/loading/error/result.
2. Định nghĩa use case và entity/value object ở Domain; không để UI tạo prompt hoặc chứa secret.
3. Thêm repository contract Domain và implementation Data; datasource đóng gói request API/Function.
4. Đặt prompt và kiểm tra quyền/size/schema ở Edge Function server-side; giới hạn input/output và không tin role/ID do client tự khai.
5. Parse/validate response; nếu có draft, cho người dùng review trước khi lưu/áp dụng.
6. Bổ sung Unit Tests cho validation, use case, parser, lỗi, retry/fallback và Widget Tests cho form + review flow.
7. Cập nhật tài liệu, config/secrets mẫu (không ghi secret thật), RLS/migration nếu lưu dữ liệu mới.
