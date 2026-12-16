# Giai đoạn 1: Knowledge Tracing và kế hoạch ôn thi thích ứng

Trạng thái: hướng thiết kế đã được duyệt ngày 11/12/2026. Giai đoạn 2 (fine-tune LLM) nằm ngoài tài liệu này.

## Mục tiêu

- Tự huấn luyện mô hình dự đoán xác suất trả lời đúng từ dữ liệu thật (EdNet KT1), có baseline để so sánh.
- Dùng dự đoán đó để xếp lịch ôn theo ngày thi và cập nhật lịch sau mỗi quiz.
- Không tuyên bố metric nào khi chưa huấn luyện trên EdNet. Chưa có mô hình thì ứng dụng vẫn chạy như cũ.

## Cách tiếp cận đã xét

| Cách | Đánh đổi |
|---|---|
| DKT chuẩn, embedding theo mã kỹ năng | Mã TOEIC không ánh xạ được sang mục tài liệu của người dùng, nên không dùng được |
| **DKT không phụ thuộc mã kỹ năng (chọn)** | Dùng được cho mọi môn; mất thông tin độ khó riêng của từng câu |
| Service AI riêng | Thêm container và giao thức cho một GRU nhỏ; chỉ tách khi có yêu cầu |

## Mô hình

- Đặc trưng: số lượt, tỷ lệ đúng và kết quả gần nhất của chủ đề; thời gian từ lần luyện trước; tổng số lượt; tỷ lệ đúng chung.
- GRU mã hóa lịch sử trước bundle hiện tại. Khi huấn luyện, các câu cùng bundle không nhìn thấy kết quả của nhau.
- Khi chạy trong ứng dụng, mỗi câu trả lời là một nhóm riêng. Gộp cả bài quiz thành một nhóm cho kết quả sai (đúng 3/3 mà dự đoán 15%), vì trong EdNet gần như mọi bundle chỉ có 1 câu.
- "Kỹ năng" trong EdNet là nguyên tổ hợp tag của câu hỏi; trong ứng dụng là `document_sections`.
- `backend/app/services/kt_model.py` là nguồn duy nhất cho đặc trưng và suy luận, dùng chung khi huấn luyện và khi chạy.
- Câu bỏ trống không đưa vào KT. `elapsed_time` không dùng vì ứng dụng không ghi thời gian từng câu.

## Kế hoạch học

- `Priority = 0.4W + 0.3I + 0.2F + 0.1R`, mỗi biến thang 0–100. Trọng số là giả định ban đầu.
- `W`: `100(1 - p)` từ KT; thiếu mô hình thì `100 - mastery`; dưới 2 lượt thì 50.
- `I`: độ dài nội dung của mục, là giá trị thay thế tạm vì chưa có độ quan trọng do giảng viên nhập.
- `F`: tỷ lệ sai. `R`: số ngày chưa ôn, chạm trần sau 14 ngày.
- Tổng số phút mỗi ngày không vượt quỹ. Thiếu chỗ thì bỏ mục ưu tiên thấp nhất và ghi rõ.
- Chưa có lịch sử làm bài thì giữ thứ tự tài liệu.
- Sau khi nộp quiz, chỉ nhiệm vụ STUDY còn PENDING được xếp lại. Lỗi xếp lịch không làm hỏng bài đã nộp.

## Các bước thực hiện

1. `kt_model.py`: đặc trưng và suy luận numpy. Kiểm tra: không rò rỉ tương lai hoặc trong cùng bundle.
2. `ai/knowledge_tracing/`: tiền xử lý, baseline, GRU, báo cáo. Kiểm tra: người học không trùng giữa các tập, numpy khớp PyTorch.
3. `kt_service.py` và API topic-mastery. Kiểm tra: thiếu mô hình thì trả `null`.
4. `study_plan_service.py` và `submit_attempt`. Kiểm tra: quỹ phút, ưu tiên, giữ nguyên nhiệm vụ đã làm.
5. Web và mobile hiển thị xác suất kèm độ tin cậy.
6. Chạy thử toàn luồng trên PostgreSQL.
7. Tải EdNet, huấn luyện thật, lưu báo cáo. Cần người dùng đồng ý tải.
