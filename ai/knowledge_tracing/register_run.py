"""Save a training run (dataset, model, test metrics, loss curves) to the app's PostgreSQL database.

With --install the model is also copied into the backend and marked as the one being served.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
from datetime import datetime, timezone
from pathlib import Path

import psycopg
from psycopg.types.json import Jsonb

BACKEND = Path(__file__).resolve().parents[2] / "backend"
INSTALLED_MODEL = BACKEND / "app" / "ml" / "kt_model.npz"
DATASET = {
    "name": "EdNet KT1",
    "source_url": "https://github.com/riiid/ednet",
    "license": "CC BY-NC 4.0",
}


def database_url() -> str:
    """DATABASE_URL from the environment, else from backend/.env, in libpq form."""
    url = os.environ.get("DATABASE_URL")
    env_file = BACKEND / ".env"
    if not url and env_file.exists():
        for line in env_file.read_text(encoding="utf-8-sig").splitlines():
            key, _, value = line.partition("=")
            if key.strip() == "DATABASE_URL":
                url = value.strip().strip("\"'")
    if not url:
        raise SystemExit("Set DATABASE_URL or create backend/.env first")
    return url.replace("postgresql+psycopg://", "postgresql://", 1)


def register(conn: psycopg.Connection, run: Path, install: bool) -> int:
    report = json.loads((run / "report.json").read_text(encoding="utf-8"))
    model_file = run / "kt_model.npz"
    file_sha256 = hashlib.sha256(model_file.read_bytes()).hexdigest()
    stats = report["data"]
    with conn.transaction():
        dataset_id = conn.execute(
            """
            INSERT INTO ai_dataset_versions (name, source_url, license, checksum, stats)
            VALUES (%(name)s, %(source_url)s, %(license)s, %(checksum)s, %(stats)s)
            ON CONFLICT (checksum) DO UPDATE SET stats = EXCLUDED.stats
            RETURNING id
            """,
            {**DATASET, "checksum": f"{stats['kt1_sha256']}:{stats['contents_sha256']}:seed{stats['seed']}",
             "stats": Jsonb(stats)},
        ).fetchone()[0]
        model_id = conn.execute(
            """
            INSERT INTO ai_model_versions (dataset_version_id, name, algorithm, file_sha256, file_path, config)
            VALUES (%s, %s, 'skill-agnostic GRU DKT', %s, %s, %s)
            ON CONFLICT (file_sha256) DO UPDATE SET file_path = EXCLUDED.file_path
            RETURNING id
            """,
            (dataset_id, run.name, file_sha256, str(model_file), Jsonb(report["config"])),
        ).fetchone()[0]
        # Re-registering a run replaces its numbers instead of duplicating them.
        conn.execute("DELETE FROM ai_model_evaluations WHERE model_version_id = %s", (model_id,))
        conn.execute("DELETE FROM ai_training_epochs WHERE model_version_id = %s", (model_id,))
        seeds = report["config"]["seeds"]
        with conn.cursor() as cur:
            cur.executemany(
                """
                INSERT INTO ai_model_evaluations
                    (model_version_id, split, subset, compared_model, seed, auc, accuracy, f1, log_loss, ece)
                VALUES (%s, 'test', %s, %s, %s, %s, %s, %s, %s, %s)
                """,
                [
                    (model_id, subset, name, seeds[i] if len(runs) > 1 else None,
                     *(result[subset][k] for k in ("auc", "accuracy", "f1", "log_loss", "ece")))
                    for name, runs in report["test"].items()
                    for i, result in enumerate(runs)
                    for subset in ("all", "warm")
                ],
            )
            cur.executemany(
                """
                INSERT INTO ai_training_epochs
                    (model_version_id, seed, epoch, train_log_loss, val_log_loss, val_auc)
                VALUES (%(model)s, %(seed)s, %(epoch)s, %(train_log_loss)s, %(val_log_loss)s, %(val_auc)s)
                """,
                [{"model": model_id, **row} for row in report["log"]],
            )
        if install:
            conn.execute("UPDATE ai_model_versions SET is_active = FALSE WHERE is_active AND kind = 'knowledge_tracing'")
            conn.execute(
                "UPDATE ai_model_versions SET is_active = TRUE, installed_at = %s WHERE id = %s",
                (datetime.now(timezone.utc), model_id),
            )
            # Copy before the commit: a failed copy rolls back the "active" flag too.
            INSTALLED_MODEL.parent.mkdir(exist_ok=True)
            shutil.copyfile(model_file, INSTALLED_MODEL)
    return model_id


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--run", type=Path, required=True, help="folder written by train.py")
    parser.add_argument("--install", action="store_true", help="also serve this model in the backend")
    args = parser.parse_args(argv)
    with psycopg.connect(database_url()) as conn:
        model_id = register(conn, args.run, args.install)
    print(f"Saved model version {model_id}" + (f", installed at {INSTALLED_MODEL}" if args.install else ""))


if __name__ == "__main__":
    main()
