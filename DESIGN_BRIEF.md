# DESIGN BRIEF — Làm lại giao diện Smart Study Assistant

> Đọc cùng `SYSTEM_OVERVIEW.md` (kiến trúc) và `UI_INVENTORY.md` (danh sách màn hình).
> Dùng các skill thiết kế đã cài: **ui-ux-pro**, **frontend-design**, **threejs** (cho phần 3D).

---

## 1. Mục tiêu

Làm lại **toàn bộ phần nhìn** của web (`frontend/`) và mobile (`mobile_flutter/`) để sinh viên **muốn mở app ra học**: sáng, ấm, dễ đọc, có chiều sâu 3D tương tác với chuột — nhưng vẫn gọn gàng, không rối.

## 2. Ràng buộc BẮT BUỘC (không được vi phạm)

- **Không thêm, không xóa, không đổi tính năng.** Mọi nút, form, luồng, modal hiện có phải còn nguyên và hoạt động như cũ.
- **Không sửa backend** (`backend/`), **không sửa lớp gọi API** (`frontend/src/api.js`, `frontend/src/state.js`, `mobile_flutter/lib/core/api.dart`).
- Web: giữ nguyên các **`id` của form, `name` của input, mọi thuộc tính `data-*`** và các class mà `app.js` dùng để gắn sự kiện (`.sidebar`, `.mobile-scrim`, `.app-shell`, `#modal-root`, `#toast-root`, `#app`…). Nếu buộc phải đổi tên, sửa đồng bộ trong `app.js` và kiểm tra lại sự kiện.
- Mobile: giữ nguyên tên class màn hình, tham số constructor, luồng `Navigator`, lời gọi `widget.api.*`.
- Đổi **chữ hiển thị** (nhãn, tiêu đề, dịch trạng thái sang tiếng Việt) là được phép vì chỉ là phần nhìn. Lưu ý một số script trong `frontend/scripts/test_*.py` kiểm tra chuỗi cố định — chạy lại và báo nếu fail, không tự ý xóa test.
- Làm trên **nhánh git riêng** (ví dụ `redesign-ui`), commit theo từng phần nhỏ.

## 3. Vấn đề của giao diện hiện tại (từ video xem thử)

| Vấn đề | Biểu hiện |
|---|---|
| Chữ to chữ nhỏ chênh lệch cực đoan | Tiêu đề trang 56–72px đậm 800, trong khi nội dung, nhãn, bảng chỉ 10–12px, khó đọc |
| Tiêu đề kiểu khẩu hiệu "AI viết" | Mỗi trang một câu slogan ("Biến deadline thành lịch học vừa sức.", "Tài liệu là nguồn sự thật.") chiếm nửa màn hình, đẩy nội dung chính xuống |
| Màu gắt, không ấm | Xanh neon `#b9ff63` + tím lavender + cam đào + đen tuyền, sidebar đen nặng nề cạnh nền kem |
| Bố cục trống, nội dung nhỏ | Nội dung dồn giữa, nhiều khoảng trống chết, thẻ nhỏ |
| Lộ chi tiết kỹ thuật cho người dùng | "API RUNTIME · 62 endpoints · FastAPI · PostgreSQL" trong sidebar; trạng thái thô tiếng Anh viết hoa (`PENDING`, `COMPLETED`, `READY`, `WEAKEST_FIRST`, `SPACED_REPETITION_V1`) |
| Thành phần mặc định thô | `<select>` trình duyệt để đổi trạng thái nhiệm vụ, `confirm()` mặc định, ô "Questions JSON" khi tạo quiz thủ công |
| Hiệu ứng nền nhiễu | Hạt tam giác Vanta Birds rải khắp mọi trang, linh vật blob đen trên landing |
| Flashcard | Lưới ô xanh neon đặc, chưa có cảm giác "lật thẻ" |

## 4. Định hướng thiết kế

**Cảm giác:** ấm áp, yên tĩnh, tập trung — như một bàn học gỗ sáng dưới ánh đèn vàng. Sáng nhưng **không trắng chói**.

### Màu (điểm khởi đầu — được phép tinh chỉnh bằng skill, nhưng giữ tông ấm)
| Vai trò | Gợi ý |
|---|---|
| Nền trang | kem ấm `#F5EEE4` |
| Bề mặt thẻ | `#FBF7F1` (không dùng `#FFFFFF` cho mảng lớn) |
| Chữ chính | nâu đen ấm `#2B2420` |
| Chữ phụ | `#7A6D62` |
| Màu chủ đạo | đất nung / cam đất `#C8643B` |
| Phụ 1 | xanh xô thơm (sage) `#7C9A7E` |
| Phụ 2 | vàng mật ong `#E3A93C` |
| Trạng thái | thành công sage, cảnh báo mật ong, lỗi đỏ gạch `#B84A3A` |
- Đường viền, bóng đổ cũng mang tông nâu ấm (không dùng bóng xám/đen).
- Tương phản chữ đạt chuẩn WCAG AA.

