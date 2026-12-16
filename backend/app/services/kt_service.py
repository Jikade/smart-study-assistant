from __future__ import annotations

from datetime import datetime, timezone
from functools import lru_cache
from pathlib import Path

from sqlalchemy import text
from sqlalchemy.orm import Session

from app.services.kt_model import MAX_HISTORY, Interaction, KTModel

MODEL_PATH = Path(__file__).resolve().parents[1] / "ml" / "kt_model.npz"
MIN_KT_ATTEMPTS = 2


@lru_cache
def get_kt_model() -> KTModel | None:
    """None until a trained model is exported; callers keep the rule-based mastery."""
    return KTModel(MODEL_PATH) if MODEL_PATH.exists() else None


def kt_confidence(attempts: int) -> str:
    if attempts < 5:
        return "LOW"
    return "MEDIUM" if attempts < 10 else "HIGH"


def predict_sections(db: Session, *, user_id: int, subject_id: int) -> dict[int, dict]:
    """KT prediction for each section with enough answered questions."""
    model = get_kt_model()
    if model is None:
        return {}
    rows = db.execute(
        text(
            """
            SELECT ua.id AS answer_id, dc.section_id, ua.is_correct, qa.submitted_at
            FROM user_answers ua
            JOIN quiz_attempts qa ON qa.id = ua.attempt_id
            JOIN questions q ON q.id = ua.question_id
            JOIN quizzes z ON z.id = q.quiz_id
            JOIN document_chunks dc ON dc.id = q.source_chunk_id
            WHERE qa.user_id = :user_id
              AND qa.status = 'SUBMITTED'
              AND z.subject_id = :subject_id
              AND ua.is_correct IS NOT NULL
              AND dc.section_id IS NOT NULL
            ORDER BY qa.submitted_at DESC, qa.id DESC, q.question_order DESC
            LIMIT :limit
            """
        ),
        {"user_id": user_id, "subject_id": subject_id, "limit": MAX_HISTORY},
    ).mappings().all()
    items = [
        Interaction(
            skill=int(row["section_id"]),
            correct=bool(row["is_correct"]),
            hours=row["submitted_at"].timestamp() / 3600,
            # One group per answer, as in EdNet where almost every bundle is a single question.
            # A whole quiz as one group is far outside the training data and gave nonsense.
            group=row["answer_id"],
        )
        for row in reversed(rows)
    ]
    attempts: dict[int, int] = {}
    for item in items:
        attempts[item.skill] = attempts.get(item.skill, 0) + 1
    probabilities = model.predict(items, attempts, datetime.now(timezone.utc).timestamp() / 3600)
    return {
        section_id: {
            "kt_probability": round(probabilities[section_id], 4),
            "kt_confidence": kt_confidence(count),
        }
        for section_id, count in attempts.items()
        if count >= MIN_KT_ATTEMPTS
    }
