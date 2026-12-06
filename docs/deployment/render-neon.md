# Demo miễn phí: Render + Neon

Sau khi deploy, người dùng chỉ cần APK và Internet; máy cá nhân có thể tắt. Backend chạy trên Render Free, tài khoản/playlist/tiến độ nằm trong Neon Free, còn tám file media tổng hợp và thumbnail được tạo rồi đóng gói vào Docker image khi build.

Đây là cấu hình demo ít người dùng, trong hạn mức miễn phí. Chưa có tài nguyên cloud nào được tạo chỉ bằng việc thêm các file này vào repository.

## 1. Đưa các file triển khai lên repository

Các file cần có trên nhánh bạn chọn để deploy:

- `render.yaml` tại gốc repository.
- `backend/Dockerfile.render` và `backend/.dockerignore`.
- Mã nguồn backend, Maven wrapper, `backend/scripts/prepare_demo_media.py` và `backend/demo/media-manifest.json` hiện có.

Commit/push các thay đổi cần thiết bằng Git. Không thêm `.env`, `.env.docker`, `application-local.yaml`, khóa JWT hoặc mật khẩu Neon vào Git. Không cần upload thư mục media từ máy cá nhân: image tự tạo bộ media mẫu theo manifest.

## 2. Tạo PostgreSQL trên Neon Free

