# Hướng dẫn phát triển V-STUDY

> Tài liệu này mô tả cấu trúc và luồng đang có trong repository, không phải kiến trúc lý tưởng giả định. Một số tính năng đã theo Clean Architecture tương đối đầy đủ; một số phần cũ vẫn dùng service/singleton. Trước khi sửa tính năng, hãy lần theo provider và repository hiện hữu của chính module đó.

## 1. Tổng quan

V-STUDY là repository đa phần:

| Thành phần | Công nghệ | Vị trí |
|---|---|---|
| Ứng dụng sinh viên | Flutter/Dart | `lib/`, `android/`, `ios/`, `assets/` |
| Trang quản trị | React 19, TypeScript, Vite | `src/` |
| Backend | Supabase Auth, PostgreSQL, Storage, Edge Functions | `supabase/` |
| Đặc tả và tài liệu | Markdown, Spec Kit | `docs/`, `specs/`, `.specify/` |

Tên package Flutter hiện tại trong `pubspec.yaml` là `flutter_application_1`; import nội bộ đang dùng `package:flutter_application_1/...`. Không tự ý đổi tên nếu chưa cập nhật toàn bộ import, Android/iOS metadata và workflow build.

## 2. Cấu trúc thư mục

```text
lib/
  main.dart                     # Khởi tạo Flutter, Supabase tùy cấu hình, notification, WorkManager, routes
  core/
    error/                      # Kiểu lỗi dùng chung
    usecase/                    # Hợp đồng use case
    sync/                       # Hỗ trợ giải quyết xung đột đồng bộ
    presentation/               # MainShell, splash, home, route observer
    theme/ widgets/             # Thành phần/chủ đề dùng chung
  features/
    auth/                       # Đăng nhập, đăng ký, hồ sơ
    schedule/                   # Lịch, deadline, mail/calendar sync, nhắc lịch
    documents/                  # Danh mục, thư viện, tải/lưu, xem tài liệu
    quiz/                       # Ngân hàng đề, làm bài, kết quả
    progress/                   # Thống kê, phiên học, mục tiêu
    ai_planner/                 # AI, OCR, lịch học/roadmap
      data/ domain/ presentation/
src/                            # SPA React quản trị
supabase/
  migrations/                   # DDL, policy/RLS, Storage và thay đổi schema
  functions/                    # Edge Functions Deno
  seed.sql                      # Dữ liệu khởi tạo local (nếu được cấu hình)
test/                           # Unit/widget tests Flutter
```

Trong feature Clean Architecture, hướng phụ thuộc là:

```mermaid
flowchart LR
  UI[Presentation: screens/widgets] --> State[Riverpod providers/controllers]
  State --> UC[Domain: use cases]
  UC --> Repo[Domain: repository interface]
  Impl[Data: repository implementation] -.implements.-> Repo
  Impl --> DS[Data sources]
  DS --> Local[(Drift / preferences / files)]
  DS --> Remote[(Supabase / Google APIs / Edge Functions)]
```

UI điều phối trạng thái và hiển thị. Quy tắc nghiệp vụ đặt ở domain/use case/service domain; cách lưu và chuyển đổi JSON đặt trong data. Provider thường là composition root: tạo datasource → implementation → use case/controller và quản lý vòng đời bằng `ref.onDispose` khi cần.

### Quy ước thực tế

- Quản lý trạng thái/DI chính: `flutter_riverpod` 2.x (`Provider`, `StateNotifierProvider`, `AsyncValue`); không thêm Bloc/GetX hoặc DI container mới.
- `fpdart` được dùng cho một số kết quả repository (Either/Failure); chưa phải mọi feature đều thống nhất.
- `core/usecase/usecase.dart` định nghĩa hợp đồng use case chung; use case cụ thể nằm trong `features/<feature>/domain/usecases/`.
- Một số luồng cũ gọi service hoặc singleton trực tiếp. Giữ đúng phong cách của module đang sửa; không nhân đôi nguồn sự thật.
- Chuỗi hiển thị cho người học bằng tiếng Việt; code, tên lớp, comment và migration bằng tiếng Anh.

## 3. Cài đặt và build

### Công cụ

- Flutter SDK đáp ứng constraint `sdk: ^3.13.2` của `pubspec.yaml`, Android SDK và thiết bị/AVD.
- Node.js tương thích Vite 7.
- Supabase CLI và Docker chỉ cần khi chạy backend local hoặc deploy migration/function.

### Flutter Android

```powershell
flutter doctor
flutter pub get
flutter devices
flutter run -d <device-id> `
  --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=<anon-or-publishable-key>
```

Build APK:

```powershell
flutter build apk --debug `
  --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=<anon-or-publishable-key>

flutter build apk --release `
  --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=<anon-or-publishable-key>
