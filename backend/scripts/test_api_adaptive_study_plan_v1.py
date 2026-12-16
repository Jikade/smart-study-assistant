"""Plan -> quiz -> knowledge tracing -> replanning, against a real PostgreSQL database.

The model here has random weights: this checks the wiring, not prediction quality.
"""

from __future__ import annotations

import tempfile
from collections import defaultdict
from datetime import date, timedelta
from pathlib import Path
from unittest.mock import patch
from uuid import uuid4

import numpy as np
from fastapi.testclient import TestClient
from sqlalchemy import select

from app.db.models import Document, DocumentChunk, DocumentSection, User
from app.db.session import SessionLocal
from app.main import app
from app.services import kt_service
from app.services.kt_model import FEATURE_NAMES

client = TestClient(app, client=("127.0.0.1", 50111))
EMAIL = f"adaptive-{uuid4().hex[:10]}@example.com"
TODAY = date.today()


def call(method: str, path: str, expected: int = 200, **kwargs):
    response = client.request(method, f"/api/v1{path}", **kwargs)
    assert response.status_code == expected, f"{method} {path}: {response.status_code} {response.text[:800]}"
    return response.json()


def write_random_model(path: Path) -> None:
    rng, hidden, features = np.random.default_rng(0), 4, len(FEATURE_NAMES)
    shapes = {
        "gru.weight_ih_l0": (3 * hidden, features + 1), "gru.weight_hh_l0": (3 * hidden, hidden),
        "gru.bias_ih_l0": (3 * hidden,), "gru.bias_hh_l0": (3 * hidden,),
        "head.0.weight": (hidden, hidden + features), "head.0.bias": (hidden,),
        "head.2.weight": (1, hidden), "head.2.bias": (1,),
    }
    np.savez(path, feature_names=np.array(FEATURE_NAMES),
             **{name: rng.normal(size=shape).astype(np.float32) for name, shape in shapes.items()})


def seed_document(user_id: int, subject_id: int, sections: int) -> tuple[int, list[int], list[int]]:
    with SessionLocal() as db:
        doc = Document(owner_id=user_id, subject_id=subject_id, original_name="csdl.txt", status="READY")
        db.add(doc)
        db.flush()
        section_ids, chunk_ids = [], []
        for index in range(sections):
            section = DocumentSection(document_id=doc.id, title=f"Chương {index + 1}", section_order=index)
            db.add(section)
            db.flush()
            content = f"Nội dung chương {index + 1} " * 20
            chunk = DocumentChunk(document_id=doc.id, section_id=section.id, chunk_index=index, content=content)
            db.add(chunk)
            db.flush()
            section_ids.append(section.id)
            chunk_ids.append(chunk.id)
        db.commit()
        return doc.id, section_ids, chunk_ids


def assert_within_budget(plan: dict) -> None:
    minutes = defaultdict(int)
    for task in plan["tasks"]:
        if task["status"] != "SKIPPED":
            minutes[task["task_date"]] += task["estimated_minutes"]
    assert all(total <= plan["daily_minutes"] for total in minutes.values()), dict(minutes)


def study_tasks(plan: dict, status: str = "PENDING") -> list[dict]:
    return [t for t in plan["tasks"] if t["task_type"] == "STUDY" and t["status"] == status]


