# OmniPlay

OmniPlay là ứng dụng Android xây dựng bằng Flutter và Spring Boot, hướng tới xem video, nghe nhạc, podcast và đọc bài viết. Metadata lưu trong PostgreSQL; file media nằm trên máy chủ.

## Chức năng hiện có

- Đăng ký tài khoản với validation, chuẩn hóa email và mật khẩu BCrypt.
- Đăng nhập, cấp JWT và refresh token, lưu AuthSession trong PostgreSQL.
- Refresh rotation, phát hiện dùng lại token cũ và đăng xuất theo từng phiên.
- Xác thực Bearer token, chuẩn hóa lỗi API và cung cấp health endpoint.
- Biểu mẫu Flutter theo MVVM, hiển thị lỗi theo trường và lưu cặp token bằng secure storage.
- Khôi phục phiên khi mở app, điều phối refresh chung và xóa phiên local khi đăng xuất offline.
- Schema PostgreSQL, migration Flyway, danh mục tham chiếu và dữ liệu demo.
- Danh mục bốn loại nội dung, tìm tiêu đề, lọc loại/thể loại, phân trang và chi tiết có xác thực.
- Màn Khám phá Flutter, đọc chi tiết Post, ảnh bìa có JWT và xử lý rỗng/lỗi/tải thêm.
- Playback metadata (`GET /media/{id}/playback`) và stream media có xác thực JWT hỗ trợ HTTP Range (`200`/`206`/`416`).
- Ghi nhận lượt phát (`POST /me/playback-attempts`), báo cáo tiến độ/segment (`PUT /me/progress/{mediaId}`) với hợp nhất đoạn trùng theo trục media và ngưỡng hoàn thành 90%, ghi nhận Skip hợp lệ từ playlist (`POST /me/playback-skips`) với khóa giao dịch chống ghi lặp theo `attemptId`, cùng hai phiên nghe Nhạc/Podcast độc lập (`GET`/`PUT /me/listening-sessions/{type}`).
- Quản lý danh sách Đã lưu (`GET /me/saved`, `PUT /me/saved/{id}`) hợp nhất media và bài viết theo `savedAt` giảm dần, hỗ trợ bỏ lưu cả nội dung ngừng phục vụ.
- Quản lý playlist cá nhân (`GET`/`POST /me/playlists`, `GET`/`PATCH`/`DELETE /me/playlists/{id}`), bài nhạc trong playlist (`PUT`/`DELETE /me/playlists/{id}/items/{mediaId}`) và gợi ý dọn playlist (`GET /me/cleanup-suggestions`, `PATCH /me/cleanup-suggestions/{playlistItemId}` với `KEEP`/`DISMISS`/`REMOVE`) với idempotency theo `requestId`, chống trùng bài, chỉ nhận nhạc khả dụng, gỡ bài giữ nguyên media gốc và xác nhận trước khi xóa/gỡ.
- Cấp, đọc, cập nhật tiến độ và nhận thưởng bộ bốn Daily Quest theo ngày Việt Nam (`POST /me/quests/today/ensure`, `GET /me/quests/today`, `GET /me/quests/{questId}/media`, đánh giá tự động trong `PUT /me/progress/{mediaId}` và `POST /me/quests/{questId}/claim`) với khóa đồng thời theo người dùng, hai mẫu cố định `Q01`/`Q02`, hai mẫu ngẫu nhiên không hoàn lại trong `Q03`–`Q10` đủ điều kiện, snapshot tập media `SAVED`, lọc segment hợp lệ theo `issuedAt`/`expiresAt` đạt ngưỡng 90%, chống cộng trùng qua `quest_media_credits`, chống nhận trùng XP và cập nhật nhất quán tổng XP, Level cùng Badge (`10 / 50 / 100 XP`).
- Mystery Box (`POST /mystery-box/draw`) lọc kết hợp AND theo loại media (`VIDEO`/`MUSIC`/`PODCAST`), thể loại và thời lượng tối đa (`> 0`), loại trừ `excludeMediaId` khi mở hộp khác và trả đủ ba trạng thái `FOUND`, `NO_ALTERNATIVE`, `EMPTY`.
- Hồ sơ và phần thưởng (`GET /me/profile`, `GET /me/rewards`) cung cấp thông tin tài khoản, tổng XP, Level, tiến độ lên Level và danh sách huy hiệu kèm trạng thái mở khóa.
- Trình phát trong Flutter (`video_player` cho Video, `just_audio` dùng chung qua `PlayerCoordinator` cho Nhạc/Podcast) hỗ trợ Play/Pause/Seek, tự refresh token khi 401, theo dõi độ phủ phát thực tế tách biệt với vị trí thanh tua, báo cáo theo nhịp 15 giây có gắn `questSetId` và đồng bộ ngay `questUpdates`, khôi phục tiến độ từ máy chủ, xử lý đồng bộ lại khi mất mạng, chuyển phiên Nhạc ↔ Podcast ở trạng thái tạm dừng, phát playlist theo hàng đợi với nút Previous/Next (chỉ gửi Skip hợp lệ khi người dùng chủ động nhấn Next trước khi bài kết thúc, khóa Next ở cuối và tự chuyển bài khi phát hết), Mini Player xuyên suốt khi chuyển màn, màn Dọn playlist có xác nhận khi gỡ bài, màn Quest hôm nay kèm danh sách media phù hợp và nhận thưởng XP/Level/Badge (xử lý trạng thái đang nhận, đã nhận, thử nhận lại và hết hạn ngày mới), bộ lọc và màn kết quả Mystery Box, màn Hồ sơ kèm xác nhận đăng xuất, điều hướng năm tab Khám phá / Đã lưu / Playlist / Quest / Hồ sơ và dừng phát/lưu tiến độ khi rời màn, xuống nền hoặc đăng xuất.

