# Ghi chú làm lại giao diện: những thay đổi không chỉ là giao diện

Nhánh `redesign-ui`, so với `main`. File này ghi các thay đổi về hành vi, dữ liệu gửi đi, lời gọi API, thư viện và test. Đổi màu, chữ, bố cục không ghi ở đây. Mỗi lượt làm xong một trang đều cập nhật file này.

Từ đầu đến giờ chưa sửa `backend/`, `frontend/src/api.js`, `frontend/src/state.js`. Mobile chưa sửa `lib/core/api.dart` và `android/`.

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

## AI Chat (commit `dd97b10`)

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

## Quiz (commit `9a66032`)

- Sửa lỗi gửi yêu cầu xuất bản hai lần: mở một hộp thoại rồi bấm Xuất bản ở danh sách từng gửi hai yêu cầu. Lý do: `bindModalEvents` gắn sự kiện cả vào nút ngoài hộp thoại; giờ chỉ gắn trong `#modal-root`.
- Sửa lỗi kẹt bài: nộp được nhưng không lấy được kết quả thì bấm Nộp bài lần nữa sẽ lấy lại kết quả. Lý do: backend trả 409 vì bài đã nộp, trước đây người dùng không xem được điểm.
- Làm bài hiện mỗi lúc một câu, cả đề vẫn nằm trong `#attempt-form`, dữ liệu nộp như cũ. Enter trên một đáp án chuyển sang câu tiếp, không nộp bài. Lý do: tránh lỡ tay nộp.
- Còn câu trống thì hỏi lại trước khi nộp. Lý do: bài đã nộp không sửa được.
- Đồng hồ đếm ngược khi quiz có thời lượng. Hết giờ thì nhắc nộp, **không tự nộp**. Lý do: backend không giới hạn giờ làm bài, tự nộp sẽ là luật mới.
- Đang làm bài hoặc đang nhập quiz thủ công mà đóng hộp thì được hỏi lại (`beforeClose` và `requestCloseModal()` trong `ui.js`). Lý do: trước đây bấm nhầm ra nền tối là mất hết.
- Form tạo bằng AI chỉ hiện tài liệu thuộc môn đã chọn. Lý do: backend từ chối (403) tài liệu của môn khác.
- Tài liệu chọn bằng ô đánh dấu thay cho `<select multiple>`, vẫn là `name="document_ids"`. Kiểu tạo là nhóm nút chọn, vẫn là `name="mode"` với 5 giá trị cũ.
- Số câu tối đa là 5 với kiểu Bám sát tài liệu (V5), 50 với bốn kiểu còn lại. Lý do: đúng theo schema; trước đây ô nhập chặn ở 5 cho mọi kiểu.
- Chỉ ba kiểu Chủ đề yếu, Thích ứng, Đến hạn ôn bắt buộc chọn môn (`needsSubject()` trong `views.js`). Lý do: backend chỉ báo "subject_id is required" cho ba kiểu này. Ở commit `9a66032` web bắt buộc nhầm cả kiểu Bám sát tài liệu (V5); đã sửa trong lượt M4 của mobile (commit `838ea5b`). Không chọn môn thì danh sách hiện mọi tài liệu đã sẵn sàng.
- Các ô chỉ V5 dùng (nhóm môn, số câu mỗi phần, quyền xem) ẩn đi ở kiểu khác. Lý do: bốn kiểu kia không gửi các giá trị này.
- Bỏ trống tiêu đề thì báo lỗi ngay dưới ô; thiếu môn hoặc tài liệu cũng vậy, không gửi yêu cầu. Lý do: trước đây phải chờ hộp lỗi.
- Đóng form trong lúc AI đang soạn thì việc tạo vẫn chạy, xong có thông báo nhanh. Lý do: có thể mất vài phút.
- Hộp lỗi tạo quiz đổi lỗi backend thành lý do và cách khắc phục bằng `quizError()` trong `app.js`; nút "Sửa và thử lại" mở lại form với giá trị đã nhập. Lỗi gốc vẫn ghi ở console của trình duyệt.
- Quiz thủ công nhập từng câu bằng form, "Nhập JSON" là tùy chọn nâng cao. Hai cách gửi cùng một dạng dữ liệu như cũ và chuyển qua lại không mất nội dung. JSON được kiểm tra trước khi gửi theo đúng điều kiện của backend.
- Ô môn học của quiz thủ công là danh sách chọn thay cho ô nhập ID, vẫn là `name="subject_id"`. Lý do: người dùng không biết ID.
- Gọi thêm `api.listSubjects` khi mở trang để ghi tên môn lên phiếu. Gọi lỗi thì danh sách quiz vẫn hiện, nhưng phiếu ghi "—" kèm tooltip.

