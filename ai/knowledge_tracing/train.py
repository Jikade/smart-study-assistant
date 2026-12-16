"""Train baselines and the GRU, evaluate on held-out learners, export for the backend."""

from __future__ import annotations

import argparse
import copy
import json
import sys
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import torch
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import accuracy_score, f1_score, log_loss, roc_auc_score
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler
from torch import nn

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "backend"))
from app.services.kt_model import FEATURE_NAMES, encoder_inputs  # noqa: E402

BATCH_LEARNERS = 64


class SkillAgnosticDKT(nn.Module):
    def __init__(self, hidden: int = 32) -> None:
        super().__init__()
        features = len(FEATURE_NAMES)
        self.gru = nn.GRU(features + 1, hidden, batch_first=True)
        self.head = nn.Sequential(nn.Linear(hidden + features, hidden), nn.ReLU(), nn.Linear(hidden, 1))

    def forward(self, inputs: torch.Tensor, queries: torch.Tensor, contexts: torch.Tensor) -> torch.Tensor:
        states, _ = self.gru(inputs)
        states = torch.cat([torch.zeros_like(states[:, :1]), states], dim=1)
        known = states.gather(1, contexts.unsqueeze(-1).expand(-1, -1, states.shape[-1]))
        return self.head(torch.cat([known, queries], dim=-1)).squeeze(-1)


def load_split(data: dict[str, np.ndarray], name: str) -> list[tuple[np.ndarray, ...]]:
    ends = np.cumsum(data["lengths"])
    return [
        (data["queries"][end - n : end], data["contexts"][end - n : end], data["correct"][end - n : end])
        for end, n, split in zip(ends, data["lengths"], data["split"])
        if split == name
    ]


def batches(learners: list, order: np.ndarray):
    for start in range(0, len(order), BATCH_LEARNERS):
        chosen = [learners[i] for i in order[start : start + BATCH_LEARNERS]]
        pad = lambda arrays: nn.utils.rnn.pad_sequence([torch.from_numpy(a) for a in arrays], batch_first=True)  # noqa: E731
        yield (
            pad([encoder_inputs(q, y) for q, _, y in chosen]),
            pad([q for q, _, _ in chosen]),
            pad([c for _, c, _ in chosen]),
            pad([y.astype(np.float32) for _, _, y in chosen]),
            pad([np.ones(len(y), dtype=bool) for _, _, y in chosen]),
        )


@torch.no_grad()
def predict(model: nn.Module, learners: list, device: str) -> np.ndarray:
    model.eval()
    out = []
    for inputs, queries, contexts, _, mask in batches(learners, np.arange(len(learners))):
        logits = model(inputs.to(device), queries.to(device), contexts.to(device)).cpu()
        out.append(torch.sigmoid(logits)[mask].numpy())
    return np.concatenate(out).astype(np.float64)


def calibration_error(y: np.ndarray, p: np.ndarray) -> float:
    bins = np.minimum((p * 10).astype(int), 9)
    return float(sum((bins == b).mean() * abs(y[bins == b].mean() - p[bins == b].mean()) for b in np.unique(bins)))


def metrics(y: np.ndarray, p: np.ndarray) -> dict[str, float]:
    return {
        "auc": float(roc_auc_score(y, p)),
        "accuracy": float(accuracy_score(y, p >= 0.5)),
        "f1": float(f1_score(y, p >= 0.5)),
        "log_loss": float(log_loss(y, p)),
        "ece": calibration_error(y, p),
    }


def train_gru(train: list, val: list, seed: int, epochs: int, patience: int, device: str):
    torch.manual_seed(seed)
    rng = np.random.default_rng(seed)
    model = SkillAgnosticDKT().to(device)
    optimizer = torch.optim.Adam(model.parameters(), lr=2e-3)
    val_y = np.concatenate([y for _, _, y in val])
    best, best_state, stale, log = float("inf"), None, 0, []
    for epoch in range(1, epochs + 1):
        model.train()
        total = count = 0.0
        for inputs, queries, contexts, target, mask in batches(train, rng.permutation(len(train))):
            logits = model(inputs.to(device), queries.to(device), contexts.to(device))
            mask = mask.to(device)
            loss = nn.functional.binary_cross_entropy_with_logits(logits[mask], target.to(device)[mask])
            optimizer.zero_grad()
            loss.backward()
            nn.utils.clip_grad_norm_(model.parameters(), 1.0)
            optimizer.step()
            total += loss.item() * int(mask.sum())
            count += int(mask.sum())
        val_p = predict(model, val, device)
        row = {
            "seed": seed,
            "epoch": epoch,
            "train_log_loss": total / count,
            "val_log_loss": float(log_loss(val_y, val_p)),
            "val_auc": float(roc_auc_score(val_y, val_p)),
        }
        log.append(row)
        print(row, flush=True)
        if row["val_log_loss"] < best:
            best, best_state, stale = row["val_log_loss"], copy.deepcopy(model.state_dict()), 0
        else:
            stale += 1
            if stale == patience:
                break
    model.load_state_dict(best_state)
    return model, best, log


