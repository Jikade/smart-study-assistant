from datetime import datetime, timedelta, timezone
from types import SimpleNamespace

import pytest
from fastapi import HTTPException
from pydantic import ValidationError

from app.api.v1.routers import community, users
from app.api.v1.routers.users import ProfileUpdate
from app.schemas.auth import RegisterRequest
from app.schemas.quizzes import QuestionCreate
from app.schemas.subjects import SubjectCreate
from app.services import flashcard_service


def _question(texts="abcd", positions=(1, 2, 3, 4)):
    options = [
        {"option_key": k, "option_text": t, "is_correct": k == "A", "position": p}
        for k, t, p in zip("ABCD", texts, positions)
    ]
    return QuestionCreate(question_text="Q?", options=options)


def test_question_needs_different_options():
    _question()
    for bad in (dict(texts="aabc"), dict(positions=(1, 1, 2, 3)), dict(texts=["a", "b", "c", " "])):
        with pytest.raises(ValidationError):
            _question(**bad)


def test_blank_names_are_refused_and_others_trimmed():
    assert SubjectCreate(name="  Toán ").name == "Toán"
    with pytest.raises(ValidationError):
        SubjectCreate(name="   ")
    with pytest.raises(ValidationError):
        RegisterRequest(email="a@example.com", password="Test@12345", full_name="    ")


@pytest.mark.parametrize("change", [
    {"timezone": "Sao/Hoa"}, {"avatar_url": "javascript:alert(1)"}, {"full_name": None}, {"timezone": None},
])
def test_profile_refuses_meaningless_values(change):
    with pytest.raises(ValidationError):
        ProfileUpdate(**change)


def test_profile_accepts_real_values():
    ProfileUpdate(timezone="Asia/Ho_Chi_Minh", avatar_url=None)
    ProfileUpdate(avatar_url="https://example.com/a.png")


def test_flashcard_interval_stops_at_one_year(monkeypatch):
    progress = SimpleNamespace(interval_days=300, ease_factor=2.5, repetitions=6, lapse_count=0, review_count=6)
    db = SimpleNamespace(
        get=lambda *_: progress, scalar=lambda *_: None, add=lambda _: None,
        flush=lambda: None, commit=lambda: None, refresh=lambda _: None,
    )
    monkeypatch.setattr(flashcard_service, "lock_user", lambda *_: None)
    for name in ("add_xp", "evaluate_badges"):
        monkeypatch.setattr(flashcard_service, name, lambda *_: None)
    stat = SimpleNamespace(flashcards_reviewed=0)
    monkeypatch.setattr(flashcard_service, "get_or_create_daily_stat", lambda *_: stat)
    flashcard_service.review_flashcard(db, 1, SimpleNamespace(id=1), 3)
    assert progress.interval_days == flashcard_service.MAX_INTERVAL_DAYS
    assert progress.next_review_at <= datetime.now(timezone.utc) + timedelta(days=366)


def test_only_the_owner_can_remove_a_post():
    db = SimpleNamespace(get=lambda *_: SimpleNamespace(owner_id=2))
    with pytest.raises(HTTPException) as error:
        community.unpublish(5, db, SimpleNamespace(id=1))
    assert error.value.status_code == 404


def test_account_delete_checks_the_password_and_removes_files(monkeypatch, tmp_path):
    for base in ("uploads", "exports"):
        for owner in ("7", "8"):
            (tmp_path / base / owner).mkdir(parents=True)
            (tmp_path / base / owner / "f.txt").write_text("x")
    monkeypatch.setattr(users, "EXPORT_DIR", tmp_path / "exports")
    monkeypatch.setattr(users, "get_settings", lambda: SimpleNamespace(storage_dir=tmp_path / "uploads"))
    monkeypatch.setattr(users, "verify_password", lambda given, _: given == "right")
    deleted = []
    db = SimpleNamespace(delete=deleted.append, commit=lambda: None)
    user = SimpleNamespace(id=7, email="minor@example.com", password_hash="")
    request = SimpleNamespace(client=None)

    with pytest.raises(HTTPException) as error:
        users.delete_me(users.AccountDelete(password="wrong"), request, db, user)
    assert error.value.status_code == 403 and not deleted

    users.delete_me(users.AccountDelete(password="right"), request, db, user)
    assert deleted == [user]
    assert not (tmp_path / "uploads/7").exists() and not (tmp_path / "exports/7").exists()
    assert (tmp_path / "uploads/8/f.txt").exists() and (tmp_path / "exports/8/f.txt").exists()
