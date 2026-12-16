# Giai đoạn 2: fine-tune LLM viết câu hỏi từ tài liệu

Trạng thái: **đã duyệt và làm xong lượt 1 (16/12/2026)**. Kết quả: `ai/question_writer/README.md`.

Thay đổi so với bản duyệt: lượt 1 chỉ dùng tài liệu lịch sử theo yêu cầu; dùng Transformers + PEFT thay cho TRL (TRL kéo theo gói tự tải mã từ Hugging Face); lượng tử hóa 8-bit; so sánh thêm với `qwen3:8b`.

## Mục tiêu

- Fine-tune thật một LLM mã nguồn mở bằng QLoRA trên máy của dự án, so sánh với chính mô hình gốc trên cùng tập test.
- Mô hình sau fine-tune phục vụ đúng một việc trong ứng dụng và chỉ được cài khi tốt hơn mô hình gốc.

Không làm: tự pre-train LLM, dùng AI API bên ngoài để sinh dữ liệu hoặc chấm điểm.

## Nhiệm vụ được fine-tune

Trong luồng quiz AI, backend tự chọn đáp án và phương án nhiễu. LLM nhận đoạn nguồn cùng đáp án và trả về câu hỏi dạng JSON `{"items":[{"slot","q"}]}`. Dữ liệu huấn luyện dùng đúng prompt này.

Đây là phạm vi hẹp hơn schema ở mục 6.1 đề cương (LLM tự sinh cả phương án và giải thích). Lý do: kiến trúc hiện tại cố ý giữ đáp án ở backend để tránh đáp án sai.

## Các cách đã xét

| Cách | Đánh đổi |
|---|---|
| **Viết câu hỏi từ đoạn nguồn + đáp án (đề xuất)** | Khớp ứng dụng, có sẵn dữ liệu tiếng Việt giấy phép mở |
| Sinh trọn câu trắc nghiệm như mục 6.1 | Cần 1.000+ mẫu tiếng Việt tự soạn và kiểm duyệt; phải đổi luồng quiz |
| Thay `qwen3:8b` cho mọi tác vụ | Mô hình nhỏ dễ làm chat và flashcard kém đi |

## Dữ liệu

| Bộ | Vai trò | Giấy phép |
|---|---|---|
| MLQA, phần tiếng Việt (hơn 5.000 mẫu) | Train và validation, chia theo bài viết | CC BY-SA 3.0 |
| XQuAD, phần tiếng Việt (1.190 mẫu) | Test độc lập | CC BY-SA 4.0 |
| Tài liệu môn học của bạn | Test theo miền, bổ sung train khi có | Cần quyền sử dụng |

- Bỏ câu hỏi quá 20 từ hoặc chứa nguyên đáp án, theo đúng quy tắc của prompt.
- Loại khỏi train mọi đoạn trùng với XQuAD.
- UIT-ViQuAD lớn hơn (28.000 mẫu) nhưng bản trên Hugging Face không nêu giấy phép; chỉ dùng nếu được UIT cho phép.

## Mô hình và huấn luyện

- Mô hình nền: Qwen3-1.7B (Apache 2.0), vừa với GPU 8 GB và cùng họ với `qwen3:8b` đang dùng.
- Không chọn Qwen2.5-3B vì giấy phép chỉ cho nghiên cứu.
- QLoRA 4-bit bằng TRL và PEFT; loss chỉ tính trên phần trả lời.

## Đánh giá

- Tự động, cùng prompt và cùng tập test: JSON hợp lệ, đúng slot, tối đa 20 từ, không lộ đáp án, ROUGE-L (tham khảo).
- Thủ công: 50 mẫu ẩn tên mô hình, chấm theo rubric (rõ ràng, trả lời được từ đoạn nguồn, đúng đáp án). Cần bạn hoặc giảng viên chấm.

## Triển khai

- Ollama không còn nhận LoRA adapter riêng, nên phải gộp adapter vào mô hình, chuyển sang GGUF và lượng tử hóa bằng llama.cpp.
- Thêm `AI_QUIZ_MODEL`, chỉ dùng ở bước viết câu hỏi. Bỏ trống thì dùng `AI_CHAT_MODEL` như hiện nay.
- Kết quả ghi vào PostgreSQL. Các bảng `ai_*` hiện chỉ có metric của KT nên cần một migration nhỏ.

## Cần tải

| Tệp | Nguồn | Dung lượng |
|---|---|---|
| Qwen3-1.7B | huggingface.co/Qwen/Qwen3-1.7B | 4,06 GB |
| PyTorch bản CUDA và thư viện huấn luyện | download.pytorch.org, PyPI | khoảng 3 GB |
| MLQA_V1.zip | dl.fbaipublicfiles.com (trang MLQA của Facebook Research) | 76 MB |
| XQuAD tiếng Việt | huggingface.co/datasets/google/xquad | 0,24 MB |
| llama.cpp (CPU, Windows) và script chuyển đổi | github.com/ggml-org/llama.cpp | khoảng 30 MB |

Tất cả lưu tại `C:\ssa-ai`.
