"""QLoRA fine-tuning of a local model on the question-writing prompts built by prepare.py."""

from __future__ import annotations

import argparse
import json
import math
import time
from pathlib import Path

import torch
from peft import LoraConfig, get_peft_model
from transformers import (
    AutoModelForCausalLM,
    AutoTokenizer,
    BitsAndBytesConfig,
    DataCollatorForSeq2Seq,
    Trainer,
    TrainingArguments,
)


def read_rows(path: Path) -> list[dict]:
    return [json.loads(line) for line in path.read_text(encoding="utf-8").splitlines()]


def prompt_text(tokenizer, messages: list[dict]) -> str:
    # The backend calls the model with thinking off.
    return tokenizer.apply_chat_template(messages, tokenize=False, add_generation_prompt=True, enable_thinking=False)


def encode(tokenizer, row: dict) -> dict:
    """The loss covers only the completion."""
    prompt = tokenizer(prompt_text(tokenizer, row["messages"]), add_special_tokens=False)["input_ids"]
    completion = tokenizer(row["completion"] + tokenizer.eos_token, add_special_tokens=False)["input_ids"]
    ids = prompt + completion
    return {"input_ids": ids, "attention_mask": [1] * len(ids), "labels": [-100] * len(prompt) + completion}


def load_4bit(model_path: str):
    return AutoModelForCausalLM.from_pretrained(
        model_path,
        device_map={"": 0},
        dtype=torch.bfloat16,
        use_kernels=False,  # the default downloads compiled code from the Hugging Face Hub
        quantization_config=BitsAndBytesConfig(
            load_in_4bit=True,
            bnb_4bit_quant_type="nf4",
            bnb_4bit_use_double_quant=True,
            bnb_4bit_compute_dtype=torch.bfloat16,
        ),
    )


class CompletionTrainer(Trainer):
    """Skips the vocabulary scores of the long prompt, which would not fit in 8 GB. Needs a batch size of 1."""

    def compute_loss(self, model, inputs, return_outputs=False, num_items_in_batch=None):
        labels = inputs.pop("labels")[0]
        target = labels[labels != -100]
        outputs = model(**inputs, logits_to_keep=len(target) + 1)
        logits = outputs.logits[0, :-1].float()
        loss = torch.nn.functional.cross_entropy(logits, target, reduction="sum") / (num_items_in_batch or len(target))
        return (loss, outputs) if return_outputs else loss


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model", required=True)
    parser.add_argument("--data", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--epochs", type=float, default=4)
    parser.add_argument("--learning-rate", type=float, default=1e-4)
    parser.add_argument("--max-steps", type=int, default=-1, help="stop early, to check that a run fits in memory")
    args = parser.parse_args(argv)

    tokenizer = AutoTokenizer.from_pretrained(args.model)
    train, val = ([encode(tokenizer, row) for row in read_rows(args.data / f"{name}.jsonl")] for name in ("train", "val"))
    print("longest example:", max(len(row["input_ids"]) for row in train + val), "tokens")

    lora = LoraConfig(r=16, lora_alpha=32, lora_dropout=0.05, target_modules="all-linear", task_type="CAUSAL_LM")
    # Not prepare_model_for_kbit_training: it turns the embeddings into 32-bit, which costs 0.6 GB of an 8 GB GPU.
    base = load_4bit(args.model)
    base.enable_input_require_grads()
    model = get_peft_model(base, lora)
    model.print_trainable_parameters()

    trainer = CompletionTrainer(
        model=model,
        args=TrainingArguments(
            output_dir=str(args.out / "checkpoints"),
            num_train_epochs=args.epochs,
            max_steps=args.max_steps,
            learning_rate=args.learning_rate,
            per_device_train_batch_size=1,
            per_device_eval_batch_size=1,
            gradient_accumulation_steps=8,
            gradient_checkpointing=True,
            warmup_steps=10,
            lr_scheduler_type="cosine",
            bf16=True,
            logging_steps=10,
            torch_empty_cache_steps=10,
            eval_strategy="epoch",
            save_strategy="epoch",
            save_total_limit=1,
            load_best_model_at_end=True,
            metric_for_best_model="eval_loss",
            greater_is_better=False,
            seed=42,
            report_to="none",
        ),
        train_dataset=train,
        eval_dataset=val,
        data_collator=DataCollatorForSeq2Seq(tokenizer),
    )
    started = time.time()
    before = trainer.evaluate()["eval_loss"]
    torch.cuda.empty_cache()
    trainer.train()
    trainer.save_model(str(args.out / "adapter"))
    tokenizer.save_pretrained(str(args.out / "adapter"))
    report = {
        "base_model": Path(args.model).name,
        "config": {"lora_r": 16, "lora_alpha": 32, "learning_rate": args.learning_rate, "epochs": args.epochs, "seed": 42},
        "val_loss_before": before,
        "best_val_loss": trainer.state.best_metric,
        "minutes": round((time.time() - started) / 60, 1),
        "peak_gpu_gb": round(torch.cuda.max_memory_allocated() / 1e9, 2),
        "log": [entry for entry in trainer.state.log_history if math.isfinite(entry.get("loss", 0))],
        "data": json.loads((args.data / "stats.json").read_text(encoding="utf-8")),
    }
    (args.out / "training.json").write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print({k: v for k, v in report.items() if k not in ("log", "data")})


if __name__ == "__main__":
    main()
