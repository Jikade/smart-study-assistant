"""Build the history question-writing dataset from MLQA (train/validation), XQuAD and Vietnam-History (test).

Every row is the exact prompt the backend sends, so the model is trained on the task it will serve.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import random
import re
import sys
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "backend"))
from app.services.question_prompt import question_messages, question_task  # noqa: E402

SEED = 42
MAX_EVIDENCE_CHARS = 500  # the backend's FAST_EVIDENCE_MAX_CHARS
MAX_QUESTION_WORDS = 20  # the prompt's own limit
MAX_ANSWER_WORDS = 12
GROUP = 3

HISTORY = re.compile(
    r"chiến tranh|chiến dịch|triều đại|hoàng đế|đế quốc|đế chế|quân đội|vương quốc|cách mạng|khởi nghĩa|sa hoàng"
    r"|quốc vương|thuộc địa|hiệp ước|nhà vua|vương triều|xâm lược|phong kiến|nổi dậy|đảo chính|thế chiến|trung cổ",
    re.IGNORECASE,
)
PAST = re.compile(r"(?<!\d)(?:1[0-8]\d\d|19[0-7]\d)(?!\d)|thế kỷ|TCN|trước công nguyên", re.IGNORECASE)
# The prompt forbids questions that only make sense next to the source, and why/how questions.
FORBIDDEN = re.compile(
    r"\b(anh ta|anh ấy|cô ấy|cô ta|ông ấy|ông ta|bà ấy|bà ta|của ông|của bà|của họ|của nó|nó|họ|ở đó|ở đây|lúc đó|khi đó"
    r"|thời điểm đó|điều này|người này|sự kiện này|đoạn văn|bài viết|tại sao|vì sao|như thế nào)\b",
    re.IGNORECASE,
)
EVENT = re.compile(r"^\*\*(.+?)\*\* xảy ra năm (\d+)\. (.+?) Đây là cột mốc quan trọng vì (.+)$", re.DOTALL)


def normalize(text: str) -> str:
    return " ".join(re.findall(r"\w+", text.casefold()))


def leaks(question: str, answer: str) -> bool:
    return f" {normalize(answer)} " in f" {normalize(question)} "


def is_history(text: str) -> bool:
    return bool(HISTORY.search(text) and PAST.search(text))


def evidence_around(context: str, start: int, answer: str) -> str | None:
    """Whole sentences around the answer, up to the evidence size the backend sends."""
    ends = [m.end() for m in re.finditer(r"[.!?](?=\s)|\n", context)] + [len(context)]
    spans = list(zip([0, *ends], ends))
    stop = start + len(answer)
    first = next(i for i, (_, e) in enumerate(spans) if start < e)
    last = next(i for i, (_, e) in enumerate(spans) if stop <= e)
    if spans[last][1] - spans[first][0] > MAX_EVIDENCE_CHARS:
        return None
    if first > 0 and spans[last][1] - spans[first - 1][0] <= MAX_EVIDENCE_CHARS:
        first -= 1  # the previous sentence usually names the subject
    return " ".join(context[spans[first][0] : spans[last][1]].split())


def to_item(article: str, context: str, question: str, answer: str, start: int) -> dict | None:
    if context[start : start + len(answer)] != answer:
        return None
    question = re.sub(r"\s+([?.,])", r"\1", " ".join(question.split())).rstrip(".")
    question = question if question.endswith("?") else question + "?"
    clean = answer.strip(" .,;:\"'")
    evidence = evidence_around(context, start, answer)
    if (
        evidence is None
        or not clean
        or len(question.split()) > MAX_QUESTION_WORDS
        or len(clean.split()) > MAX_ANSWER_WORDS
        or leaks(question, clean)
        or FORBIDDEN.search(question)
    ):
        return None
    return {"article": article, "evidence": evidence, "answer": clean, "question": question}


def mlqa_items(archive: Path) -> tuple[list[dict], dict]:
    items, counts = [], {"mlqa_total": 0, "mlqa_history": 0}
    with zipfile.ZipFile(archive) as z:
        for name in sorted(n for n in z.namelist() if n.endswith("context-vi-question-vi.json")):
            for article in json.loads(z.read(name))["data"]:
                for paragraph in article["paragraphs"]:
                    counts["mlqa_total"] += len(paragraph["qas"])
                    if not is_history(paragraph["context"]):
                        continue
                    counts["mlqa_history"] += len(paragraph["qas"])
                    for qa in paragraph["qas"]:
                        answer = qa["answers"][0]
                        items.append(
                            to_item(article["title"], paragraph["context"], qa["question"], answer["text"], answer["answer_start"])
                        )
    return [i for i in items if i], counts


def xquad_items(file: Path) -> list[dict]:
    import pyarrow.parquet as pq

    rows = (r for r in pq.read_table(file).to_pylist() if is_history(r["context"]))
    items = (
        to_item(r["context"][:80], r["context"], r["question"], r["answers"]["text"][0], r["answers"]["answer_start"][0])
        for r in rows
    )
    return [i for i in items if i]


def vietnam_items(file: Path) -> list[dict]:
    """The file repeats a small set of events; keep each once. It has no reference questions for this task."""
    events = {}
    with file.open(encoding="utf-8") as lines:
        for line in lines:
            match = EVENT.match(json.loads(line)["messages"][-1]["content"])
            if match:
                events[match[1]] = match.groups()
    items = []
    for name, year, fact, meaning in events.values():
        evidence = f"{name} diễn ra năm {year}. {fact} {meaning}"
        items += [{"article": name, "evidence": evidence, "answer": a, "question": None} for a in (f"năm {year}", name)]
    return items


def to_row(items: list[dict], difficulty: str) -> dict:
    tasks = [question_task(str(i), x["answer"], x["evidence"], "VI") for i, x in enumerate(items)]
    target = {"items": [{"slot": str(i), "q": x["question"]} for i, x in enumerate(items)]}
    return {
        "messages": question_messages(tasks, difficulty),
        "completion": json.dumps(target, ensure_ascii=False),
        "items": items,
    }


def grouped(items: list[dict], rng: random.Random) -> list[dict]:
    items = rng.sample(items, len(items))
    levels = ("EASY", "MEDIUM", "HARD")
    return [to_row(items[i : i + GROUP], rng.choice(levels)) for i in range(0, len(items), GROUP)]


def singles(items: list[dict], rng: random.Random) -> list[dict]:
    return [to_row([item], rng.choice(("EASY", "MEDIUM", "HARD"))) for item in items]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mlqa", type=Path, required=True)
    parser.add_argument("--xquad", type=Path, required=True)
    parser.add_argument("--vietnam-history", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args(argv)
    rng = random.Random(SEED)

    items, stats = mlqa_items(args.mlqa)
    xquad, vietnam = xquad_items(args.xquad), vietnam_items(args.vietnam_history)
    test_evidence = {normalize(i["evidence"]) for i in xquad + vietnam}
    items = list({i["question"]: i for i in items if normalize(i["evidence"]) not in test_evidence}.values())

    # Split by article, so no validation paragraph comes from an article seen in training.
    articles = sorted({i["article"] for i in items})
    rng.shuffle(articles)
    held_out = set(articles[: len(articles) // 7])
    train = [i for i in items if i["article"] not in held_out]
    val = [i for i in items if i["article"] in held_out]

    rows = {
        "train": singles(train, rng) + grouped(train, rng),  # the backend sends both shapes
        "val": singles(val, rng) + grouped(val, rng),
        "test_xquad": grouped(xquad, rng),
        "test_vietnam": grouped(vietnam, rng),
    }
    stats |= {
        "seed": SEED,
        "questions": {"train": len(train), "val": len(val), "test_xquad": len(xquad), "test_vietnam": len(vietnam)},
        "prompts": {name: len(part) for name, part in rows.items()},
        "articles": {"train": len(articles) - len(held_out), "val": len(held_out)},
        "mlqa_sha256": sha256(args.mlqa),
        "xquad_sha256": sha256(args.xquad),
        "vietnam_history_sha256": sha256(args.vietnam_history),
    }
    args.out.mkdir(parents=True, exist_ok=True)
    for name, part in rows.items():
        with (args.out / f"{name}.jsonl").open("w", encoding="utf-8", newline="\n") as f:
            f.writelines(json.dumps(row, ensure_ascii=False) + "\n" for row in part)
    (args.out / "stats.json").write_text(json.dumps(stats, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps(stats, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