def write_report(out: Path, report: dict) -> None:
    lines = [
        "# Knowledge Tracing: kết quả trên tập test",
        "",
        f"Nguồn dữ liệu: {report['source']}",
        "",
        "```json",
        json.dumps(report["data"], indent=2),
        "```",
    ]
    for subset, title in (("all", "Mọi câu trả lời"), ("warm", "Chủ đề đã có ít nhất 2 lượt (điều kiện hiển thị trong ứng dụng)")):
        lines += ["", f"## {title}", "", "| Mô hình | AUC | Accuracy | F1 | Log loss | ECE |", "|---|---|---|---|---|---|"]
        for name, result in report["test"].items():
            cells = []
            for key in ("auc", "accuracy", "f1", "log_loss", "ece"):
                values = [run[subset][key] for run in result]
                cells.append(f"{np.mean(values):.4f}" + (f" ± {np.std(values):.4f}" if len(values) > 1 else ""))
            lines.append(f"| {name} | " + " | ".join(cells) + " |")
    lines += [
        "",
        "## Giới hạn",
        "",
        "- EdNet là dữ liệu luyện TOEIC; kết quả không chứng minh mô hình dự đoán tốt cho môn học khác.",
        "- Mô hình không biết độ khó của từng câu hỏi.",
        "- Xác suất là tín hiệu xếp ưu tiên ôn tập, không phải dự đoán điểm thi.",
        "- EdNet dùng giấy phép CC BY-NC 4.0 (phi thương mại, phải ghi nguồn).",
    ]
    (out / "REPORT.md").write_text("\n".join(lines) + "\n", encoding="utf-8")


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data", type=Path, required=True, help="folder written by preprocess.py")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--source", default="EdNet KT1, https://github.com/riiid/ednet")
    parser.add_argument("--epochs", type=int, default=30)
    parser.add_argument("--patience", type=int, default=3)
    parser.add_argument("--seeds", type=int, nargs="+", default=[0, 1, 2])
    args = parser.parse_args(argv)
    device = "cuda" if torch.cuda.is_available() else "cpu"

    with np.load(args.data / "ednet_kt1.npz", allow_pickle=False) as archive:
        data = {name: archive[name] for name in archive.files}
    train, val, test = (load_split(data, name) for name in ("train", "val", "test"))
    train_x = np.concatenate([q for q, _, _ in train])
    train_y = np.concatenate([y for _, _, y in train])
    test_x = np.concatenate([q for q, _, _ in test])
    test_y = np.concatenate([y for _, _, y in test])
    warm = test_x[:, 0] >= np.log1p(2) / 5 - 1e-6

    def evaluate(p: np.ndarray) -> dict:
        return {"all": metrics(test_y, p), "warm": metrics(test_y[warm], p[warm])}

    logistic = make_pipeline(StandardScaler(), LogisticRegression(max_iter=1000)).fit(train_x, train_y)
    results = {
        "Tỷ lệ đúng chung": [evaluate(np.full(len(test_y), train_y.mean()))],
        "Logistic Regression": [evaluate(logistic.predict_proba(test_x)[:, 1])],
    }

    runs = [train_gru(train, val, seed, args.epochs, args.patience, device) for seed in args.seeds]
    results["GRU (DKT không phụ thuộc kỹ năng)"] = [evaluate(predict(model, test, device)) for model, _, _ in runs]

    # Chosen on validation loss, never on test.
    best_model = min(runs, key=lambda run: run[1])[0]
    args.out.mkdir(parents=True, exist_ok=True)
    weights = {name: value.cpu().numpy() for name, value in best_model.state_dict().items()}
    np.savez(args.out / "kt_model.npz", feature_names=np.array(FEATURE_NAMES), **weights)

    log = [row for _, _, rows in runs for row in rows]
    figure, axis = plt.subplots()
    for seed in args.seeds:
        rows = [row for row in log if row["seed"] == seed]
        axis.plot([r["epoch"] for r in rows], [r["train_log_loss"] for r in rows], "--", label=f"train, seed {seed}")
        axis.plot([r["epoch"] for r in rows], [r["val_log_loss"] for r in rows], label=f"validation, seed {seed}")
    axis.set(xlabel="Epoch", ylabel="Log loss")
    axis.legend()
    figure.savefig(args.out / "loss.png", dpi=150)
    plt.close(figure)

    report = {
        "source": args.source,
        "data": json.loads((args.data / "stats.json").read_text(encoding="utf-8")),
        "config": {"epochs": args.epochs, "patience": args.patience, "seeds": args.seeds, "device": device},
        "test": results,
        "log": log,
    }
    (args.out / "report.json").write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")
    write_report(args.out, report)
    print((args.out / "REPORT.md").read_text(encoding="utf-8"))


if __name__ == "__main__":
    main()
