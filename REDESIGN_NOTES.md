# Ghi chú làm lại giao diện: những thay đổi không chỉ là giao diện

Nhánh `redesign-ui`, so với `main`. File này ghi các thay đổi về hành vi, dữ liệu gửi đi, lời gọi API, thư viện và test. Đổi màu, chữ, bố cục không ghi ở đây. Mỗi lượt làm xong một trang đều cập nhật file này.

Từ đầu đến giờ chưa sửa `backend/`, `frontend/src/api.js`, `frontend/src/state.js`. Mobile mới có thêm `lib/core/tokens.dart`, chưa màn hình nào dùng.

## Khung chung (commit `a2daa60`)

- Bỏ nền chim bay: xóa `vanta-birds.js`, bỏ thẻ tải Vanta và three.js r134 trong `index.html`. Lý do: không hợp phong cách mới và tải nặng ở mọi trang.
- `confirm()` của trình duyệt được thay bằng `confirmModal()`, hộp xóa ghi rõ tên thứ sắp xóa. Lý do: cùng phong cách và tránh xóa nhầm.
- `closeModal()` và `modal()` trả focus về nút đã mở hộp, khóa trang phía sau (`inert`) và nhận hàm `onClose`. Lý do: dùng được bằng bàn phím, và có chỗ chạy việc cần làm sau khi đóng hộp.
- Phím Esc đóng được cả ngăn kéo sidebar; đang mở hộp thoại thì đóng hộp trước. Lý do: trước đây Esc chỉ đóng hộp thoại.
- Sidebar chuyển thành ngăn kéo từ 1080px trở xuống, trước là 1320px. Lý do: laptop 1366px và nhỏ hơn một chút vẫn đủ chỗ cho sidebar.
- Bỏ khối "API runtime" trong sidebar; `#/developer` vẫn mở được bằng địa chỉ. Lý do: người học không cần thông tin này.
- Chuyển trang mà dữ liệu về chậm hơn 250ms thì hiện khung xương. Lý do: trước đây trang cũ đứng im, trông như bị treo.
- Sang trang khác thì cuộn về đầu, tải lại cùng trang thì giữ chỗ đang xem. Lý do: trước đây trang mới có thể mở ra ở giữa.
- Trạng thái máy chủ hiện "Đã kết nối" hoặc câu báo lỗi, chi tiết backend và DB nằm trong tooltip. Lý do: người học không cần đọc thông số kỹ thuật.
- Các giá trị thô như `READY`, `MEDIUM` được dịch ở `LABELS` trong `ui.js`, giá trị gửi lên máy chủ giữ nguyên. Lý do: giao diện tiếng Việt.

## Landing và đăng nhập (commit `6f4427d`)

- Landing dùng three.js 0.170 từ jsDelivr, chỉ tải khi trang cần. `?no3d` hoặc máy không có WebGL thì dùng tranh tĩnh. Lý do: có cảnh 3D mà trang khác không phải tải theo.
- Các liên kết `#features`, `#workflow`, `#tech` chỉ cuộn trang, không dựng lại Landing. Lý do: dựng lại sẽ chạy lại cảnh 3D từ đầu.
- Đăng nhập không còn bắt mật khẩu đủ 8 ký tự ở client, chỉ đăng ký mới bắt. Lý do: độ dài chỉ là quy định khi tạo mật khẩu; lúc đăng nhập để máy chủ trả lời đúng hay sai.
- Email và họ tên được cắt khoảng trắng hai đầu trước khi gửi. Lý do: tránh lỗi khi dán hoặc gõ thừa dấu cách.
- Client tự kiểm tra từng ô và báo lỗi ngay dưới ô, thay cho bong bóng của trình duyệt. Lý do: câu báo bằng tiếng Việt và đúng chỗ.
- Lỗi 401, 403, 409, 422 và lỗi mạng được đổi sang tiếng Việt, hiện trong form thay cho toast. Lý do: máy chủ trả lỗi tiếng Anh và toast tự biến mất.
- Thêm nút hiện/ẩn mật khẩu; đổi qua lại giữa đăng nhập và đăng ký thì giữ email đã gõ. Lý do: bớt phải gõ lại.
- Đăng nhập xong trang chỉ được vẽ một lần. Lý do: trước đây đổi hash rồi gọi `render()` thêm lần nữa, nên dữ liệu bị tải hai lần nếu đang ở hash khác.

## Tổng quan (commit `858490f`)