## Flashcards (commit `700780f`)

- Nút chấm đổi từ Again/Hard/Good/Easy thành Quên/Khó/Nhớ/Dễ, vẫn gửi `rating` 0, 1, 2, 3. Bốn nút khóa lại trong lúc lưu. Lý do: tránh bấm nhanh gửi hai lần.
- Sửa lỗi hộp ôn tự mở lại: đóng hộp trong lúc đang lưu lần chấm thì thẻ tiếp theo không còn bật lên. Lý do: trước đây mỗi thẻ mở một hộp thoại mới.
- Chấm ít nhất một thẻ rồi đóng hộp thì trang tải lại. Lý do: số thẻ đến hạn trên trang đã cũ.
- Đang ôn có thể lật về xem lại câu hỏi. Thời gian gửi đi vẫn tính từ lúc hiện thẻ tới lúc chấm.
- Thẻ trong bộ lật khi bấm hoặc nhấn Enter, không lật khi rê chuột. Lý do: rê chuột ngang qua làm lật ngoài ý muốn, và không dùng được trên điện thoại.
- Mỗi xấp thẻ ghi số thẻ đến hạn của bộ đó, tính từ dữ liệu `dueCards` sẵn có. Đủ 100 thẻ thì không ghi. Lý do: API chỉ trả tối đa 100 thẻ nên số theo bộ có thể thiếu.
- Form tạo bộ thẻ chọn tài liệu bằng ô đánh dấu, vẫn là `name="document_ids"`, và chỉ hiện tài liệu của môn đã chọn. Lý do: backend từ chối (403) tài liệu của môn khác. Form này và form tạo quiz dùng chung `readyDocs()`, `docPick()`, `filterDocs()` trong `views.js`.
- Lỗi tạo bộ thẻ hiện trong form bằng tiếng Việt (`deckError()` trong `app.js`), form giữ nguyên giá trị. AI soạn thiếu thẻ thì nói rõ soạn được mấy thẻ.
- Đóng form trong lúc AI đang soạn thì việc tạo vẫn chạy, xong có thông báo nhanh, không vẽ lại trang khác đang mở.
- Câu báo không tải được thẻ đến hạn còn chữ "deck". Lý do: `test_frontend_learning_reliability_v1.py` tìm nguyên văn câu "Danh sách deck vẫn được hiển thị".

## Kế hoạch (commit `700780f`)

- Trạng thái nhiệm vụ là nhóm nút chọn thay cho `<select>`, vẫn giữ class `task-status`, `data-task` và gọi `api.updateStudyTask` với 4 giá trị cũ.
- Đổi trạng thái hỏng thì nút trở về trạng thái đang lưu trên máy chủ. Lý do: trước đây ô chọn vẫn hiện giá trị chưa lưu được.
- Các lần đổi của cùng một nhiệm vụ được gửi lần lượt. Lý do: phím mũi tên đổi liên tiếp nhiều trạng thái, gửi cùng lúc thì lần về sau cùng có thể không phải lần chọn cuối.
- Nhiệm vụ nhóm theo ngày. Các ngày đã qua gập lại và ghi số việc chưa xong. Lý do: mở ra là thấy hôm nay.
- Tên tài liệu và "Section" thành "Phần" dùng chung `taskSource()` và `taskTitle()` với trang Tổng quan.
- Việc bỏ qua không tính là việc còn dở khi đếm, nhưng vẫn nằm trong tổng số nhiệm vụ.
- Thanh trên mỗi tờ lịch là số ngày đã trôi qua, không phải số việc đã xong. Lý do: danh sách kế hoạch không kèm nhiệm vụ, muốn có phải gọi thêm một API cho mỗi kế hoạch.
- Ngày bắt đầu mặc định và các ngày hiển thị tính theo giờ máy. Lý do: trước đây tính theo giờ UTC nên trước 7 giờ sáng ở Việt Nam form điền ngày hôm qua.
- Form tạo kế hoạch báo lỗi ngay dưới ô: ngày thi trước ngày bắt đầu, số phút ngoài khoảng 1 đến 720. Lý do: đúng điều kiện của backend.
- Gọi thêm `api.listSubjects` khi mở trang và khi mở chi tiết, để ghi tên môn. Gọi lỗi thì danh sách ghi "—" kèm tooltip.

