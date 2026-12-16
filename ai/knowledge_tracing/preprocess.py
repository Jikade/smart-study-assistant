"""Turn the EdNet KT1 archives into feature arrays. Reads the zips without extracting them."""

from __future__ import annotations

import argparse
import csv
import hashlib
import io
import json
import random
import sys
import zipfile
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "backend"))
from app.services.kt_model import MAX_HISTORY, Interaction, sequence_features  # noqa: E402


def sha256(path: Path) -> str:
    with path.open("rb") as file:
        return hashlib.file_digest(file, "sha256").hexdigest()


def read_csv(archive: zipfile.ZipFile, name: str) -> list[dict[str, str]]:
    with archive.open(name) as raw:
        return list(csv.DictReader(io.TextIOWrapper(raw, encoding="utf-8-sig")))


def load_questions(path: Path) -> dict[str, tuple[str, str]]:
    """question_id -> (correct answer, tag set). A whole tag set is one skill.

    Chosen over "TOEIC part + first tag" on validation log loss (docs: DATASET_CARD.md)."""
    with zipfile.ZipFile(path) as archive:
        name = next(n for n in archive.namelist() if n.rsplit("/", 1)[-1] == "questions.csv")
        return {
            row["question_id"]: (row["correct_answer"], row["tags"])
            for row in read_csv(archive, name)
            if row["tags"] not in ("", "-1")
        }


def load_user(rows: list[dict[str, str]], questions: dict[str, tuple[str, str]]) -> list[Interaction]:
    rows = [r for r in rows if r["question_id"] in questions and r["user_answer"]]
    rows.sort(key=lambda r: int(r["timestamp"]))
    return [
        Interaction(
            skill=questions[r["question_id"]][1],
            correct=r["user_answer"] == questions[r["question_id"]][0],
            hours=int(r["timestamp"]) / 3_600_000,
            group=r["solving_id"],
        )
        for r in rows[:MAX_HISTORY]
    ]


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--kt1", type=Path, required=True)
    parser.add_argument("--contents", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--users", type=int, default=20_000)
    parser.add_argument("--min-interactions", type=int, default=20)
    parser.add_argument("--seed", type=int, default=42)
    args = parser.parse_args(argv)

    questions = load_questions(args.contents)
    queries, contexts, correct, lengths, names = [], [], [], [], []
    too_short = 0
    with zipfile.ZipFile(args.kt1) as archive:
        members = sorted(n for n in archive.namelist() if n.endswith(".csv"))
        random.Random(args.seed).shuffle(members)
        for member in members:
            if len(names) == args.users:
                break
            items = load_user(read_csv(archive, member), questions)
            if len(items) < args.min_interactions:
                too_short += 1
                continue
            user_queries, user_contexts = sequence_features(items)
            queries.append(user_queries)
            contexts.append(user_contexts)
            correct.append(np.array([i.correct for i in items], dtype=bool))
            lengths.append(len(items))
            names.append(Path(member).stem)
    if len(names) < 10:
        raise SystemExit(f"Only {len(names)} usable learners found; need at least 10")

    # Members were shuffled, so consecutive blocks are a random split by learner.
    split = np.full(len(names), "train", dtype="<U5")
    held_out = len(names) // 10
    split[:held_out] = "test"
    split[held_out : 2 * held_out] = "val"

    args.out.mkdir(parents=True, exist_ok=True)
    np.savez_compressed(
        args.out / "ednet_kt1.npz",
        queries=np.concatenate(queries),
        contexts=np.concatenate(contexts),
        correct=np.concatenate(correct),
        lengths=np.array(lengths),
        users=np.array(names),
        split=split,
    )
    stats = {
        "kt1_sha256": sha256(args.kt1),
        "contents_sha256": sha256(args.contents),
        "seed": args.seed,
        "min_interactions": args.min_interactions,
        "max_interactions": MAX_HISTORY,
        "learners_rejected_too_short": too_short,
        "learners": {s: int((split == s).sum()) for s in ("train", "val", "test")},
        "interactions": int(sum(lengths)),
        "correct_rate": float(np.concatenate(correct).mean()),
    }
    (args.out / "stats.json").write_text(json.dumps(stats, indent=2), encoding="utf-8")
    print(json.dumps(stats, indent=2))


if __name__ == "__main__":
    main()