- Gọi thêm `api.getStudyPlan`, một lần, cho kế hoạch `ACTIVE` mới nhất. Lý do: cần nhiệm vụ của hôm nay. Không có kế hoạch hoặc gọi lỗi thì trang vẫn hiện bình thường.
- Giới hạn tải môn học tăng từ 6 lên 100, giá sách vẫn chỉ hiện 6 cuốn. Lý do: tờ note cần tra tên môn của kế hoạch, môn đó có thể nằm ngoài 6 môn đầu.
- Đóng hộp kế hoạch thì Tổng quan tự tải lại nếu vừa đổi trạng thái nhiệm vụ. Lý do: giấy note và danh sách việc phải khớp với trạng thái mới.
- Nút chính đổi theo dữ liệu: chưa có tài liệu thì "Tải tài liệu lên", có rồi thì "Mở kế hoạch học". Lý do: dẫn người mới tới bước đầu tiên.
- `Section <số>` trong tên nhiệm vụ hiện thành `Phần <số>`, chỉ khi khớp đúng mẫu và không sửa dữ liệu. Lý do: backend đặt tên này bằng tiếng Anh.
- Màu mặc định của môn đổi từ `#b8ff5a` sang `#C8643B`. Môn đang lưu `#b8ff5a` cũng hiện `#C8643B`. Lý do: form cũ tự điền màu đó nên coi như chưa chọn. **Có chủ ý:** mở sửa rồi lưu một môn như vậy sẽ ghi `#C8643B` vào dữ liệu, dù người dùng không đổi màu. Lý do: lưu đúng màu đang thấy trong form.
- `npm run check` kiểm tra thêm `scene-kit.js`, `landing-scene.js`, `dashboard-scene.js`. Lý do: đây là các file JS mới.

## Môn học (commit `f75ffed`)

- Tên và mô tả được cắt khoảng trắng hai đầu; tên trống hoặc chỉ có dấu cách bị chặn ở client; ô tên giới hạn 150 ký tự. Lý do: khớp giới hạn của backend.
- Trùng tên (409) báo ngay dưới ô tên, các lỗi khác hiện trong form bằng tiếng Việt. Lý do: trước đây là toast tiếng Anh.
- Hộp xóa môn ghi đủ hậu quả, khớp `ON DELETE` trong `schema.sql`. Tài liệu, quiz, bộ thẻ, hội thoại, kế hoạch là `SET NULL` nên được giữ; `topic_mastery` và `user_subject_progress` là `CASCADE` nên bị xóa. Lý do: người dùng cần biết mất gì trước khi xóa. Bảng `subject_members` cũng bị xóa theo nhưng không nhắc trong hộp, vì web chưa có tính năng thành viên.
- Xóa một môn đã bị xóa từ trước (404) thì báo và tải lại danh sách. Lý do: danh sách đang xem đã cũ.
- Nút "Mở" đổi chữ thành "Xem phân tích", hành vi giữ nguyên. Lý do: nút này vẫn luôn dẫn tới trang Phân tích.

## Tài liệu (commit `f75ffed`, `7974234`)

- Sửa lỗi gửi yêu cầu xử lý hai lần: mở chi tiết rồi bấm Xử lý ở bảng từng gửi hai yêu cầu. Lý do: `bindModalEvents` gắn sự kiện cả vào nút ngoài hộp thoại; giờ chỉ gắn trong `#modal-root`.
- Sửa lỗi dễ tải trùng: tải lên được nhưng xử lý hỏng (422) thì form đóng lại, báo đã lưu tệp và tải lại danh sách. Lý do: backend đã lưu tệp, trước đây form vẫn mở như thể chưa tải được.
- Sửa lỗi chen ngang: xử lý hoặc tạo chỉ mục xong không còn đóng hộp thoại khác hay vẽ lại trang khác đang mở. Lý do: việc này có thể mất vài phút, người dùng thường đã sang chỗ khác.
- Xử lý hoặc tạo chỉ mục hỏng thì cũng tải lại danh sách; nếu bấm trong hộp chi tiết thì mở lại chi tiết kèm lý do. Lý do: backend đã đổi trạng thái tài liệu dù báo lỗi.
- Nút "Tạo chỉ mục AI" (trước là "Embed") bị khóa khi tài liệu chưa `READY`. Lý do: backend luôn từ chối trường hợp này (400).
- Ô chọn tệp nhận thêm `.md`. Lý do: backend vốn đã hỗ trợ.
- Gọi thêm `api.listSubjects` để hiện tên môn ở từng tài liệu thay cho kiểu MIME; gọi lỗi thì danh sách vẫn hiện, chỗ tên môn ghi "—" kèm tooltip "Không tải được danh sách môn". Lý do: tên môn có ích hơn với người học, và không được báo nhầm là chưa gắn môn.
- Lỗi kỹ thuật của backend được đổi sang tiếng Việt bằng `docErrorText()` trong `views.js`. Câu lỗi lạ hiện thành câu chung. Lý do: người học không hiểu lỗi Tesseract hay Ollama; lỗi gốc vẫn xem được trong phản hồi API.
- Không tải được đoạn trích thì báo lỗi, không ghi là tài liệu chưa có đoạn trích. Lý do: hai trường hợp này khác nhau.