## Phân tích (commit `b9e3990`)

- Lý do đề xuất được viết lại từ trạng thái và điểm, không hiện câu của backend. Lý do: backend trả câu tiếng Anh. Mốc 60% và 80% trong câu lấy theo backend; backend đổi mốc thì phải sửa `recommendReason()` và `weakNote()` trong `views.js`.
- Tên chiến lược và thuật toán đổi thành câu mô tả ngắn; giá trị lạ thì không hiện. Điểm ưu tiên trong lịch 7 ngày không hiện nữa. Lý do: đây là thông số nội bộ.
- Chủ đề yếu, đề xuất hoặc lịch tải lỗi thì phần đó tự báo lỗi, các phần khác vẫn hiện. Lý do: không được báo nhầm lỗi tải là không có dữ liệu.
- Chủ đề chưa có lượt trả lời nào hiện "—" thay cho 0%. Lý do: chưa làm khác với làm sai hết.

## Cộng đồng (commit `b9e3990`)

- Loại bài chia sẻ suy từ `quiz_id`. Lý do: API thật không trả `resource_type`.
- Nút Thích và Lưu khóa lại trong lúc gửi. Lý do: API là bật/tắt, bấm nhanh hai lần sẽ tự hủy.
- Sao chép xong có thông báo ghi bản sao nằm ở đâu; quiz sao chép là bản nháp. Lý do: trước đây không biết tìm ở đâu.
- Hộp chia sẻ nói trước quiz hoặc bộ thẻ sẽ thành công khai. Lý do: backend tự đổi `visibility` khi chia sẻ, trước đây không báo.
- Tiêu đề bài được điền sẵn theo tên mục đang chọn cho tới khi người dùng tự sửa. Lý do: bớt phải gõ lại.
- Chia sẻ lại một mục đã có trên bảng thì báo là đã có từ trước. Lý do: backend trả bài cũ, tiêu đề và mô tả mới không được lưu.
- Lỗi chia sẻ hiện trong form bằng tiếng Việt. Không có quiz hay bộ thẻ nào thì nút Chia sẻ bị khóa.

## Xuất file (commit `6652e23`)

- Gọi thêm `api.listQuizzes`, `api.listDecks`, `api.listStudyPlans` khi mở trang để ghi tên nội dung thay cho mã. Gọi lỗi hoặc nội dung đã bị xóa thì ghi loại và số, ví dụ "Quiz số 12". Lý do: API xuất file chỉ trả loại và mã.
- Lỗi của backend được đổi sang tiếng Việt bằng `exportErrorText()` trong `views.js`, dùng cho cả danh sách và form. Lỗi lạ thành câu chung.
- Lỗi tạo tệp hiện trong form. Tạo hỏng (422) thì danh sách phía sau cũng tải lại. Lý do: backend vẫn lưu một bản ghi lỗi.
- Đóng form trong lúc đang tạo thì việc tạo vẫn chạy, xong có thông báo nhanh, không đóng hộp khác hay vẽ lại trang khác đang mở.
- Không tải được danh sách nội dung thì bấm "Tạo bản xuất" có báo lỗi. Lý do: trước đây bấm mà không có gì xảy ra.
- Tải xong có thông báo ghi tên tệp. Tên tệp tải về giữ như cũ.
- Định dạng là hai ô chọn thay cho `<select>`, vẫn là `name="file_format"` với `DOCX` và `PDF`, mặc định DOCX.
- Form nói trước tệp gồm những gì, trong đó tệp quiz có đánh dấu đáp án đúng. Câu này viết theo `export_service.py`; backend đổi nội dung tệp thì phải sửa `EXPORT_CONTENT` trong `views.js`.

