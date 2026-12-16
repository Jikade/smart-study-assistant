"""Merge the trained adapter into the base model: Ollama no longer loads LoRA adapters on their own."""

from __future__ import annotations

import argparse

import torch
from peft import PeftModel
from transformers import AutoModelForCausalLM, AutoTokenizer

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model", required=True)
    parser.add_argument("--adapter", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()
    base = AutoModelForCausalLM.from_pretrained(args.model, dtype=torch.bfloat16, use_kernels=False)
    PeftModel.from_pretrained(base, args.adapter).merge_and_unload().save_pretrained(args.out)
    AutoTokenizer.from_pretrained(args.model).save_pretrained(args.out)