## AI Chat (chưa commit)

- Sửa lỗi gửi câu hỏi hai lần: đang mở một cuộc trò chuyện mà mở hộp "Cuộc trò chuyện mới" rồi đóng lại thì câu hỏi sau đó bị gửi hai lần. Lý do: `bindModalEvents` gắn thêm sự kiện vào form chat; giờ chỉ `showConversation()` trong `app.js` gắn.
- Sửa lỗi lẫn cuộc trò chuyện: bấm nhanh sang cuộc khác thì tin nhắn của cuộc mở trước không còn ghi đè. Lý do: trước đây phản hồi nào về sau thì hiện.
- Tin nhắn cũ được xếp theo `id` trước khi hiện. Lý do: backend xếp theo `created_at`, mà câu hỏi và câu trả lời lưu cùng lúc nên có thể đảo thứ tự.
- Câu hỏi đang chờ được nhớ theo từng cuộc trò chuyện; rời đi rồi quay lại vẫn thấy. Trả lời xong khi đang ở chỗ khác thì có thông báo nhanh. Lý do: AI có thể mất cả phút.
- Hỏi hỏng thì câu hỏi ở lại kèm lý do và nút "Gửi lại câu hỏi". Lý do: backend không lưu câu hỏi khi trả lời lỗi, trước đây người dùng phải gõ lại.
- Nguồn được nhớ theo tin nhắn cho tới khi tải lại trang. Lý do: backend chỉ trả nguồn ngay sau khi hỏi, API tin nhắn cũ không có; trước đây mở lại cuộc trò chuyện là mất nguồn. **Còn hạn chế:** tải lại trang thì câu trả lời cũ không có nguồn, muốn sửa phải đổi backend.
- Gọi thêm `api.getDocument`, một lần cho mỗi tài liệu được trích. Lý do: nguồn chỉ có `document_id`, cần tên tài liệu. Các đoạn cùng tài liệu được gộp; mã đoạn và điểm tương đồng không hiện nữa.
- Gọi thêm `api.listSubjects` khi mở trang để ghi tên môn lên tờ ghi chú. Gọi lỗi thì chỉ thiếu tên môn.
- Câu trả lời đổi `**đậm**`, tiêu đề `#`, gạch đầu dòng và `[SOURCE n]` thành chữ dễ đọc, sau khi đã `esc()`. Lý do: AI hay trả về ký hiệu Markdown.
- Hộp tạo cuộc trò chuyện chọn tài liệu bằng ô đánh dấu thay cho `<select multiple>`, vẫn là `name="document_ids"` và dữ liệu gửi đi như cũ. Lý do: không phải giữ Ctrl, dùng được trên điện thoại.
- Không tải được danh sách tài liệu thì hộp tạo vẫn mở, vẫn tạo được theo môn. Lý do: trước đây bấm nút mà không có gì xảy ra.

## Các test script trong `frontend/scripts`

Hiện 2 script đạt, 8 script hỏng. Chạy lại trên mã của `main` thì chính 8 script này **đã hỏng sẵn**, vì chúng tìm nguyên văn chuỗi cũ trong file. Chưa sửa hay xóa script nào.

- Việc làm lại giao diện chỉ làm hỏng thêm **một mục kiểm tra**: `endpoint UI 62` trong `test_export_download_frontend_v0_1.py`. Lý do: bỏ khối "API runtime" trong sidebar, nơi có số 62.
- Hỏng sẵn trên `main`:
  - `test_community_counts_frontend_v0_3.py`
  - `test_export_download_frontend_v0_1.py` (mục `download event`)
  - `test_export_resource_picker_frontend_v0_2.py`
  - `test_frontend_quiz_v5_integration_v1.py`
  - `test_frontend_vietnamese_display_font_fix_v0_1.py`
  - `test_frontend_vietnamese_heading_lineheight_fix_v0_1.py`
  - `test_quiz_detailed_result_frontend_v0_1.py`
  - `test_quiz_result_ui_polish_frontend_v0_1.py`