## Thông báo (commit `6652e23`)

- Không hiện `payload` dạng JSON nữa. Lý do: đây là dữ liệu kỹ thuật, tiêu đề và nội dung đã đủ nghĩa.
- Nhóm theo Hôm nay, Hôm qua, 7 ngày qua, Trước đó, tính theo giờ máy. Thứ tự giữ như backend trả về.
- Nút "Đã đọc" khóa lại trong lúc gửi; thông báo không còn nữa (404) thì báo và tải lại danh sách.

## Hồ sơ (commit `6652e23`)

- Sửa lỗi có sẵn từ `main`: liên kết ảnh đại diện hỏng thì trang báo lỗi JavaScript và không hiện chữ cái đầu của tên. Lý do: `onerror` xóa ảnh trước rồi mới tìm phần tử cha.
- Họ tên dưới 2 ký tự bị chặn ở client, lỗi hiện ngay dưới ô. Lý do: trước đây để trống tên vẫn báo đã lưu dù tên không đổi.
- Các ô được cắt khoảng trắng hai đầu và giới hạn độ dài theo backend (150, 64, 20 ký tự). Lỗi lưu hiện trong form bằng tiếng Việt.
- Lưu xong mà đã sang trang khác thì không vẽ lại trang đó.

## Developer và trang không tìm thấy (commit `6652e23`)

- Nhãn "Public" ở Developer giữ nguyên tiếng Anh như `main`. Lý do: bảng dịch `LABELS` đã đổi nhầm nó thành "Công khai".
- Địa chỉ sai thì ghi "Không có trang nào ở địa chỉ …" thay cho chỉ ghi địa chỉ.

## Mobile: nền tảng (lượt M1, commit `0826427`)

- Nhúng font vào `assets/fonts`: Bricolage Grotesque 700, Be Vietnam Pro 400, 500, 600, 700, khoảng 575 KB, kèm giấy phép OFL. Không thêm package nào. Lý do: cùng chữ với web và không cần mạng.
- Thêm `assets/textures/grain.png` (15 KB) làm vân giấy dùng chung.
- `theme.dart` dựng bản sáng và bản tối từ `tokens.dart`. Cách lưu lựa chọn (`theme_mode`) giữ nguyên.
- Các hằng `brand`, `brandDeep`, `accent`, `muted`, `line` được giữ cho các màn hình chưa làm lại, đổi sang một sắc độ dùng chung cho cả sáng và tối. Lý do: chúng nằm trong biểu thức `const` nên không đổi theo chế độ được. Tương phản của chữ `muted` mới ở mức tạm. Lượt M5 đã xóa hết các hằng này. Đã bỏ `ink` và `canvas` vì không còn nơi dùng.
- `Pressable` nghiêng theo ngón tay thay cho thu nhỏ; bắt đầu cuộn thì thả ra. Không chặn sự kiện chạm của phần tử con.
- `Reveal`, `Pressable`, `Floating`, `CountUp` và thanh điều hướng tắt chuyển động khi máy bật giảm chuyển động. Lý do: trước đây không xét tới.
- `CountUp` có dấu chấm ngăn hàng nghìn, ví dụ 1.340.
- Thanh điều hướng tự vẽ thay cho `NavigationBar`, vẫn 5 tab, thứ tự và nhãn như cũ. Trình đọc màn hình vẫn nhận ra tab đang chọn.
- Ba nút chọn giao diện sáng, tự động, tối có thêm tooltip. Lý do: chúng chỉ có hình.
- Bỏ dòng "CHÀO MỪNG TRỞ LẠI" trên lời chào.
- `test/widget_test.dart` hỏng sẵn từ `main` (gọi `MyApp`), không sửa. Chạy `flutter test` cả thư mục thì lỗi biên dịch này kéo theo báo lỗi nạp `advanced_test.dart`; chạy riêng các file còn lại thì đạt 9 trên 9.

## Mobile: Đăng nhập, Trang chủ, Cá nhân (lượt M2, commit `b56ac00`)

