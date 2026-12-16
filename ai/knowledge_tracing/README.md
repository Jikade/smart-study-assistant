# Huấn luyện Knowledge Tracing

Thiết kế: `docs/superpowers/specs/2026-12-11-knowledge-tracing-design.md`. Dữ liệu: `DATASET_CARD.md`.

Đặt dữ liệu ngoài OneDrive, ví dụ `C:\ssa-ai`. Dùng Python 3.12. Các lệnh chạy từ thư mục này.

```powershell
py -3.12 -m venv C:\ssa-ai\venv
C:\ssa-ai\venv\Scripts\python -m pip install -r requirements.txt
C:\ssa-ai\venv\Scripts\python -m pytest -q
```

Tải KT1 và Contents từ trang nguồn vào `C:\ssa-ai\raw`, rồi chạy:

```powershell
C:\ssa-ai\venv\Scripts\python preprocess.py --kt1 C:\ssa-ai\raw\EdNet-KT1.zip --contents C:\ssa-ai\raw\EdNet-Contents.zip --out C:\ssa-ai\data
C:\ssa-ai\venv\Scripts\python train.py --data C:\ssa-ai\data --out C:\ssa-ai\run1
```

Kết quả gồm `REPORT.md`, `report.json`, `loss.png` và `kt_model.npz`.

Kết quả lượt đang dùng: `ai/reports/knowledge_tracing/run1/REPORT.md`.

Với Docker, database chạy ở cổng 5433 (đặt trong `.env` ở thư mục gốc) vì PostgreSQL cài trên máy đã chiếm 5432.

## Lưu kết quả vào PostgreSQL và cài mô hình

Kết quả được ghi vào database của ứng dụng: dataset, phiên bản mô hình, metric trên tập test và loss theo epoch. Các bảng `ai_*` được tạo bởi migration `0005_ai_model_registry`. Chuỗi kết nối lấy từ `DATABASE_URL`, nếu không có thì đọc `backend/.env`.

```powershell
cd ..\..\backend
alembic upgrade head
cd ..\ai\knowledge_tracing
C:\ssa-ai\venv\Scripts\python register_run.py --run C:\ssa-ai\run1 --install
```

Nếu bỏ `--install`, lượt huấn luyện chỉ được lưu vào database. Có `--install` thì mô hình còn được chép vào `backend/app/ml/kt_model.npz` và đánh dấu đang dùng. Ghi lại cùng một lượt sẽ thay số liệu cũ, không tạo bản trùng. Sau khi cài, khởi động lại backend; nếu dùng Docker thì build lại image.

Tương tác thô của EdNet không đưa vào database của ứng dụng, để tách dữ liệu nghiên cứu công khai khỏi dữ liệu học tập của người dùng (mục 14 đề cương). Chúng nằm trong `ednet_kt1.npz`, có checksum trong bảng `ai_dataset_versions`.

Chưa có tệp này thì ứng dụng dùng tỷ lệ đúng theo chủ đề như trước.