### Chữ
- Font phải hỗ trợ **đầy đủ tiếng Việt có dấu** (kiểm tra dấu chồng như "ỗ", "ữ", "ặ" không bị cắt ở line-height thấp).
- Thang chữ cố định, ví dụ: 12 / 14 / **16 (nội dung)** / 18 / 22 / 28 / 36 / 48 (chỉ landing). Nội dung chính tối thiểu 15–16px, nhãn tối thiểu 13px.
- Tiêu đề trang trong app ~28–36px, gọn một dòng; bỏ các câu slogan dài, thay bằng tên trang rõ ràng + mô tả ngắn một dòng.
- Tối đa 2 họ font (một cho tiêu đề, một cho nội dung).

### Bố cục và thành phần
- Lưới và khoảng cách nhất quán (bội số 4/8px), bo góc thống nhất.
- Sidebar sáng (cùng tông kem đậm hơn), không còn khối đen.
- Bỏ khối "API RUNTIME / endpoints" khỏi sidebar người dùng (trang Developer vẫn giữ, chỉ không quảng bá ở sidebar — đường vào `#/developer` vẫn hoạt động).
- Dịch mọi trạng thái sang tiếng Việt thân thiện kèm màu (ví dụ `PENDING` → "Chưa làm", `COMPLETED` → "Đã xong", `READY` → "Sẵn sàng").
- Thay `<select>` trạng thái nhiệm vụ bằng control đẹp hơn (segmented / checkbox) nhưng **vẫn gọi đúng API cũ**; thay `confirm()` bằng modal xác nhận cùng phong cách.
- Flashcard có hiệu ứng **lật thẻ 3D** thật.
- Trạng thái rỗng, đang tải, lỗi đều được thiết kế (không để trang trống).
- Responsive: desktop rộng, laptop 1366px, tablet, điện thoại.

## 5. Hiệu ứng 3D (Three.js — web)

- **Landing hero:** một cảnh 3D chính (ví dụ chồng sách / thẻ học / quả cầu tri thức trừu tượng) phản ứng theo chuột: nghiêng, xoay nhẹ, parallax theo vị trí con trỏ, có quán tính mượt. Ánh sáng ấm.
- **Trong app:** 3D tinh tế, không làm phân tâm khi học:
  - Thẻ nghiêng nhẹ theo chuột khi hover (tilt), có ánh sáng phản chiếu.
  - Có thể có một nền 3D rất nhẹ ở trang Tổng quan; các trang làm việc (Tài liệu, Chat, làm Quiz) giữ nền tĩnh để tập trung.
- Thay thế hoàn toàn Vanta Birds + hạt tam giác hiện tại.
- Hiệu năng và tiếp cận:
  - Tải Three.js lười (chỉ khi cần), dừng render khi tab ẩn hoặc canvas ra khỏi màn hình.
  - Tôn trọng `prefers-reduced-motion` (tắt chuyển động mạnh).
  - Có phương án dự phòng tĩnh nếu WebGL lỗi hoặc máy yếu; giới hạn pixel ratio.
  - Không làm chậm thao tác: 60fps trên laptop phổ thông.
- Dự án hiện không có bước build (HTML/JS thuần, ES modules). Giữ nguyên cách chạy không build: nạp Three.js qua ES module từ CDN (jsDelivr/unpkg) hoặc đặt file vào `frontend/vendor/`.

## 6. Mobile (Flutter)

- Cùng hệ màu, chữ, bo góc với web: dồn vào `lib/core/theme.dart` + `lib/widgets/common.dart` trước.
- Điện thoại không có chuột → thay bằng: thẻ nghiêng theo thao tác chạm/kéo (`Transform` + `Matrix4` có phối cảnh), lật flashcard 3D, chuyển cảnh mượt. Ưu tiên không thêm package nặng; nếu cần package mới phải nêu lý do.
- Giữ chế độ tối hiện có (`ThemeMode`), làm bản tối tông ấm (nâu than, không đen tuyền).
- Chữ tối thiểu 14sp cho nội dung, vùng chạm tối thiểu 44–48px.

## 7. Quy trình làm (có điểm dừng để duyệt)