- Thêm `lib/widgets/desk.dart`: cảnh bàn học vẽ bằng `CustomPainter`, dùng chung cho Đăng nhập, lỗi kết nối, màn hình chờ và Trang chủ. Không thêm package hay ảnh nào.
- Đăng nhập: lỗi từ máy chủ đổi thành câu tiếng Việt theo mã 401, 403, 404, 409, 422, mất mạng và lỗi khác. Lý do: trước đây hiện nguyên văn tiếng Anh và chi tiết kỹ thuật.
- Lỗi kết nối lúc mở app: vẫn 3 nút cũ. Tiêu đề theo nguyên nhân (mất kết nối, hết phiên, máy chủ lỗi), còn địa chỉ đang dùng và gợi ý IP; bỏ dòng chi tiết ngoại lệ.
- Sửa lỗi có sẵn từ `main`: nút "Cấu hình địa chỉ API" ở màn hình lỗi kết nối dùng context nằm trên `MaterialApp` nên không mở được hộp thoại. Đã bọc `Builder` trong `main.dart`.
- `HomeScreen` đổi từ `StatelessWidget` sang `StatefulWidget`, constructor giữ nguyên. Lý do: lịch, chậu cây và khối Nhịp học dùng chung một lần gọi `/gamification/me`.
- Trang chủ gọi thêm `GET /subjects?limit=200`, cùng lời gọi với trang Môn học. Lý do: cần tên và màu môn cho giá sách. Gọi lỗi thì trang vẫn hiện và vẫn mở được Môn học.
- Ô "Môn học" cũ chuyển thành giá sách. Bấm tiêu đề hay gáy sách nào cũng mở trang Môn học như ô cũ, không mở thẳng từng môn. Lý do: mở thẳng là lối tắt mới.
- "Hôm nay học gì" lấy câu chữ từ `last_study_date` và chuỗi học; nút vẫn là "Bắt đầu trò chuyện". Chưa hiện nhiệm vụ như trên web vì Trang chủ cũ không tải kế hoạch học.
- Cá nhân: các mục gom thành hai nhóm Học tập và Cài đặt, đích đến như cũ. Ba nút giao diện có chữ Sáng, Tự động, Tối thay cho hình. Không có ảnh đại diện thì hiện chữ cái đầu của tên, giống web.
- Nội dung các tab chạy xuống dưới thanh điều hướng nổi; lề cuối trang tính theo chiều cao thật của thanh này. Lý do: lề cố định 120 có thể bị che trên máy có thanh điều hướng 3 nút.

## Mobile: Tài liệu, Môn học, Trợ lý AI (lượt M3, commit `a6eec0a`)

Dùng chung, áp dụng cho mọi màn hình kể cả các màn hình chưa làm lại:

- `serverMessage()` trong `common.dart` đổi lỗi mất kết nối và lỗi máy chủ tiếng Anh thành câu tiếng Việt, dùng cho `AsyncView` và `ActionButton`. Lý do: trước đây hiện nguyên văn chi tiết kỹ thuật.
- `confirm()` có tiêu đề, "Giữ lại" và tên việc sẽ làm trên nút. `fieldsDialog()` báo lỗi ngay dưới ô, nhấn Enter để gửi, giới hạn được độ dài. Các tham số thêm đều tùy chọn, nơi gọi cũ không phải sửa.

Tài liệu:

- Trạng thái và lý do lỗi viết như web. `docErrorText()` trong `library.dart` là bản chép của hàm cùng tên trong `views.js`; sửa một bên thì sửa cả bên kia.
- "Tạo chỉ mục AI" bị khóa khi tài liệu chưa `READY`. Lý do: backend luôn từ chối (400).
- Xử lý hỏng thì tải lại tài liệu và hiện lý do. Lý do: backend đã đổi trạng thái dù báo lỗi.
- Màn hình chọn tài liệu chặn ở 20 tài liệu và ghi số đang chọn trên nút.

Môn học:

