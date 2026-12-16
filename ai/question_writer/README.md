# Mô hình viết câu hỏi (fine-tune Qwen3-1.7B)

Backend chọn sẵn đáp án và phương án nhiễu; mô hình này chỉ viết câu hỏi từ đoạn nguồn và đáp án. Dữ liệu huấn luyện dùng chính prompt của ứng dụng (`backend/app/services/question_prompt.py`).

## Kết quả lượt 1

"Dùng được" = tối đa 20 từ, không lộ đáp án, và mô hình giám khảo (Qwen3-1.7B gốc, chạy trên máy) đọc đoạn nguồn trả lời ra đúng đáp án.

| Mô hình | XQuAD lịch sử (179 câu) | Lịch sử Việt Nam (136 câu) | Dung lượng | Thời gian mỗi lượt trên CPU |
|---|---|---|---|---|
| Qwen3-1.7B gốc | 27,4% | 44,1% | 1,8 GB | không đo |
| **Đã fine-tune (bản chạy trong Ollama)** | **62,6%** | **66,2%** | 1,8 GB | khoảng 9 giây |
| `qwen3:8b` đang dùng trước đó | 63,1% | 62,5% | 5,2 GB | khoảng 28 giây |

- So với mô hình gốc: tốt hơn rõ rệt. So với `qwen3:8b`: coi như ngang nhau, lợi ích là nhẹ và nhanh hơn khoảng 3 lần.
- Loss validation thấp nhất ở epoch 1 (0,834; trước huấn luyện 1,937) rồi tăng dần, nên bản được giữ là epoch 1.

Giới hạn:
- Giám khảo tự động còn dễ: một số câu hỏi sai vẫn được tính đạt. Cần chấm tay `ai/reports/question_writer/run1/cham_tay.csv` (50 câu, ẩn tên mô hình).
- Chỉ chạy một seed. Dữ liệu huấn luyện chủ yếu là lịch sử thế giới, 591 câu hỏi.

## Chạy lại

Cần GPU NVIDIA 8 GB. Cài `torch` từ https://download.pytorch.org/whl/cu128 rồi cài `requirements.txt`. Thư mục `C:\ssa-ai\llm` bên dưới là nơi chứa dữ liệu và model.

```powershell
python prepare.py --mlqa C:\ssa-ai\llm\mlqa\MLQA_V1.zip --xquad C:\ssa-ai\llm\xquad\xquad_vi.parquet --vietnam-history C:\ssa-ai\llm\history\vh200k.jsonl --out C:\ssa-ai\llm\data
python train.py --model C:\ssa-ai\llm\model\Qwen3-1.7B --data C:\ssa-ai\llm\data --out C:\ssa-ai\llm\run1
python merge.py --model C:\ssa-ai\llm\model\Qwen3-1.7B --adapter C:\ssa-ai\llm\run1\adapter --out C:\ssa-ai\llm\run1\merged
python C:\ssa-ai\llm\llamacpp\src\llama.cpp-b13358\convert_hf_to_gguf.py C:\ssa-ai\llm\run1\merged --outtype q8_0 --outfile C:\ssa-ai\llm\run1\question-writer.gguf
```

Đưa vào Ollama của Docker, sau đó đặt `AI_QUIZ_MODEL=question-writer` trong `.env` ở thư mục gốc:

```powershell
docker exec ssa-ollama mkdir -p /tmp/qw
docker cp C:\ssa-ai\llm\run1\question-writer.gguf ssa-ollama:/tmp/qw/
docker cp Modelfile ssa-ollama:/tmp/qw/
docker exec -w /tmp/qw ssa-ollama ollama create question-writer -f Modelfile
docker exec ssa-ollama rm -r /tmp/qw
```

Chấm điểm và lưu vào PostgreSQL:

```powershell
python evaluate.py --model C:\ssa-ai\llm\model\Qwen3-1.7B --adapter C:\ssa-ai\llm\run1\adapter --data C:\ssa-ai\llm\data --ollama-model qwen3-quiz --ollama-model question-writer --out C:\ssa-ai\llm\run1\evaluation.json
python register_run.py --run C:\ssa-ai\llm\run1 --active
```

Muốn quay về `qwen3:8b`: để trống `AI_QUIZ_MODEL` rồi chạy `docker compose up -d --no-deps backend`.