1. **Bản thử (test) để duyệt hướng:** làm `frontend/redesign-preview.html` độc lập, gồm landing hero 3D + một trang Tổng quan + vài thẻ/nút/form mẫu, dùng dữ liệu tĩnh. **Dừng lại cho mình xem và góp ý** trước khi làm tiếp.
2. Chốt **design tokens** (biến CSS `:root` + hằng trong `theme.dart`).
3. Web: khung chung (sidebar, topbar, modal, toast, nút, badge, input) → Landing + Đăng nhập/Đăng ký → Tổng quan → từng trang → từng modal (theo `UI_INVENTORY.md`).
4. Mobile: theme + widget chung → Đăng nhập → 5 tab chính → màn hình con → hộp thoại.
5. Sau mỗi bước: chạy thử với backend giả, đối chiếu checklist mục 8, commit.

## 8. Checklist chất lượng mỗi màn hình

- [ ] Mọi nút/form/luồng của màn hình còn hoạt động như trước
- [ ] Tiếng Việt có dấu hiển thị đúng, không bị cắt
- [ ] Không còn chữ < 13px ở nội dung; thang chữ đúng
- [ ] Không dùng trắng tinh cho mảng lớn; màu đúng tông ấm
- [ ] Đủ trạng thái: đang tải / rỗng / lỗi
- [ ] Responsive (1440, 1366, 768, 390px)
- [ ] 3D mượt, tắt được khi reduced-motion, không lỗi console
- [ ] `npm run check` (web) / `flutter analyze` (mobile) không lỗi mới

## 9. Chạy thử khi chưa có backend thật

Dùng `mock_backend.py` (đặt ngoài repo, KHÔNG commit):
```bash
python mock_backend.py                 # backend giả, cổng 8000
cd frontend && python -m http.server 5173
cd mobile_flutter && flutter run -d chrome
```
Đăng nhập: email bất kỳ + mật khẩu ≥ 8 ký tự (ví dụ `demo@ssa.vn` / `12345678`).

## 10. Các quyết định đã chốt

> Mục này thắng khi có chỗ khác với các mục phía trên.

### Màu, chữ, chế độ tối
- Nguồn màu, chữ, khoảng cách: `frontend/src/tokens.css` và `mobile_flutter/lib/core/tokens.dart`.
- Nút chính dùng `#A54A25`. `#C8643B` chỉ dùng cho hình và điểm nhấn.
- Font: Bricolage Grotesque cho tiêu đề, Be Vietnam Pro cho nội dung. Mobile chỉ nhúng các độ đậm thật sự dùng.
- Chế độ tối: nền nâu than `#2A211A`. Web chỉ bật khi có `data-theme="dark"`; web chưa có tính năng này, không tự thêm.

### 3D
- **Landing:** bàn học gỗ, đèn rọi theo chuột, thẻ lơ lửng lật được.
- **Tổng quan:** một canvas duy nhất gồm hai phần:
  - dải bàn học: giấy note nhiệm vụ hôm nay, lịch chuỗi học, chậu cây theo cấp;
  - giá sách môn học.
- Chỉ vẽ khi có chuyển động. `?no3d` và máy không có WebGL dùng tranh tĩnh. Tôn trọng reduced-motion.

### Trang Tổng quan
- Nút chính: chưa có tài liệu thì "Tải tài liệu lên", có rồi thì "Mở kế hoạch học".
- Nhiệm vụ hôm nay: chỉ gọi `api.getStudyPlan` cho kế hoạch `ACTIVE` gần nhất; lỗi hoặc không có thì hiện "Chưa có nhiệm vụ hôm nay".
- Tối đa 4 tờ note, việc chưa xong trước, `REVIEW` xếp cuối.
- Dòng đầu tờ note:
  - lấy tên tài liệu từ mô tả `Tài liệu: <file>` (bỏ đuôi, gạch nối thành dấu cách, có tooltip);
  - `REVIEW` hoặc sai dạng thì ghi tên môn của kế hoạch, hoặc "Ôn tập tổng hợp".
- `Học: Section <số>` hiển thị thành "Học: Phần <số>", chỉ khi khớp đúng mẫu.

### Khung chung
- `confirm()` thay bằng hộp xác nhận cùng phong cách.
- Sidebar thành ngăn kéo từ 1080px trở xuống.
- `#/developer` vẫn hoạt động nhưng không có liên kết trong sidebar.

### Cách làm việc
- Lựa chọn hiển thị nhỏ: tự quyết và ghi trong báo cáo. Chỉ hỏi khi ảnh hưởng tính năng, dữ liệu hoặc đổi lớn về nhìn.
- Không thêm nút hoặc hành động mới mà trang cũ (nhánh `main`) không có, kể cả lối tắt tới chức năng sẵn có.
- Các nút mới đã duyệt giữ lại nằm trong `REDESIGN_NOTES.md`, mục "Nút và thao tác mới được giữ lại có chủ ý".
- Trạng thái trống chỉ dùng chữ hướng dẫn, trừ khi trang cũ đã có nút đó (chỉ có trang Môn học). Nút tạo hoặc tải lên luôn nằm ở đầu trang, kể cả khi danh sách trống.