- Bìa vở lấy màu từ `color_hex`. Từ lượt M4, tạo môn trên điện thoại gửi `#C8643B` thay cho `#6654D9`. Lý do: cùng màu mặc định với web. Môn đã tạo trước đó giữ màu tím; muốn đổi màu thì dùng web, vì thêm ô chọn màu là tính năng mới.
- Tên môn dài tối đa 150 ký tự; lỗi 404, 409, 422 có câu tiếng Việt.
- Hộp xóa nói rõ phần nào được giữ, phần nào mất. Mức nắm vững có nhãn tiếng Việt kèm màu và icon.

Trợ lý AI:

- Hỏi hỏng thì câu hỏi ở lại kèm "Gửi lại câu hỏi". Lý do: như web, backend không lưu câu hỏi khi trả lời lỗi.
- Câu hỏi hiện ngay khi gửi, có đếm giây lúc chờ, và gõ sẵn được câu tiếp theo. Lý do: AI có thể mất cả phút.
- Tin nhắn xếp theo `id`; Markdown và `[SOURCE n]` đổi thành chữ dễ đọc, giống web.
- Thêm phần nguồn, gộp theo tài liệu. Gọi thêm `GET /documents/{id}` một lần cho mỗi tài liệu được trích để lấy tên. Lý do: backend chỉ trả `document_id`.
- **Còn hạn chế:** nguồn chỉ được nhớ tới khi tắt app; mở lại app thì câu trả lời cũ không có nguồn. Muốn sửa phải đổi backend.
- Rời một cuộc trò chuyện thì danh sách được tải lại. Lý do: thời gian trên tờ ghi chú đã cũ.
- Danh sách tài liệu và cuộc trò chuyện không ghi tên môn như web. Lý do: cần gọi thêm API mà màn hình cũ không gọi.

## Mobile: Quiz, Flashcard (lượt M4, commit `838ea5b`)

Dùng chung:

- `labelOf()` và `statusTone()` trong `common.dart` dịch độ khó, cách tạo, trạng thái, quyền xem. Bảng chữ giữ khớp với `LABELS` trong `frontend/src/ui.js`; giá trị lạ hiện "Chưa rõ".
- Sửa lỗi có sẵn từ `main`: các form tạo quiz và bộ thẻ nằm trong `ListView` nên ô đã cuộn khỏi màn hình không được kiểm tra, có thể gửi đi khi còn thiếu. Giờ kiểm tra đủ mọi ô và cuộn tới ô sai đầu tiên.

Tạo quiz và bộ thẻ:

- Kiểu tạo là nhóm thẻ chọn có mô tả, thay cho danh sách thả xuống; vẫn 5 kiểu và 5 địa chỉ API cũ.
- Chỉ ba kiểu Chủ đề yếu, Thích ứng, Đến hạn ôn bắt buộc chọn môn, đúng theo backend và giống web. Trên `main` thì ngược lại: kiểu Bám sát tài liệu bắt buộc, còn ba kiểu kia gửi đi rồi mới bị máy chủ từ chối.
- Lỗi của AI hiện ngay trong form kèm cách khắc phục, giá trị đã nhập còn nguyên. `_quizError()` và `_deckError()` trong `learning.dart` viết theo hai hàm cùng loại trong `frontend/src/app.js`; sửa một bên thì sửa cả bên kia.
- Đang tạo thì có đếm giây và khóa hai nút gửi. Quay lại màn hình trước thì việc tạo vẫn chạy, xong có thông báo nhanh. Lý do: AI có thể mất vài phút.
- Xem trước quiz bỏ tên engine, số kiến thức và số blueprint. Lý do: đây là thông số nội bộ.
- Đang nhập quiz hoặc bộ thẻ thủ công mà thoát thì được hỏi lại. Lý do: trước đây mất hết những gì đã nhập.
- Không thêm ô độ khó và cách nhập JSON như web. Lý do: màn hình cũ không có.

Làm bài và kết quả:

- Đồng hồ tính từ lúc mở bài theo giờ máy, không theo `started_at`. Lý do: giống web, và giờ của điện thoại lệch với máy chủ thì hết giờ sai lúc. Hết giờ vẫn khóa đáp án như cũ và không tự nộp.
- Hộp hỏi trước khi nộp ghi số câu còn trống; chọn "Làm tiếp" thì về câu trống đầu tiên.
- Nộp hỏng thì lý do hiện ngay trên thanh nút, đáp án còn nguyên.
- Thêm dải số câu ở màn hình làm bài và kết quả, như mục đã duyệt của web. Kết quả có thêm điểm từng câu và trạng thái bỏ trống tách khỏi sai.