1. Đăng ký tại [Neon](https://neon.com/), chọn gói **Free**.
2. Tạo project/database **mới và trống**, ví dụ `omniplay-demo`. Chọn vùng gần Singapore nếu có để gần backend.
3. Mở thông tin kết nối, chọn database và role muốn dùng; tắt **Connection pooling** để lấy hostname kết nối trực tiếp. Một pool Hikari nhỏ đã chạy trong backend; kết nối trực tiếp cũng giúp Flyway chạy migration trên cùng database.
4. Ghi lại **host**, **database**, **role/user** và **password**. Dùng database này riêng cho demo, không dùng database đang chạy trên máy bạn.

Ví dụ Neon đưa URL:

```text
postgresql://neondb_owner:PASSWORD@ep-example.ap-southeast-1.aws.neon.tech/neondb?sslmode=require
```

Trên Render, nhập thành ba biến riêng:

| Biến | Giá trị ví dụ |
| --- | --- |
| `SPRING_DATASOURCE_URL` | `jdbc:postgresql://ep-example.ap-southeast-1.aws.neon.tech:5432/neondb?sslmode=verify-full&sslfactory=org.postgresql.ssl.DefaultJavaSSLFactory&connectTimeout=15` |
| `SPRING_DATASOURCE_USERNAME` | `neondb_owner` |
| `SPRING_DATASOURCE_PASSWORD` | Mật khẩu thật lấy từ Neon |

Thay host, database và username bằng thông tin project của bạn. URL Spring cần tiền tố **`jdbc:postgresql://`**, không có `user:password@`. Nhập password nguyên bản trong biến password, không mã hóa URL và không thêm dấu nháy. `sslmode=verify-full` bật TLS và xác minh hostname/chứng chỉ; giữ tham số `sslfactory=org.postgresql.ssl.DefaultJavaSSLFactory` để dùng CA truststore có sẵn của Java trong image, thay vì yêu cầu file `~/.postgresql/root.crt` riêng.

Flyway tự tạo schema và nạp dữ liệu demo khi backend khởi động lần đầu. Không cần chạy các file SQL thủ công. Neon không tự có dữ liệu/tài khoản trên máy bạn; bản triển khai này dùng bộ seed demo có sẵn.

## 3. Deploy backend bằng Render Blueprint

1. Đăng ký/đăng nhập [Render](https://render.com/), dùng workspace miễn phí; không thêm phương thức thanh toán nếu muốn tránh tính phí vượt hạn mức.
2. Chọn **New → Blueprint**, kết nối repository và chọn nhánh có các file ở bước 1.
3. Dùng Blueprint path `render.yaml`. Kiểm tra tài nguyên được tạo chỉ có **một Web Service**, tên `omniplay-demo`, plan **Free**. Blueprint không tạo Render Postgres hay persistent disk.
4. Nhập ba biến Neon ở bước 2 khi Render yêu cầu. `JWT_SECRET_BASE64` được Render tự sinh là Base64 của 256 bit ngẫu nhiên; không cần dán khóa vào source.
5. Tạo Blueprint và chờ build/deploy. Lần đầu image cần tải dependency Java, tạo media bằng FFmpeg và build JAR.
6. Lấy **địa chỉ thực tế** trên trang service, ví dụ `https://omniplay-demo-xxxx.onrender.com`. Render có thể thêm hậu tố nếu tên đã được sử dụng.

Blueprint đã cấu hình:

| Cấu hình | Giá trị |
| --- | --- |
| Runtime | Docker |
| Root directory | `backend` |
| Dockerfile | `Dockerfile.render` |
| Docker context | `.` tương đối với root directory |
| Profile | `demo` (không bật `local`) |
| HTTP port | `10000` |
| Health check | `/actuator/health` |
| Hikari pool | Tối đa 3, tối thiểu 0 kết nối; thu hồi kết nối idle sau khoảng 60 giây |
| Heap JVM | Tối đa 256 MiB; bộ nhớ ngoài heap vẫn cần thêm |
| Auto deploy | Tắt; cập nhật bằng **Manual Deploy → Deploy latest commit** |

Render xử lý HTTPS phía trước backend nên không cần chạy Nginx, Caddy hay Docker Compose trên Render. Không dùng Dockerfile mặc định của Compose: file đó chờ media được mount từ bên ngoài.

Khi đổi thông tin Neon về sau, cập nhật **Environment** của service rồi redeploy. Các trường `sync: false` chỉ được hỏi lúc tạo Blueprint lần đầu. Giữ nguyên khóa JWT khi restart/redeploy để token đang dùng tiếp tục hợp lệ.

## 4. Kiểm tra server trước khi build APK

Mở trên trình duyệt điện thoại hoặc máy tính, thay bằng URL thực tế:

```text
https://omniplay-demo-xxxx.onrender.com/actuator/health
```

Kết quả mong đợi:

```json
{"status":"UP"}
```

Backend ngủ có thể mất khoảng một phút để khởi động lại; chờ health lên `UP` trước khi đăng nhập hoặc trình diễn.

Các tài khoản demo đã được seed, cùng mật khẩu `OmniPlayDemo!2026`:

| Email | Dùng thử |
| --- | --- |
| `normal@demo.omniplay.local` | Tài khoản chưa lưu nội dung |
| `saved@demo.omniplay.local` | Nội dung đã lưu |
| `cleanup@demo.omniplay.local` | Playlist và luồng dọn playlist |

Đây là các tài khoản mẫu dùng chung. Có thể đăng ký tài khoản mới để kiểm tra lưu dữ liệu riêng. Media mẫu là hình/âm thanh tổng hợp, không phải bài nhạc hay video thật.

## 5. Build APK trên Windows

Từ `mobile-frontend/`, thay URL bằng địa chỉ thực tế của service, không thêm `/api` hay đường dẫn health:

```powershell
flutter pub get
flutter build apk --release --dart-define=APP_ENV=demo --dart-define=API_BASE_URL=https://omniplay-demo-xxxx.onrender.com
```

File để gửi người dùng:

```text
mobile-frontend/build/app/outputs/flutter-apk/app-release.apk
```

`release` hiện vẫn ký bằng debug key theo cấu hình sẵn của dự án; phù hợp thử cài APK, cần thiết lập khóa ký riêng khi phát hành chính thức. Nếu APK đang cài được ký bằng khóa khác, Android không cho cập nhật trực tiếp; gỡ bản cũ sẽ xóa dữ liệu local của app.

Workflow Android CI hiện vẫn build APK cho emulator/local. Khi gửi bản demo cloud, dùng APK build bằng lệnh trên. Đổi URL service thì phải build và gửi lại APK.

## 6. Thử nghiệm trước buổi demo

- Dùng điện thoại với 4G/5G để kiểm tra đường dẫn HTTPS và đăng nhập.
- Kiểm tra ảnh bìa, đọc Post, phát Video, Nhạc, Podcast và tua trong media.
- Đăng ký một tài khoản mới, lưu nội dung hoặc tạo playlist.
- Restart service Render rồi mở lại app; tài khoản/danh sách phải còn vì nằm trong Neon, media phải còn vì nằm trong image.
- Tắt máy cá nhân và thử lại bằng điện thoại. Trước buổi demo, truy cập health bằng điện thoại, chờ `UP`, rồi mở app.

Nếu đã cài Postman CLI, có thể chạy bộ kiểm tra đã lưu từ thư mục gốc (thay URL thực tế):

```powershell
postman collection lint postman/collections/demo-smoke
postman collection run postman/collections/demo-smoke --env-var baseUrl=https://omniplay-demo-xxxx.onrender.com --no-report-events
```

Bộ kiểm tra gồm health, login, đủ bốn loại nội dung, thumbnail, HTTP Range cho video/nhạc và ghi/đọc Đã lưu. Nó lưu video mẫu đầu tiên cho tài khoản `normal` và tạo phiên đăng nhập demo; chỉ chạy trên database demo. Token chỉ nằm trong bộ nhớ runner, kết quả không được gửi lên workspace Postman với lệnh trên.

## Giới hạn miễn phí và xử lý lỗi

- **Cold start:** Render Free ngủ sau 15 phút không có truy cập, thức dậy thường mất khoảng một phút. Request đầu trong app có thể timeout; đợi server lên rồi thử lại. Không thêm tác vụ ping liên tục để né ngủ.
- **Dung lượng và băng thông:** Render và Neon có hạn mức. Nếu không có phương thức thanh toán, Render có thể tạm dừng service/build khi hết hạn mức. Kiểm tra trang Usage trước buổi demo; không nâng cấp sang gói trả phí để hoàn thành các bước này.
- **Database:** dùng Neon Free để tránh giới hạn hết hạn 30 ngày của Render Postgres Free. Theo dõi quota Neon; dùng `DB_POOL_MIN_IDLE=0` giúp không giữ sẵn kết nối suốt ngày khi không có nhu cầu.
- **Media:** filesystem Render Free không giữ file ghi thêm sau restart. Chỉ bộ media đã đóng gói trong image được phục hồi; tài khoản/tiến độ lưu trên Neon không phụ thuộc filesystem này. Khi thay nội dung, cần đồng bộ metadata database và media trong image.
- **Backend không khởi động:** xem Logs. Kiểm tra JDBC URL, hostname trực tiếp, database/user/password, TLS và Neon đang hoạt động. `Failed to validate the connection`/timeout có thể do kết nối hoặc database đang thức dậy.
- **Lỗi `root.crt` khi kết nối Neon:** kiểm tra URL có đủ `sslfactory=org.postgresql.ssl.DefaultJavaSSLFactory`. Không giải quyết bằng cách tắt xác minh TLS.
- **Flyway lỗi:** dùng database mới/trống, không chỉnh checksum migration đã áp dụng và không chạy seed hai lần bằng SQL thủ công. Không xóa dữ liệu đang dùng để chữa lỗi.
- **Hết bộ nhớ (`OutOfMemoryError` hoặc exit 137):** xác minh log và mức sử dụng thực tế. Heap 256 MiB là điểm khởi đầu cho demo, không bảo đảm mọi tải chạy được trên gói Free. Không tự nâng cấp gói; giảm tải demo hoặc điều chỉnh bộ nhớ sau khi đo.
- **Health `UP` nhưng app lỗi:** kiểm tra APK đã build đúng URL HTTPS, không phải `10.0.2.2`; không thêm `/api`. Nếu mất ảnh/media, kiểm tra Render dùng `Dockerfile.render` và profile `demo`.

## Kiểm tra image local (tùy chọn)

Khi Docker Desktop đang chạy, từ thư mục gốc:

```powershell
docker build -f backend/Dockerfile.render -t omniplay-render-demo backend
```

Để kiểm tra runtime cần một PostgreSQL dành riêng cho kiểm thử hoặc Neon demo, cùng các biến môi trường nói trên. Không dùng database đang có dữ liệu cá nhân để thử migration. Build image thành công chưa chứng minh deploy cloud hoặc playback trên điện thoại thành công.

## Tài liệu chính thức

- [Render Blueprint](https://render.com/docs/blueprint-spec): Docker paths, secrets và JWT tự sinh.
- [Render Web Services](https://render.com/docs/web-services): cổng HTTP, subdomain và deploy Docker.
- [Render Free](https://render.com/docs/free): sleep, filesystem, quota và giới hạn database miễn phí.
- [Neon Free](https://neon.com/pricing): hạn mức hiện hành.
- [PostgreSQL JDBC](https://jdbc.postgresql.org/documentation/use/): JDBC URL và `sslmode=verify-full`.
- [PostgreSQL JDBC SSL](https://jdbc.postgresql.org/documentation/ssl/): SSL factory và CA truststore của Java.
