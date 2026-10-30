# Smart Study — Flutter Mobile

Giao diện Flutter native dành cho điện thoại Android, tông tím–trắng, Material 3. Thư mục này được thêm vào dự án FastAPI + web hiện có. Backend, database, thuật toán AI và toàn bộ frontend gốc được giữ nguyên từng byte.

## 1. Mở trong Android Studio

1. Giải nén ZIP vào đường dẫn ngắn, ví dụ `C:\Projects\smart-study-assistant-main`.
2. Cài Flutter SDK và plugin Flutter/Dart trong Android Studio. Mẫu Android đi kèm dựa trên Flutter 3.35.4; yêu cầu Dart >=3.5. Dùng JDK 17 với Gradle của dự án.
3. Chọn **File → Open → mobile_flutter** (thư mục chứa `pubspec.yaml`, không chỉ mở thư mục `android`). Khai báo đường dẫn Flutter SDK nếu IDE hỏi.
4. Mở Terminal tại `mobile_flutter` và chạy:

```powershell
flutter pub get
flutter analyze
flutter test
```

Có thể chạy `setup_android.bat` thay cho ba lệnh trên. Script dừng nếu có lỗi.

5. Trong **Device Manager**, tạo/bật máy ảo Android (API 23 trở lên; khuyến nghị API 35/36).
6. Chọn thiết bị ở thanh công cụ, mở `lib/main.dart`, nhấn **Run ▶**. Hoặc chạy:

```powershell
flutter run --debug
```

App mở trang đăng nhập dù backend chưa chạy. Các tác vụ có dữ liệu cần backend hoạt động. Không có tài khoản demo hay dữ liệu giả trong app.

Tham khảo cài đặt chính thức: https://docs.flutter.dev/platform-integration/android/setup

## 2. Chạy backend gốc

Nếu đã chạy backend của dự án, tiếp tục sử dụng backend đó. Không tạo database mới đè lên dữ liệu đang có.

Nếu chưa thiết lập, làm theo `../backend/README.md`: cài thư viện Python, tạo `.env` từ `.env.example`, cấu hình PostgreSQL, khởi tạo/migrate database theo tài liệu gốc. Cấu hình AI/Ollama giữ theo dự án.

Trong thư mục `backend`, bật môi trường Python của dự án rồi chạy:

```powershell
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Kiểm tra trên máy tính: `http://127.0.0.1:8000/docs`.

## 3. Kết nối API

**Máy ảo Android Studio:** mặc định app dùng `http://10.0.2.2:8000/api/v1`. Đây là địa chỉ truy cập máy chủ trên máy tính từ emulator, không dùng `localhost` của điện thoại.

**Điện thoại Android thật:** máy tính và điện thoại cùng Wi-Fi; bấm biểu tượng cấu hình ở màn hình đăng nhập hoặc **Cá nhân → Kết nối máy chủ**; nhập IP LAN máy tính, ví dụ `http://192.168.1.10:8000/api/v1`. Cho phép cổng 8000 trên firewall của mạng nội bộ nếu cần.

**Chạy trên Chrome:** app mặc định dùng `http://127.0.0.1:8000/api/v1`. Có thể nhập cả địa chỉ gốc `http://127.0.0.1:8000`; app tự thêm `/api/v1`. Backend ở môi trường development cho phép CORS từ `localhost` và `127.0.0.1` với cổng Flutter Chrome thay đổi.

Cũng có thể truyền URL lúc chạy:

```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```

Nếu trước đó đã lưu URL trong app, giá trị đã lưu sẽ được ưu tiên. Đổi lại URL qua màn hình cấu hình.

Phiên đăng nhập lưu bằng `flutter_secure_storage`; tùy chọn URL lưu bằng `shared_preferences`. App tự làm mới access token bằng endpoint refresh gốc. Đổi máy chủ sẽ xóa phiên cũ trước khi kết nối máy chủ mới.

HTTP nội bộ được bật trong Android **debug** để phát triển. Bản release cần API HTTPS; mẫu signing release hiện dùng debug key giống template Flutter, chưa dùng để phát hành lên cửa hàng.

## 4. Các màn hình và luồng đã thêm

