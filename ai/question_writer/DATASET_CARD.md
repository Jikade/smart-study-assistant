# Dữ liệu viết câu hỏi lịch sử

Tải ngày 16/12/2026. Checksum và số lượng: `ai/reports/question_writer/run1/stats.json`.

| Bộ | Vai trò | Số câu hỏi | Giấy phép | Nguồn |
|---|---|---|---|---|
| MLQA tiếng Việt, đoạn lịch sử | Train / validation | 591 / 118 | CC BY-SA 3.0 | https://github.com/facebookresearch/MLQA |
| XQuAD tiếng Việt, đoạn lịch sử | Test | 179 | CC BY-SA 4.0 | https://huggingface.co/datasets/google/xquad |
| Vietnam-History-200K-Vi | Test | 136, từ 68 sự kiện | MIT | https://huggingface.co/datasets/minhxthanh/Vietnam-History-200K-Vi |

- Đoạn được coi là lịch sử khi có từ khóa lịch sử và có mốc thời gian trước 1980. Bộ lọc bằng từ khóa nên còn lẫn một ít nội dung khác.
- Bỏ câu hỏi quá 20 từ, lộ đáp án, dùng đại từ không rõ ("ông ấy", "nó") hoặc hỏi tại sao/như thế nào, theo đúng quy tắc của prompt.
- Train và validation chia theo bài viết. Đoạn trùng với tập test bị loại.
- Vietnam-History có 200.000 dòng nhưng phần tách được chỉ gồm 68 sự kiện lặp lại. Tác giả ghi rõ dữ liệu do AI tạo và có thể sai, nên chỉ dùng để kiểm tra, không dùng để huấn luyện.
- Không có dữ liệu riêng tư của người dùng ứng dụng.
