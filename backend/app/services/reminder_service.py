from __future__ import annotations

from datetime import date, datetime, timezone

from sqlalchemy import func, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session

from app.db.models import Flashcard, FlashcardDeck, FlashcardProgress, Notification, StudyPlan, StudyTask

EXAM_SOON_DAYS = 3


def reminder_text(tasks: int, minutes: int, cards: int, exams: list[tuple[str, int]]) -> str | None:
    """One sentence per thing to do today; None when there is nothing to say."""
    parts = []
    if tasks:
        parts.append(f"{tasks} nhiệm vụ trong kế hoạch, khoảng {minutes} phút.")
    if cards:
        parts.append(f"{cards} thẻ ghi nhớ cần ôn.")
    for title, days in exams:
        parts.append(f"{title}: " + ("hôm nay là ngày thi." if days == 0 else f"còn {days} ngày tới ngày thi."))
    return " ".join(parts) or None


def ensure_daily_reminder(db: Session, user_id: int) -> None:
    """Write today's reminder once."""
    # shortcut: made when the learner opens the app, add a scheduler when there is email or push to send
    today = date.today()
    if db.scalar(
        select(Notification.id).where(
            Notification.user_id == user_id,
            Notification.notification_type == "DAILY_REMINDER",
            Notification.payload["date"].astext == today.isoformat(),
        )
    ):
        return
    active = (StudyPlan.user_id == user_id, StudyPlan.status == "ACTIVE")
    tasks, minutes = db.execute(
        select(func.count(), func.coalesce(func.sum(StudyTask.estimated_minutes), 0))
        .join(StudyPlan, StudyPlan.id == StudyTask.plan_id)
        .where(*active, StudyTask.task_date == today, StudyTask.status.in_(("PENDING", "IN_PROGRESS")))
    ).one()
    cards = db.scalar(
        select(func.count())
        .select_from(Flashcard)
        .join(FlashcardDeck, FlashcardDeck.id == Flashcard.deck_id)
        .outerjoin(
            FlashcardProgress,
            (FlashcardProgress.flashcard_id == Flashcard.id) & (FlashcardProgress.user_id == user_id),
        )
        .where(
            FlashcardDeck.owner_id == user_id,
            FlashcardProgress.user_id.is_(None)
            | (FlashcardProgress.next_review_at <= datetime.now(timezone.utc)),
        )
    )
    exams = [
        (title, (exam - today).days)
        for title, exam in db.execute(
            select(StudyPlan.title, StudyPlan.exam_date).where(*active, StudyPlan.exam_date >= today).order_by(StudyPlan.exam_date)
        )
        if (exam - today).days <= EXAM_SOON_DAYS
    ]
    message = reminder_text(tasks, minutes, cards, exams)
    if message is None:
        return
    # The unique index settles two pages asking at the same moment.
    db.execute(
        insert(Notification)
        .values(
            user_id=user_id,
            notification_type="DAILY_REMINDER",
            title="Việc học hôm nay",
            message=message,
            payload={"date": today.isoformat()},
        )
        .on_conflict_do_nothing()
    )
    db.commit()
