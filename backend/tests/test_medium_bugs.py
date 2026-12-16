from datetime import date, datetime, timedelta, timezone
from types import SimpleNamespace

import pytest
from fastapi import HTTPException

from app.schemas.study_plans import StudyPlanGenerateRequest
from app.services import quiz_service, study_plan_service
from app.services.gamification_service import live_streak
from app.services.rag_service import rank_without_accents

TODAY = date.today()


@pytest.mark.parametrize("days_ago, shown", [(0, 5), (1, 5), (2, 0), (10, 0)])
def test_streak_ends_after_a_missed_day(days_ago, shown):
    row = SimpleNamespace(last_study_date=TODAY - timedelta(days=days_ago), current_streak=5)
    assert live_streak(row) == shown


def test_streak_is_zero_before_the_first_study_day():
    assert live_streak(SimpleNamespace(last_study_date=None, current_streak=0)) == 0


def _submit(late_by: timedelta, monkeypatch):
    attempt = SimpleNamespace(
        user_id=1, quiz_id=1, status="IN_PROGRESS",
        started_at=datetime.now(timezone.utc) - timedelta(minutes=10) - late_by,
    )

    class Stop(Exception):
        pass

    def scalars(_):
        raise Stop  # the time check has been passed

    db = SimpleNamespace(refresh=lambda _: None, get=lambda *_: SimpleNamespace(duration_minutes=10), scalars=scalars)
    monkeypatch.setattr(quiz_service, "lock_user", lambda *_: None)
    try:
        quiz_service.submit_attempt(db, attempt, [])
    except Stop:
        return None
    except HTTPException as exc:
        return exc.status_code


def test_late_submission_is_refused_after_the_grace_period(monkeypatch):
    assert _submit(timedelta(seconds=60), monkeypatch) is None
    assert _submit(quiz_service.SUBMIT_GRACE + timedelta(seconds=5), monkeypatch) == 410


@pytest.mark.parametrize("exam", [TODAY - timedelta(days=1), TODAY + timedelta(days=731), date(9999, 12, 31)])
def test_plan_refuses_an_exam_in_the_past_or_too_far_ahead(monkeypatch, exam):
    monkeypatch.setattr(study_plan_service, "validate_owned_subject_id", lambda *_: None)
    payload = StudyPlanGenerateRequest(title="KH", start_date=TODAY - timedelta(days=9), exam_date=exam)
    with pytest.raises(HTTPException) as error:
        study_plan_service.generate_plan(None, 1, payload)
    assert error.value.status_code == 422


def test_question_without_accents_finds_the_right_chunk():
    chunks = [
        (1, 1, "Nhà nước phong kiến ra đời và phát triển."),
        (2, 1, "Nhà nước Văn Lang ra đời vào khoảng thế kỷ VII TCN."),
        (3, 1, "Kinh tế nông nghiệp lúa nước."),
        (4, 1, "The van lang state. "),
    ]
    found = rank_without_accents("nha nuoc van lang ra doi khi nao", chunks, 2)
    assert [c.id for c in found] == [2, 1]
    assert rank_without_accents("thu do", chunks, 2) == []
