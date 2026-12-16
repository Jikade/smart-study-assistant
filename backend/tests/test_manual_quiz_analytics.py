from types import SimpleNamespace

import pytest
from fastapi import HTTPException

from app.schemas.quizzes import QuizCreate
from app.services import quiz_service
from app.services.source_access import topic_chunk_id

OPTIONS = [{"option_key": k, "option_text": k, "is_correct": k == "A", "position": i} for i, k in enumerate("ABCD", 1)]


def _create(monkeypatch, **payload):
    added = []
    db = SimpleNamespace(add=added.append, flush=lambda: None, commit=lambda: None, refresh=lambda _: None, rollback=lambda: None)
    for name in ("validate_owned_subject_id", "validate_owned_active_chunk_ids"):
        monkeypatch.setattr(quiz_service, name, lambda *_, **__: None)
    monkeypatch.setattr(quiz_service, "validate_owned_document_ids", lambda *_, **__: [])
    monkeypatch.setattr(quiz_service, "topic_chunk_id", lambda *_: 77)
    questions = [{"question_text": "Q1", "options": OPTIONS}, {"question_text": "Q2", "options": OPTIONS, "source_chunk_id": 5}]
    quiz_service.create_quiz(db, 1, QuizCreate(subject_id=2, title="T", questions=questions, **payload))
    return [x.source_chunk_id for x in added if isinstance(x, quiz_service.Question)]


def test_chosen_topic_is_given_to_questions_without_a_source(monkeypatch):
    assert _create(monkeypatch, section_id=9) == [77, 5]
    assert _create(monkeypatch) == [None, 5]


def test_unknown_topic_is_refused():
    with pytest.raises(HTTPException) as error:
        topic_chunk_id(SimpleNamespace(scalar=lambda _: None), 1, 2, 9)
    assert error.value.status_code == 400
