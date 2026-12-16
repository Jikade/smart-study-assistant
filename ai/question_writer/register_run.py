"""Save a fine-tuning run (dataset, adapter, training curve, test scores) to the app's PostgreSQL database."""

from __future__ import annotations

import argparse
import hashlib
import json
import sys
from pathlib import Path

import psycopg
from psycopg.types.json import Jsonb

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "knowledge_tracing"))
from register_run import database_url  # noqa: E402

KIND = "question_writer"


def register(conn: psycopg.Connection, run: Path, active: bool) -> int:
    training = json.loads((run / "training.json").read_text(encoding="utf-8"))
    tests = json.loads((run / "evaluation.json").read_text(encoding="utf-8"))
    adapter = run / "adapter" / "adapter_model.safetensors"
    scores = {
        split: {name: {k: v for k, v in result.items() if k != "samples"} for name, result in models.items()}
        for split, models in tests.items()
    }
    stats = training.pop("data")
    with conn.transaction():
        dataset_id = conn.execute(
            """
            INSERT INTO ai_dataset_versions (name, source_url, license, checksum, stats)
            VALUES ('History question writing (MLQA, XQuAD, Vietnam-History)',
                    'https://github.com/facebookresearch/MLQA', 'CC BY-SA 3.0', %s, %s)
            ON CONFLICT (checksum) DO UPDATE SET stats = EXCLUDED.stats
            RETURNING id
            """,
            (hashlib.sha256(json.dumps(stats, sort_keys=True).encode()).hexdigest(), Jsonb(stats)),
        ).fetchone()[0]
        if active:
            conn.execute("UPDATE ai_model_versions SET is_active = FALSE WHERE is_active AND kind = %s", (KIND,))
        return conn.execute(
            """
            INSERT INTO ai_model_versions
                (dataset_version_id, name, algorithm, file_sha256, file_path, config, metrics, kind, is_active, installed_at)
            VALUES (%s, %s, 'QLoRA', %s, %s, %s, %s, %s, %s, CASE WHEN %s THEN CURRENT_TIMESTAMP END)
            ON CONFLICT (file_sha256) DO UPDATE SET
                metrics = EXCLUDED.metrics, is_active = EXCLUDED.is_active, installed_at = EXCLUDED.installed_at
            RETURNING id
            """,
            (dataset_id, f"{training['base_model']}-{run.name}", hashlib.sha256(adapter.read_bytes()).hexdigest(),
             str(adapter), Jsonb(training.pop("config")), Jsonb({"training": training, "test": scores}), KIND, active, active),
        ).fetchone()[0]


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--run", type=Path, required=True, help="folder written by train.py and evaluate.py")
    parser.add_argument("--active", action="store_true", help="mark this model as the one the backend uses")
    args = parser.parse_args(argv)
    with psycopg.connect(database_url()) as conn:
        print("Saved model version", register(conn, args.run, args.active))


if __name__ == "__main__":
    main()