Sau đăng nhập, ứng dụng mở đầy đủ năm tab Khám phá, Đã lưu, Playlist, Quest và Hồ sơ, kết nối toàn bộ luồng nghiệp vụ chính với Backend.

## Công nghệ

| Thành phần | Công nghệ |
| --- | --- |
| Android | Flutter 3.50.1, Dart 3.14.0 |
| Backend | Java 21, Spring Boot 4.1.1, Maven Wrapper |
| Bảo mật | Spring Security, JWT HS256, BCrypt |
| Dữ liệu | Spring Data JPA, PostgreSQL, Flyway |
| Media demo | Python 3.10+, FFmpeg, FFprobe |

## Cấu trúc

```text
backend/            API, bảo mật, truy cập dữ liệu và migration
mobile-frontend/    Ứng dụng Flutter Android
.github/workflows/  Workflow build backend và APK
```

Backend chia package theo chức năng. Flutter đi theo luồng View → ViewModel → Repository → ApiClient, dùng ChangeNotifier và dependency qua constructor.

## Chạy local

Chuẩn bị PostgreSQL và khóa JWT theo [hướng dẫn backend](backend/README.md), sau đó chạy từ `backend/`:

```powershell
.\mvnw.cmd spring-boot:run "-Dspring-boot.run.profiles=local,demo"
```

Backend mặc định ở `http://localhost:8080`. Từ `mobile-frontend/`:

```powershell
flutter pub get
flutter run --dart-define=APP_ENV=dev --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

`10.0.2.2` trỏ từ Android Emulator về máy host. Với điện thoại qua USB, dùng `adb reverse` theo [hướng dẫn Flutter](mobile-frontend/README.md). Khi truy cập qua mạng, dùng HTTPS.

## Chạy bằng Docker Compose & Nginx

Tạo file `.env.docker` từ [.env.docker.example](.env.docker.example), đặt mật khẩu PostgreSQL và `JWT_SECRET_BASE64` (tối thiểu 32 byte ngẫu nhiên mã hóa Base64), sau đó chạy từ thư mục gốc `omniplay/`:

- **Cấu hình 1 Backend qua Nginx (`http://localhost:8080`):**
```powershell
docker compose --env-file .env.docker up -d --build
```

- **Cấu hình 2 Backend Round Robin qua Nginx (`http://localhost:8080`):**
```powershell
docker compose --env-file .env.docker -f docker-compose.yml -f docker-compose.scale.yml up -d --build
```

- **Dừng toàn bộ container (giữ lại volume PostgreSQL):**
```powershell
docker compose --env-file .env.docker -f docker-compose.yml -f docker-compose.scale.yml down
```

## Demo online miễn phí (Render + Neon)

Xem [hướng dẫn Render + Neon](docs/deployment/render-neon.md) để chạy demo khi máy cá nhân đã tắt. Blueprint [render.yaml](render.yaml) dùng một Render Free Web Service, PostgreSQL trên Neon Free và [Dockerfile.render](backend/Dockerfile.render) tự đóng gói media mẫu. Hướng dẫn bao gồm cấu hình bí mật, kiểm tra server và build APK với URL HTTPS thực tế.

## Dữ liệu demo

Profile `demo` bổ sung ba tài khoản, ba video, ba bài nhạc, hai podcast, hai bài viết và dữ liệu Đã lưu/playlist. Seed thể loại, mẫu Quest và Badge đi cùng migration thông thường.

File media được tạo bằng `backend/scripts/prepare_demo_media.py` và không đưa vào Git. Thông tin tài khoản demo nằm trong README backend.

## Cấu hình

- Giữ mật khẩu, khóa JWT và cấu hình local ngoài Git; dùng các file `.example` làm mẫu.
- Flutter nhận `APP_ENV` và `API_BASE_URL` qua `--dart-define`.
- Bản Android debug hỗ trợ HTTP local; môi trường demo yêu cầu HTTPS.
- Flyway quản lý schema, Hibernate dùng `ddl-auto: validate`.

Xem thêm chi tiết tại [hướng dẫn backend](backend/README.md) và [hướng dẫn Android](mobile-frontend/README.md).