| Màn hình | Thao tác |
|---|---|
| Đăng nhập / đăng ký | Kiểm tra biểu mẫu, hiện/ẩn mật khẩu, kết nối API, refresh token |
| Trang chủ | Xin chào theo tài khoản, XP/streak từ server, lối tắt đến các chức năng |
| Môn học | Danh sách, thêm, đổi tên, xóa, tài liệu theo môn, mức độ nắm vững |
| Tài liệu | Tìm tên, tải PDF/DOCX/TXT/MD, xử lý, embedding, xem đoạn trích, xóa |
| Quiz | Chọn tài liệu READY, tạo quiz V5, làm bài, chọn đáp án, thời gian, nộp bài, điểm và giải thích từ server |
| Flashcard | Tạo bộ thẻ, lật thẻ, đánh giá 0–3, ôn các thẻ đến hạn |
| Lịch học | Chọn ngày và môn học, tạo kế hoạch, cập nhật hoàn thành nhiệm vụ |
| Chat AI | Tạo/mở hội thoại, chọn tài liệu, hỏi đáp, xem trích dẫn của câu trả lời mới |
| Cộng đồng | Đọc bài, thích, lưu, sao chép bộ luyện tập; chia sẻ bộ của mình sau xác nhận |
| Thông báo / cá nhân | Xem và đánh dấu đã đọc, đổi API, đăng xuất |

Quiz V5 có giới hạn 1–5 câu (các chế độ khác 1–50) theo schema backend gốc, không tự tăng giới hạn. Flashcard hỗ trợ 1–100 thẻ theo schema gốc. Xử lý PDF/AI phụ thuộc dịch vụ và cấu hình có sẵn trên máy chủ.

Các tính năng nâng cao của web đã có trên mobile: quiz thủ công, bộ thẻ thủ công, quiz theo chế độ V5 / AI V4 / chủ đề yếu / thích ứng / đến hạn, xem trước V5 (không lưu), xuất bản quiz, Phân tích học tập (mastery, chủ đề yếu, đề xuất, lịch ôn 7 ngày), Xuất tệp PDF/DOCX (lưu bằng hộp thoại hệ thống) và chỉnh sửa hồ sơ. Đường vào: tab Luyện tập và tab Cá nhân. Màn hình Developer (bản đồ endpoint) là công cụ cho lập trình viên nên không đưa lên mobile.

Danh sách môn học và tài liệu hiện tải tối đa 200 mục; quiz/thẻ/hội thoại dùng giới hạn danh sách của server. Trích dẫn của hội thoại cũ không hiện lại vì endpoint lịch sử gốc chỉ trả về nội dung tin nhắn.

## 5. Cấu trúc Flutter

- `lib/main.dart`: khởi động và điều hướng phiên đăng nhập.
- `lib/core/api.dart`: HTTP, JWT/refresh, upload và lỗi API. Không chứa thuật toán nghiệp vụ.
- `lib/core/theme.dart`: màu, chữ, nút, trường nhập, thanh điều hướng.
- `lib/widgets/common.dart`: thành phần UI dùng chung, loading/error/empty states.
- `lib/screens/`: màn hình mobile theo nhóm chức năng.
- `android/`: Gradle wrapper, cấu hình Android/Kotlin, manifest và quyền internet.
- `test/`: kiểm thử transport API, xác thực form, bố cục màn hình nhỏ, gửi đánh giá flashcard.
- `docs/VALIDATION.md`: kết quả kiểm tra thực tế và giới hạn xác minh.

## 6. Khi chạy có lỗi

- **Không tìm thấy Flutter:** thêm `flutter\bin` vào PATH, mở lại terminal/Android Studio.
- **Unsupported class file major version / Java:** dự án dùng Gradle 8.12, AGP 8.9.1 và Kotlin 2.1.0. Chọn JDK 17 ở Gradle JDK hoặc cấu hình `flutter config --jdk-dir="DUONG_DAN_JDK_17"` trên máy bạn; kiểm tra bằng `flutter doctor -v`.
- **Không có thiết bị:** bật emulator trước, chạy `flutter devices`.
- **Connection refused / không kết nối:** kiểm tra backend, URL, IP LAN, cổng 8000 và Wi-Fi.
- **401:** đăng nhập lại; kiểm tra thời gian trên máy backend.
- **422 khi tạo quiz:** kiểm tra tài liệu đã READY và số lượng V5 từ 1–5; nội dung lỗi của backend được hiện trong app.
- **AI phản hồi chậm:** kiểm tra AI/Ollama ở backend. Nếu timeout, kiểm tra danh sách đã tạo trước khi bấm tạo lại.
- **Không chạy Gradle sync ngay sau khi giải nén:** mở đúng project Flutter, chạy `flutter pub get`, sau đó chạy app từ `lib/main.dart` để Flutter ghi đường dẫn SDK cục bộ. Không copy `local.properties` từ máy khác.

## 7. Tạo APK để thử trên điện thoại

Sau khi backend/API đã cấu hình đúng và các kiểm tra trên máy bạn đạt:

```powershell
flutter build apk --debug
```

APK ở `build\app\outputs\flutter-apk\app-debug.apk`. Đây là hướng dẫn build; ZIP không kèm APK đã build.