Ôn thẻ:

- Thẻ lật 3D quanh trục dọc; tắt khi máy bật giảm chuyển động. Nút "Học lại" đổi thành "Quên" như web; `rating` vẫn là 0 đến 3.
- Đã xem đáp án thì nút chấm ở lại, kể cả khi lật về câu hỏi. Gợi ý của thẻ hiện ở mặt câu hỏi. Ôn xong có số thẻ theo từng mức.

## Mobile: Lịch học, Phân tích, Xuất tệp, Hồ sơ, Thông báo, Cộng đồng (lượt M5, chưa commit)

Dùng chung:

- Thêm `lib/core/vi.dart`: câu chữ có sẵn của Material bằng tiếng Việt (bộ chọn ngày, nút quay lại, menu sao chép), khai báo trong `main.dart`. Tuần bắt đầu từ Thứ Hai, nhập ngày theo ngày/tháng/năm. Lý do: trước đây bộ chọn ngày là tiếng Anh; viết tay để không phải thêm package `flutter_localizations`.
- Đã xóa các hằng `brand`, `brandDeep`, `accent`, `muted`, `line` trong `theme.dart`, không còn nơi dùng.
- Nhãn nổi trên ô nhập đặt cỡ 17,5 trong theme. Lý do: Material thu nhãn còn 75%, cỡ 16 thành 12.
- `topicTitle()` trong `common.dart` đổi "Section 3" thành "Phần 3" như `taskTitle()` của web, dùng cho Lịch học, Phân tích và chi tiết môn học.

Lịch học:

- Nhiệm vụ nhóm theo ngày, hôm nay là tờ note màu mật ong, các ngày đã qua gập lại và ghi số việc chưa xong, như web.
- Dòng đầu mỗi nhiệm vụ là tên tài liệu hoặc tên môn. `taskSource()` trong `plans.dart` là bản chép của hàm cùng tên trong `views.js`; sửa một bên thì sửa cả bên kia.
- Vẫn là ô đánh dấu xong hoặc chưa, không có 4 nút trạng thái như web. Lý do: màn hình cũ không có. "Đang làm" và "Bỏ qua" đặt từ web thì hiện thành nhãn.
- Đánh dấu xong thì đổi ngay tại chỗ, không tải lại cả kế hoạch; lưu hỏng thì trả về như cũ. Lý do: trước đây mỗi lần bấm là mất vị trí đang cuộn.
- Gọi thêm `GET /subjects?limit=200` để ghi tên môn. Gọi lỗi thì trang vẫn hiện.
- Ngày thi sớm nhất chọn được là ngày bắt đầu. Lỗi tạo kế hoạch hiện trong form.

Phân tích:

- Lý do đề xuất, tên chiến lược, thuật toán và mốc 60%, 80% viết như web. Sửa `recommendReason()` trong `views.js` thì sửa cả `_reason()` trong `advanced.dart`.
- Phần phụ nào tải lỗi thì báo ngay tại phần đó. Chủ đề chưa làm hiện "—" thay cho 0%.

Xuất tệp:

- Gọi thêm danh sách quiz, bộ thẻ, kế hoạch để ghi tên nội dung thay cho mã. Gọi lỗi thì ghi loại và số.
- Quay lại từ màn hình tạo thì luôn tải lại danh sách. Lý do: tạo hỏng thì backend vẫn lưu một bản ghi lỗi.
- **Còn hạn chế, có sẵn từ `main`:** chạy app trên Chrome thì không lưu được tệp, vì `file_picker` 8 chưa có `saveFile` cho web. Giờ báo bằng tiếng Việt thay cho lỗi kỹ thuật. Trên Android package có hỗ trợ.

Thông báo, Cộng đồng, Hồ sơ:

