# Dataset: EdNet KT1

| Mục | Nội dung |
|---|---|
| Nguồn | https://github.com/riiid/ednet |
| Bài báo | https://arxiv.org/abs/1912.03072 |
| Chủ sở hữu | Riiid |
| Giấy phép | CC BY-NC 4.0: ghi nguồn, không dùng thương mại |
| Dung lượng | KT1: 1,2 GB nén, 5,6 GB giải nén (theo README của nguồn) |
| Ngày tải | 11/12/2026, từ Google Drive qua liên kết trên trang nguồn |
| SHA-256 KT1 | `0d13933f90201c5101c7fe8659e44474fa049e3fb93181a8ba6fb3e63267b535` |
| SHA-256 Contents | `aa910a0436d9dbac0ba232f55e27b37ad8d39da285fcf15f1c1eb5d064be98e7` |
| Số bản ghi sau xử lý | 20.000 người học (16.000 / 2.000 / 2.000), 2.534.462 tương tác, tỷ lệ đúng 62,2% |

## Trường sử dụng

- KT1: `timestamp`, `solving_id`, `question_id`, `user_answer`. Không dùng `elapsed_time`.
- `questions.csv`: `question_id`, `correct_answer`, `tags`.

## Xử lý

- Bỏ câu không có tag, câu không có đáp án người học chọn và câu không có trong `questions.csv`.
- Nguyên tổ hợp tag được coi là một kỹ năng (1.792 kỹ năng). Phương án "phần thi + tag đầu" (213 kỹ năng) đã được thử nhưng có loss validation cao hơn ở mọi epoch so sánh được. Log của lần thử nằm trong `ai/reports/knowledge_tracing/`.
- Giữ tối đa 400 tương tác đầu của mỗi người; bỏ người có dưới 20 tương tác.
- Lấy ngẫu nhiên 20.000 người học (seed 42), chia 80/10/10 theo người học. Có 29.073 người bị loại vì dưới 20 tương tác, nên mẫu thiên về người học tích cực.
- Đặc trưng của một câu chỉ dùng các bundle đã nộp trước đó.

## Riêng tư và giới hạn

- Người học chỉ có mã ẩn danh. Không đưa dữ liệu thô vào repository.
- Dữ liệu là luyện thi TOEIC, chủ yếu tại Hàn Quốc, nên có thể không đại diện cho môn đại học ở Việt Nam.
- Trong EdNet gần như mọi bundle chỉ có 1 câu, còn ứng dụng nộp cả bài quiz một lần. Vì vậy khi chạy, backend coi mỗi câu trả lời là một nhóm riêng.
- Với cùng số câu đúng, mô hình đánh giá "sai trước, đúng sau" thấp hơn "đúng trước, sai sau" (0,28 so với 0,48 sau 8 câu). Đây là hành vi học từ dữ liệu, chưa được giải thích, cần ghi vào báo cáo.
