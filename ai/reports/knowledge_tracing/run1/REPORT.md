# Knowledge Tracing: kết quả trên tập test

Nguồn dữ liệu: EdNet KT1, https://github.com/riiid/ednet

```json
{
  "kt1_sha256": "0d13933f90201c5101c7fe8659e44474fa049e3fb93181a8ba6fb3e63267b535",
  "contents_sha256": "aa910a0436d9dbac0ba232f55e27b37ad8d39da285fcf15f1c1eb5d064be98e7",
  "seed": 42,
  "min_interactions": 20,
  "max_interactions": 400,
  "learners_rejected_too_short": 29073,
  "learners": {
    "train": 16000,
    "val": 2000,
    "test": 2000
  },
  "interactions": 2534462,
  "correct_rate": 0.6221596536069588
}
```

## Mọi câu trả lời

| Mô hình | AUC | Accuracy | F1 | Log loss | ECE |
|---|---|---|---|---|---|
| Tỷ lệ đúng chung | 0.5000 | 0.6227 | 0.7675 | 0.6627 | 0.0005 |
| Logistic Regression | 0.6280 | 0.6420 | 0.7577 | 0.6378 | 0.0044 |
| GRU (DKT không phụ thuộc kỹ năng) | 0.6688 ± 0.0004 | 0.6641 ± 0.0006 | 0.7673 ± 0.0008 | 0.6148 ± 0.0004 | 0.0033 ± 0.0003 |

## Chủ đề đã có ít nhất 2 lượt (điều kiện hiển thị trong ứng dụng)

| Mô hình | AUC | Accuracy | F1 | Log loss | ECE |
|---|---|---|---|---|---|
| Tỷ lệ đúng chung | 0.5000 | 0.6485 | 0.7867 | 0.6499 | 0.0263 |
| Logistic Regression | 0.6104 | 0.6595 | 0.7846 | 0.6298 | 0.0094 |
| GRU (DKT không phụ thuộc kỹ năng) | 0.6419 ± 0.0014 | 0.6681 ± 0.0010 | 0.7864 ± 0.0007 | 0.6155 ± 0.0008 | 0.0068 ± 0.0016 |

## Giới hạn

- EdNet là dữ liệu luyện TOEIC; kết quả không chứng minh mô hình dự đoán tốt cho môn học khác.
- Mô hình không biết độ khó của từng câu hỏi.
- Xác suất là tín hiệu xếp ưu tiên ôn tập, không phải dự đoán điểm thi.
- EdNet dùng giấy phép CC BY-NC 4.0 (phi thương mại, phải ghi nguồn).
