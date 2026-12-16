"""Score a model on the held-out history prompts with the rules the backend's prompt states.

`answer_found` is a round trip: the untouched base model reads the source, answers the generated question, and
its answer is compared with the intended one. The same local judge scores every model.
"""

from __future__ import annotations

import argparse
import json
from collections import Counter
from pathlib import Path
from urllib.request import Request, urlopen

from prepare import MAX_QUESTION_WORDS, leaks, normalize


def parse_questions(text: str, count: int) -> tuple[bool, list[str]]:
    """(reply has exactly the required slots, one question per slot or "")."""
    try:
        items = json.loads(text)["items"]
        by_slot = {str(i["slot"]): str(i["q"]).strip() for i in items}
    except (ValueError, KeyError, TypeError):
        return False, [""] * count
    slots = [str(i) for i in range(count)]
    return len(items) == count and sorted(by_slot) == sorted(slots), [by_slot.get(s, "") for s in slots]


def overlap_f1(a: str, b: str) -> float:
    a_words, b_words = normalize(a).split(), normalize(b).split()
    common = sum((Counter(a_words) & Counter(b_words)).values())
    return 2 * common / (len(a_words) + len(b_words)) if common else 0.0


def score(question: str, item: dict, judged_answer: str) -> dict:
    valid = bool(question) and len(question.split()) <= MAX_QUESTION_WORDS and not leaks(question, item["answer"])
    return {
        "present": bool(question),
        "short_enough": bool(question) and len(question.split()) <= MAX_QUESTION_WORDS,
        "no_leak": bool(question) and not leaks(question, item["answer"]),
        "answer_found": bool(question) and overlap_f1(judged_answer, item["answer"]) >= 0.5,
        "usable": valid and overlap_f1(judged_answer, item["answer"]) >= 0.5,
    }


def generate(model, tokenizer, prompts: list[str], max_new_tokens: int, batch: int = 4) -> list[str]:
    import torch

    tokenizer.padding_side = "left"
    replies = []
    for i in range(0, len(prompts), batch):
        inputs = tokenizer(prompts[i : i + batch], return_tensors="pt", padding=True, add_special_tokens=False).to(model.device)
        with torch.inference_mode():
            out = model.generate(**inputs, max_new_tokens=max_new_tokens, do_sample=False, temperature=None, top_p=None, top_k=None)
        replies += tokenizer.batch_decode(out[:, inputs["input_ids"].shape[1] :], skip_special_tokens=True)
    return replies


def ask_ollama(url: str, model: str, rows: list[dict]) -> list[str]:
    """The same request the backend makes."""
    replies = []
    for row in rows:
        payload = {
            "model": model, "messages": row["messages"], "stream": False, "think": False, "format": "json",
            "options": {"temperature": 0.0, "num_predict": min(500, 100 + 70 * len(row["items"]))},
        }
        request = Request(f"{url}/api/chat", json.dumps(payload).encode(), {"Content-Type": "application/json"})
        with urlopen(request, timeout=600) as response:
            replies.append(json.load(response)["message"]["content"])
    return replies


def main(argv: list[str] | None = None) -> None:
    from peft import PeftModel
    from transformers import AutoTokenizer

    from train import load_4bit, prompt_text, read_rows

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model", required=True)
    parser.add_argument("--adapter", type=Path, required=True)
    parser.add_argument("--data", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--ollama-model", action="append", default=[], help="also score a model served by Ollama")
    parser.add_argument("--ollama-url", default="http://localhost:11434")
    args = parser.parse_args(argv)

    splits = {split: read_rows(args.data / f"{split}.jsonl") for split in ("test_xquad", "test_vietnam")}
    # Before loading the judge: both do not fit on an 8 GB GPU.
    served = {
        split: {name: ask_ollama(args.ollama_url, name, rows) for name in args.ollama_model}
        for split, rows in splits.items()
    }
    for name in args.ollama_model:
        unload = Request(f"{args.ollama_url}/api/generate", json.dumps({"model": name, "keep_alive": 0}).encode())
        urlopen(unload, timeout=60).close()

    tokenizer = AutoTokenizer.from_pretrained(args.model)
    model = PeftModel.from_pretrained(load_4bit(args.model), str(args.adapter)).eval()
    report = {}
    for split, rows in splits.items():
        prompts = [prompt_text(tokenizer, row["messages"]) for row in rows]
        tuned = generate(model, tokenizer, prompts, 310)
        with model.disable_adapter():
            replies = {"base": generate(model, tokenizer, prompts, 310), "fine_tuned": tuned, **served[split]}
            report[split] = {}
            for name, texts in replies.items():
                parsed = [parse_questions(text, len(row["items"])) for text, row in zip(texts, rows)]
                pairs = [(q, item) for (_, qs), row in zip(parsed, rows) for q, item in zip(qs, row["items"])]
                answers = generate(
                    model, tokenizer,
                    [prompt_text(tokenizer, [{"role": "user", "content": (
                        "Trả lời câu hỏi bằng cụm từ ngắn nhất lấy từ đoạn văn. Chỉ ghi đáp án.\n\n"
                        f"Đoạn văn: {item['evidence']}\n\nCâu hỏi: {q}"
                    )}]) for q, item in pairs],
                    40, batch=8,
                )
                scores = [score(q, item, a) for (q, item), a in zip(pairs, answers)]
                report[split][name] = {
                    "questions": len(pairs),
                    "exact_slots": sum(ok for ok, _ in parsed) / len(rows),
                    **{k: sum(s[k] for s in scores) / len(scores) for k in scores[0]},
                    "samples": [
                        {"answer": item["answer"], "evidence": item["evidence"], "question": q, "reference": item["question"],
                         "judged_answer": a, **s}
                        for (q, item), a, s in zip(pairs, answers, scores)
                    ],
                }
                print(split, name, {k: v if isinstance(v, int) else round(v, 3) for k, v in report[split][name].items() if k != "samples"}, flush=True)
    args.out.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