def main() -> None:
    try:
        token = call("POST", "/auth/register", 201, json={
            "email": EMAIL, "password": "Password123!", "full_name": "Adaptive Test"})["access_token"]
        client.headers["Authorization"] = f"Bearer {token}"
        user_id = call("GET", "/auth/me")["id"]
        subject_id = call("POST", "/subjects", 201, json={"name": "CSDL", "color_hex": "#557799"})["id"]
        doc_id, sections, chunks = seed_document(user_id, subject_id, 10)

        def make_plan(days: int, minutes: int) -> dict:
            created = call("POST", "/study-plans/generate", 201, json={
                "subject_id": subject_id, "title": "Ôn thi", "start_date": TODAY.isoformat(),
                "exam_date": (TODAY + timedelta(days=days)).isoformat(), "daily_minutes": minutes})
            return call("GET", f"/study-plans/{created['id']}")

        plan = make_plan(5, 60)
        assert_within_budget(plan)
        assert [t["title"] for t in study_tasks(plan)] == [f"Học: Chương {i}" for i in range(1, 11)]
        print("New learner keeps document order within budget: PASS")

        tight = make_plan(1, 30)
        assert_within_budget(tight)
        assert len(study_tasks(tight)) == 2 and "8 mục" in tight["generation_notes"]
        print("Too little time drops topics and says so: PASS")
        assert_within_budget(make_plan(0, 10))

        first = study_tasks(plan)[0]
        call("PATCH", f"/study-plans/tasks/{first['id']}", json={"status": "COMPLETED"})

        # Chapter 9 is always wrong, chapter 2 always right.
        def question(chunk_id: int, number: int) -> dict:
            return {"question_text": f"Câu hỏi số {number} là gì?", "difficulty": "MEDIUM", "points": 1,
                    "source_chunk_id": chunk_id,
                    "options": [{"option_key": k, "option_text": f"Phương án {k}{number}", "is_correct": k == "A",
                                 "position": i} for i, k in enumerate("ABCD", 1)]}

        quiz = call("POST", "/quizzes", 201, json={
            "subject_id": subject_id, "title": "Đầu vào", "difficulty": "MEDIUM", "visibility": "PRIVATE",
            "document_ids": [doc_id],
            "questions": [question(chunks[8], 1), question(chunks[8], 2), question(chunks[8], 3),
                          question(chunks[1], 4), question(chunks[1], 5), question(chunks[1], 6)]})
        detail = call("GET", f"/quizzes/{quiz['id']}")["questions"]

        def submit() -> dict:
            attempt = call("POST", f"/quizzes/{quiz['id']}/attempts", 201)["attempt_id"]
            return call("POST", f"/quizzes/attempts/{attempt}/submit", json={"answers": [
                {"question_id": q["id"],
                 "selected_option_id": next(o["id"] for o in q["options"] if o["is_correct"] == (i >= 3))}
                for i, q in enumerate(detail)]})

        assert submit()["status"] == "SUBMITTED"
        after = call("GET", f"/study-plans/{plan['id']}")
        assert_within_budget(after)
        pending = study_tasks(after)
        assert pending[0]["title"] == "Học: Chương 9", [t["title"] for t in pending]
        assert pending[-1]["title"] == "Học: Chương 2"
        assert "chuyển từ" in pending[0]["description"] and "sai 3/3" in pending[0]["description"]
        done = next(t for t in after["tasks"] if t["id"] == first["id"])
        assert (done["status"], done["task_date"]) == ("COMPLETED", first["task_date"])
        print("Failed topic moves first, finished task stays put: PASS")

        def topics() -> dict[int, dict]:
            found = call("GET", f"/analytics/subjects/{subject_id}/topic-mastery")["topics"]
            return {t["section_id"]: t for t in found}

        kt_service.get_kt_model.cache_clear()
        with patch.object(kt_service, "MODEL_PATH", Path("missing-model.npz")):
            assert all(t["kt_probability"] is None for t in topics().values())
        with tempfile.TemporaryDirectory() as folder:
            write_random_model(Path(folder) / "kt.npz")
            kt_service.get_kt_model.cache_clear()
            with patch.object(kt_service, "MODEL_PATH", Path(folder) / "kt.npz"):
                seen = topics()
                assert 0 < seen[sections[8]]["kt_probability"] < 1
                assert seen[sections[8]]["kt_confidence"] == "LOW"
                assert seen[sections[0]]["kt_probability"] is None
                recommended = call("GET", f"/analytics/subjects/{subject_id}/practice-recommendations")
                assert any(r["kt_probability"] is not None for r in recommended["recommendations"])
                submit()
                replanned = call("GET", f"/study-plans/{plan['id']}")
                assert any("dự đoán trả lời đúng" in t["description"] for t in study_tasks(replanned))
                assert_within_budget(replanned)
            kt_service.get_kt_model.cache_clear()
        print("Trained model is used when present, ignored when absent: PASS")

        with patch("app.services.quiz_service.replan_after_quiz", side_effect=RuntimeError("boom")):
            assert submit()["status"] == "SUBMITTED"
        print("A planning failure does not lose the attempt: PASS")
    finally:
        with SessionLocal() as db:
            user = db.scalar(select(User).where(User.email == EMAIL))
            if user is not None:
                db.delete(user)
                db.commit()


if __name__ == "__main__":
    main()
