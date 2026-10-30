# Kiểm tra bản giao

## Đã thực hiện

- Giải nén và đọc dự án gốc: backend FastAPI, frontend JavaScript, chưa có Flutter.
- Đối chiếu cấu trúc request/response trực tiếp với router, schema và SQL view của backend.
- Kiểm tra cú pháp bằng tree-sitter-dart: 14 tệp Dart (12 tệp ứng dụng và 2 tệp test), không phát hiện lỗi cú pháp. Đây không phải kết quả `flutter analyze`.
- Kiểm tra các import tương đối của mã Dart: không thiếu tệp.
- Parse XML: 7 tệp Android hợp lệ.
- Đối chiếu SHA-256: toàn bộ 211 tệp gốc giữ nguyên từng byte.
- Mẫu Android lấy từ mã nguồn Flutter tag 3.35.4: AGP 8.9.1, Kotlin 2.1.0, Gradle 8.12. Gradle wrapper JAR từ kho Gradle chính thức, tag v8.11.1; wrapper tải bản Gradle chỉ định trong properties.

## Chưa thực hiện / giới hạn

- Chưa chạy thành công `flutter analyze`, `flutter test`, build APK hoặc emulator Android.
- Trong bước chuẩn bị SDK, cơ chế xét duyệt tự động chặn lệnh Flutter vì phát sinh truy cập link-local metadata endpoint của môi trường. Không chạy lệnh vòng tránh.
- Bộ test trong `test/` đã được viết nhưng CHƯA chạy. Kết quả cú pháp không thay thế kiểm tra kiểu Dart, kiểm thử widget hoặc build Gradle.
- Chưa thực hiện end-to-end với PostgreSQL/AI của người dùng. Luồng API được đối chiếu mã nguồn, chưa xác nhận bằng dữ liệu thật.
- Không có APK đã build và không có ảnh chụp emulator trong bản ZIP.

## Kiểm tra trên máy người dùng

Chạy tại `mobile_flutter`:

```powershell
flutter pub get
flutter analyze
flutter test
flutter run --debug
```

Sau khi backend hoạt động, kiểm tra tuần tự:

1. Đăng ký / đăng nhập; tắt app và mở lại; đăng xuất.
2. Tạo môn học, mở tài liệu theo môn, tải tệp lên.
3. Xử lý tài liệu thành READY, tạo embedding nếu hỏi đáp cần dùng.
4. Tạo quiz V5 1–5 câu, chọn đáp án, nộp bài, xem điểm và giải thích.
5. Tạo flashcard, lật thẻ, đánh giá mức nhớ, kiểm tra lịch ôn.
6. Tạo kế hoạch và đánh dấu một nhiệm vụ hoàn thành; mở lại để kiểm tra.
7. Tạo hội thoại theo tài liệu và đặt câu hỏi.
8. Tắt backend để kiểm tra thông báo lỗi và nút thử lại.
9. Kiểm tra trên điện thoại hẹp / bàn phím mở / cỡ chữ lớn.

Nguồn cài đặt Flutter Android: https://docs.flutter.dev/platform-integration/android/setup
Mẫu Android: https://github.com/flutter/flutter/tree/3.35.4/packages/flutter_tools/templates/app
Gradle wrapper: https://github.com/gradle/gradle/tree/v8.11.1/gradle/wrapper

## Cập nhật: đưa tính năng web sang mobile

- `flutter analyze`: không có lỗi mới; còn 3 cảnh báo có sẵn (api.dart x2, plans.dart x1).
- `flutter test`: 9 test đạt (thêm test tải byte xuất file và test form quiz thủ công).
- CHƯA chạy trên emulator/thiết bị và CHƯA kiểm thử với backend thật: Analytics, Xuất tệp (lưu file bằng `FilePicker.saveFile`), sửa hồ sơ, các chế độ quiz weak/adaptive/due, xem trước V5 cần được thử thủ công.