```

APK thường ở `build/app/outputs/flutter-apk/app-debug.apk` hoặc `app-release.apk`. Cài lên thiết bị/AVD đang kết nối bằng `flutter install -d <device-id>`.

Có thể dùng CI secret hoặc cơ chế truyền biến an toàn. `String.fromEnvironment` của Dart lấy giá trị từ `--dart-define`, không tự đọc file `.env`. URL và anon/publishable key là cấu hình client; tuyệt đối không đưa `service_role` hoặc khóa LLM vào APK.

> Nếu bỏ hai Dart defines trên, `main.dart` không gọi `Supabase.initialize`. Một số provider dùng local fallback, một số datasource remote/auth báo chưa cấu hình/không khả dụng. Flutter không tự lấy cấu hình từ `.env`.

### Web quản trị React

`src/` là ứng dụng riêng, build bằng npm/Vite. `.env.example` chỉ khai báo `VITE_SUPABASE_URL` và `VITE_SUPABASE_ANON_KEY`.

```powershell
npm ci
Copy-Item .env.example .env
# Điền URL và anon/publishable key của project Supabase vào .env
npm run dev
npm run build
npm run preview
```

`VITE_*` được bundle vào trình duyệt: chỉ dùng anon/publishable key và dựa vào Auth + RLS. Không để secret ở đây.

### Kiểm tra

```powershell
flutter analyze
flutter test
npm run build
```

Chạy kiểm tra liên quan sau khi sửa. Build thành công không chứng minh RLS hay tích hợp ngoài đã cấu hình đúng.

## 4. Kết nối Supabase

### Flutter client

1. Tạo project hoặc lấy `Project URL` và anon/publishable key từ Settings → API.
2. Truyền `SUPABASE_URL`, `SUPABASE_ANON_KEY` bằng Dart defines.
3. `lib/main.dart` gọi `Supabase.initialize(...)` nếu cả hai giá trị có mặt.
4. Data sources/repositories lấy client qua `Supabase.instance.client`; auth session do `supabase_flutter` quản lý.

### Web admin

Copy `.env.example` thành `.env`, nhập `VITE_SUPABASE_URL` và `VITE_SUPABASE_ANON_KEY`. Khởi động lại Vite sau khi đổi biến. Không commit `.env`.

### Edge Functions và secret

Client gọi function qua `Supabase.instance.client.functions.invoke(...)`. Provider/model key của LLM phải nằm trong Supabase Function Secrets, được đọc phía Edge Function. Không đưa key vào client, Dart define, web `.env` hay git.

Google OAuth/Gmail/Calendar cần cấu hình OAuth client/scopes và sự cho phép riêng của người dùng; Supabase URL/key không thay thế cấu hình Google. Không log access/refresh token.

## 5. Xây dựng cơ sở dữ liệu

### Nguồn sự thật

Schema được quản lý trong `supabase/migrations/` theo thứ tự `YYYYMMDDNNNN_description.sql`. Migration tạo/thay đổi bảng, index, trigger, RLS policy và Storage. Không chỉ sửa schema trên dashboard; thêm migration mới để môi trường khác tái tạo được.

Nhóm bảng trong migrations:

- Tài khoản/học tập: `profiles`, `subjects`, `deadlines`, `study_sessions`, `reading_progress`, `daily_learning_goals`, `app_foreground_sessions`.
- Quiz: `quizzes`, `quiz_questions`, `quiz_options`, `quiz_attempts`, `attempt_answers`.
- Tài liệu/AI: `documents`, `document_progress`, `ai_plans`, `ai_summaries`, `ai_chats`, `ai_messages`, `study_roadmaps`, `document_folders`.
- Đồng bộ lịch: `schedule_changes`, `calendar_sync_map`.
- Quản trị: `admin_audit_logs`, `majors` và các RPC/policy hỗ trợ.

Schema ban đầu nằm trong `202611070001_create_profiles.sql` và `202611090002_create_core_schema.sql`; migration sau mở rộng. Đọc migration gần nhất liên quan trước khi sửa bảng.

### RLS và quyền

- Bật Row Level Security cho dữ liệu người dùng; policy dựa trên `auth.uid()` để giới hạn theo owner.
- Catalog/published data và admin có policy riêng. Không mở quyền `anon` chỉ để app chạy.
- Storage có policy riêng trên `storage.objects` và bucket; kiểm tra owner, đường dẫn và public/private.
- Client chỉ dùng anon/publishable key; RLS là ranh giới bảo mật. `service_role` chỉ dùng ở backend tin cậy.
- Sau khi thêm bảng/cột, kiểm tra CRUD grants, unique/index và schema cache. `PGRST205` thường báo migration chưa áp đúng project hoặc PostgREST chưa nhận schema mới.

### Tạo và áp migration

Ví dụ Supabase CLI (Docker cần thiết cho local stack):

```powershell
npx supabase start
npx supabase migration new add_example_feature
npx supabase db reset
```

`db reset` xóa rồi tạo lại database local; chỉ dùng dữ liệu có thể bỏ. Khi đã kiểm thử local và muốn áp project hosted:

```powershell
npx supabase login
npx supabase link --project-ref <project-ref>
npx supabase db push
```

Trước khi áp production, xem SQL, backup dữ liệu quan trọng và xác nhận project ref. `supabase/config.toml` bật migrations và cấu hình `./seed.sql` cho local reset. Seed chỉ nên có dữ liệu mẫu không nhạy cảm.

## 6. Cách các chức năng đi qua lớp

### Luồng chuẩn

1. Screen/widget đọc state từ provider; callback gọi controller/use case, không tự viết SQL/API.
2. Provider dựng controller và dependencies qua `ref.watch/read`.
3. Controller gọi use case/domain service và chuyển kết quả thành `AsyncData/AsyncError`.
4. Use case gọi repository interface trong domain; quy tắc nghiệp vụ kiểm thử bằng fake repository.
5. Repository implementation ở data ánh xạ entity/model và chọn datasource.
6. Datasource giao tiếp Supabase, Edge Function, Google API, Drift, SharedPreferences hoặc file system.

Khi thêm chức năng: xác định entity/quy tắc, thêm repository interface/use case, datasource/implementation, provider, cuối cùng UI; thêm test domain/mapping. Không để widget gọi trực tiếp REST/SQL/Google API.

### Auth và hồ sơ

`auth/presentation/providers/auth_providers.dart` ghép `AuthRepository` với các use case login/register/current user/profile/password. Có cấu hình thì `SupabaseAuthDataSource` gọi Supabase Auth; thiếu thì dùng `UnavailableAuthDataSource`. `AuthController` giữ `AsyncValue<UserProfile?>` và hydrate dữ liệu khác sau đăng nhập. Bảng `profiles` có migration và RLS.

### Lịch/deadline/mail/Calendar

- Entity, repository interface, use case và bộ lọc trong `schedule/domain/`.
- `schedule_providers.dart` chọn datasource: thiếu config hoặc chưa đăng nhập dùng `CalendarService` local; web dùng Supabase datasource; mobile đăng nhập dùng `OfflineScheduleDataSource` với Drift theo user và auto-sync khi có mạng.
- Screen gọi controller/use cases; mail changes và Google Calendar có repository/service riêng. Cấp quyền Google do người dùng kết nối.
- Migration `202612160001_smart_schedule_sync.sql` tạo bảng mail changes và map Calendar cùng RLS.
- Không mặc định mọi thay đổi local đã remote sync thành công; cần hiển thị lỗi/offline và giữ hàng đợi theo implementation.

### Tài liệu

- `documents/domain/` định nghĩa nghiệp vụ/repository; `DocumentUseCases` là API cho UI.
- `DocumentRepository` là service/cache dùng chung; `DocumentsDatabase` (Drift) lưu thư viện/progress local.
- `DocumentStorageDataSource` kết nối Supabase DB/Storage. Provider ghép dependencies; library/viewer gọi use case.
- Metadata, tệp local và Storage object là các phần khác nhau; khi thêm tải/xóa cần xử lý trạng thái và quyền, tránh xóa cứng tài liệu dùng chung.

### Quiz

`quiz_providers.dart` tạo `QuizRepository` và `QuizUseCases`; data/service đọc ngân hàng đề và lưu kết quả. Screen quản lý câu trả lời/tiến độ, kết quả/review qua model/use case. Auth provider hydrate ngân hàng quiz. Các bảng quiz có policy cho bài published, owner và admin. Xác nhận cache trước khi tuyên bố thao tác hỗ trợ offline.

### AI, OCR, giọng nói

- `ai_planner` có các lớp data/domain/presentation cho AI planner và OCR.
- AI remote gọi Supabase Edge Functions; khóa provider ở server. Functions hiện có gồm `ai-assistant`, `ai-gateway`, `generate-quiz`, `extract-schedule-change`, `parse-voice-intent`.
- OCR cục bộ dùng `google_mlkit_text_recognition`. Tóm tắt offline phụ thuộc file/tài liệu đã tải và logic local; không có nghĩa LLM tổng quát chạy offline.
- Voice dùng `speech_to_text`, `flutter_tts` và tùy chọn Vosk; nhận diện cần permission/mô hình/ngôn ngữ thiết bị phù hợp. Widget/background hiện thiên về Android.

### Tiến độ/thống kê

Feature `progress` có entity/repository/use case/provider, datasource lưu phiên/thống kê và sync Supabase. Migration study goals/time tracking tạo bảng và RLS. Giữ scope `userId` khi hydrate/flush để tránh lẫn dữ liệu khi đổi tài khoản.

## 7. Thư viện chính

### Flutter

| Package | Công dụng |
|---|---|
| `flutter_riverpod` | DI và state management |
| `supabase_flutter` | Auth, PostgREST, Storage, Edge Functions |
| `fpdart` | Either/Failure ở một số luồng |
| `drift`, `drift_flutter` | SQLite local, lịch/tài liệu/offline queue |
| `shared_preferences`, `path_provider`, `path` | Cài đặt/cache/path |
| `connectivity_plus` | Theo dõi mạng để kích hoạt sync |
| `google_sign_in`, `googleapis`, `extension_google_sign_in_as_googleapis_auth` | Google OAuth, Gmail, Calendar |
| `flutter_local_notifications`, `timezone` | Thông báo và nhắc lịch |
| `workmanager`, `home_widget` | Tác vụ nền/widget Android |
| `speech_to_text`, `vosk_flutter_fixed`, `flutter_tts` | STT, offline STT tùy cấu hình, TTS |
| `pdfx`, `file_picker`, `image_picker`, `archive` | PDF/chọn tài liệu, hình, archive |
| `google_mlkit_text_recognition` | OCR on-device |
| `http`, `web` | HTTP và web-specific integration |

Kiểm tra `pubspec.yaml`/`pubspec.lock` trước khi nâng cấp. `archive` có dependency override; xác nhận tương thích toàn cây dependency khi đổi.

### Admin web

React/React DOM 19, TypeScript, Vite 7, `@supabase/supabase-js`, React Router, TanStack Query, React Hook Form + Zod, Recharts, Tailwind CSS, Radix UI và Lucide. Build gọi `tsc -b` trước Vite.

## 8. Edge Functions

Mỗi function ở `supabase/functions/<name>/index.ts`, chạy Deno. Luồng thường: xác thực request → validate input → gọi provider bằng secret server → validate/chuẩn hóa output → trả JSON. Không tin input client; không trả stack trace/secret; giới hạn payload và chỉ gửi nội dung cần thiết.

```powershell
npx supabase functions deploy <function-name> --project-ref <project-ref>
npx supabase secrets set PROVIDER_API_KEY=<secret> --project-ref <project-ref>
```

Không ghi secret vào lịch sử lệnh trên máy dùng chung; dùng CI secret/secret manager khi có. Kiểm tra env, CORS, JWT verification và quyền gọi trong function cụ thể trước deploy.

## 9. Quy trình thêm tính năng

1. Đọc screen, provider/controller, use case, interface và implementation hiện tại của feature.
2. Xác định online/offline, account scope, RLS, sync/conflict, empty/error/loading.
3. Nếu cần schema, thêm migration mới; không sửa migration đã áp vào môi trường dùng chung.
4. Thay đổi domain trước, sau đó datasource/implementation/provider và cuối cùng presentation.
5. Viết test domain/mapping/UI phù hợp.
6. Chạy analyzer/test/build phù hợp, xem `git diff`; không commit `.env`, token, build output hay dữ liệu cá nhân.

## 10. Lỗi thường gặp

| Triệu chứng | Kiểm tra |
|---|---|
| “Chưa cấu hình Supabase”/login unavailable | Flutter build có `SUPABASE_URL`, `SUPABASE_ANON_KEY`; Flutter không dùng `VITE_*`, không tự nạp `.env` |
| `PGRST205` không tìm bảng | Migration đã áp đúng project chưa; đúng schema/table name chưa; kiểm tra/refresh PostgREST schema cache |
| Function 404 | Function đã deploy đúng project ref chưa; tên function và URL đúng không |
| Calendar `insufficient_scope` | Xin đúng Calendar scope; reconnect/re-authorize để token nhận scope mới; kiểm tra OAuth client/consent |
| Dữ liệu không xuất hiện thiết bị khác | Xác định local-only, pending queue, lỗi mạng hay RLS; kiểm tra user/policy, không tắt RLS |
| Widget/background không chạy đúng giờ | Android hạn chế tác vụ nền; WorkManager là best-effort, không đảm bảo chạy đúng từng phút hoặc sau force-stop |

## 11. File nguồn nên đọc

- `pubspec.yaml`, `pubspec.lock`: Flutter dependencies.
- `package.json`, `package-lock.json`, `vite.config.ts`: admin web.
- `lib/main.dart`: bootstrap/routes.
- `lib/features/*/presentation/providers/`: composition root/state.
- `supabase/config.toml`, `supabase/migrations/`, `supabase/functions/`: local Supabase, schema và API.
- `docs/privacy-note.md`, `docs/smart-sync-test.md`: riêng tư/checklist sync nếu có ở branch hiện tại.
- `README.md`: giới thiệu repo; một số mô tả mock cũ có thể lỗi thời nên cần đối chiếu với code.
