from __future__ import annotations

from fastapi import APIRouter, HTTPException
from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert

from app.api.deps import CurrentUser, DbSession
from app.api.v1.routers.chat import owned_conversation
from app.api.v1.routers.flashcards import visible_deck
from app.api.v1.routers.quizzes import get_visible_quiz
from app.db.models import ContentReport, Flashcard, Message, Question, QuestionOption
from app.schemas.content_reports import ContentReportCreate

router = APIRouter(prefix="/content-reports", tags=["content-reports"])


def _reported_text(db: DbSession, user_id: int, content_type: str, content_id: int) -> str:
    """The content as it is now, kept with the report because the learner may delete the original."""
    row = db.get({"QUESTION": Question, "MESSAGE": Message, "FLASHCARD": Flashcard}[content_type], content_id)
    if row is None or (content_type == "MESSAGE" and row.role != "ASSISTANT"):
        raise HTTPException(404, "Content not found")
    if content_type == "MESSAGE":
        owned_conversation(db, user_id, row.conversation_id)
        return row.content
    if content_type == "FLASHCARD":
        visible_deck(db, user_id, row.deck_id)
        return f"{row.front_text}\n{row.back_text}"
    get_visible_quiz(db, user_id, row.quiz_id)
    options = db.scalars(
        select(QuestionOption).where(QuestionOption.question_id == row.id).order_by(QuestionOption.position)
    )
    return "\n".join([row.question_text, *(f"{'*' if o.is_correct else ' '} {o.option_text}" for o in options)])


@router.post("", status_code=201)
def create_report(payload: ContentReportCreate, db: DbSession, user: CurrentUser):
    text = _reported_text(db, user.id, payload.content_type, payload.content_id)
    stmt = insert(ContentReport).values(user_id=user.id, content=text, **payload.model_dump())
    db.execute(
        stmt.on_conflict_do_update(
            constraint="uq_content_reports_user_content",
            set_={"reason": stmt.excluded.reason, "content": stmt.excluded.content},
        )
    )
    db.commit()
    return {"ok": True}