- Thông báo nhóm theo Hôm nay, Hôm qua, 7 ngày qua, Trước đó. Đóng hộp thoại thì tờ giấy đổi sang đã đọc tại chỗ. Thông báo đã đọc rồi thì mở lại không gửi `read` nữa.
- Bài cộng đồng có loại, người chia sẻ, ngày, số lượt thích và lưu. Không có nút chia sẻ như web; vẫn chia sẻ từ trang chi tiết quiz hoặc bộ thẻ như cũ. Sao chép xong có thông báo ghi bản sao nằm ở đâu.
- Hồ sơ: họ tên dưới 2 ký tự báo ngay dưới ô, lỗi lưu hiện trong form.

## Nút và thao tác mới được giữ lại có chủ ý

Trang cũ không có các nút này. Đã rà soát so với `main` và duyệt giữ; ngoài danh sách này không thêm nút mới (quy tắc ở mục 10 `DESIGN_BRIEF.md`).

- Landing: bấm thẻ 3D để lật, chỉ để trang trí.
- Đăng nhập: nút hiện/ẩn mật khẩu.
- Tổng quan: "Mở kế hoạch học", giấy note nhiệm vụ, từng dòng việc hôm nay và "Xem thêm nhiệm vụ". Lý do: đều là cùng một hành động mở kế hoạch.
- Môn học: 8 ô màu bìa để chọn nhanh, ô chọn màu cũ vẫn còn.
- AI Chat: "Gửi lại câu hỏi" (cả web và mobile) và "Thử lại" khi lỗi; nút về danh sách trên điện thoại.
- Quiz (mobile chỉ có ô số câu và các hộp hỏi lại; câu trước, câu tiếp, thêm câu, xóa câu đã có từ trước): "Sửa và thử lại" trong hộp lỗi; ô số câu ở trang kết quả; khi làm bài có câu trước, câu tiếp, ô số câu và các nút hỏi lại trước khi nộp hoặc thoát; quiz thủ công có thêm câu, xóa câu, đổi giữa nhập từng câu và JSON.
- Flashcards: "Xem lại câu hỏi" khi đang ôn.
- Kế hoạch (web và mobile): mở hoặc gập các ngày đã qua.
- Phân tích (web và mobile): "Xem thêm" ở các danh sách dài.
- Mọi hộp xóa: "Giữ lại" và nút xác nhận, thay cho `confirm()`.

## Các test script trong `frontend/scripts`

Hiện 2 script đạt, 8 script hỏng. Chạy lại trên mã của `main` thì chính 8 script này **đã hỏng sẵn**, vì chúng tìm nguyên văn chuỗi cũ trong file. Chưa sửa hay xóa script nào.

- Việc làm lại giao diện không làm hỏng thêm script nào, nhưng làm hỏng thêm **11 mục kiểm tra** trong các script đã hỏng sẵn:
  - `test_export_download_frontend_v0_1.py`: `endpoint UI 62`. Lý do: bỏ khối "API runtime" trong sidebar, nơi có số 62.
  - `test_frontend_quiz_v5_integration_v1.py`: `V5 requires selected document`, `V5 is default UI mode`, `Question cap is 5 in V5 UI`, `Document multi-select exists`. Lý do: script tìm nguyên văn câu chữ và thẻ HTML cũ; V5 vẫn là mặc định, vẫn bắt buộc có tài liệu và tối đa 5 câu; tài liệu nay chọn bằng ô đánh dấu.
  - `test_quiz_detailed_result_frontend_v0_1.py`: `answer grid`. Lý do: khung đáp án đổi tên class.
  - `test_quiz_result_ui_polish_frontend_v0_1.py`: `celebration icon`, `correct badge text`, `wrong badge text`, `animated correct icon`, `animated wrong icon`. Lý do: bỏ emoji và hiệu ứng nhún, nhãn đổi thành "Đúng" và "Sai".
- Hỏng sẵn trên `main`:
  - `test_community_counts_frontend_v0_3.py`
  - `test_export_download_frontend_v0_1.py` (mục `download event`)
  - `test_export_resource_picker_frontend_v0_2.py`
  - `test_frontend_quiz_v5_integration_v1.py`
  - `test_frontend_vietnamese_display_font_fix_v0_1.py`
  - `test_frontend_vietnamese_heading_lineheight_fix_v0_1.py`
  - `test_quiz_detailed_result_frontend_v0_1.py`
  - `test_quiz_result_ui_polish_frontend_v0_1.py`
