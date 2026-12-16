from __future__ import annotations

import secrets

from fastapi import (
    APIRouter,
    HTTPException,
)
from sqlalchemy import select

from app.api.deps import (
    CurrentUser,
    DbSession,
)
from app.db.models import (
    Question,
    QuestionOption,
    Quiz,
    QuizAttempt,
    UserAnswer,
)
from app.schemas.common import MessageResponse
from app.schemas.quizzes import (
    AttemptOut,
    AttemptSubmit,
    QuizCreate,
    QuizGenerateRequest,
    QuizOut,
    QuizV5GenerateRequest,
    QuizV5PreviewOut,
    QuizV5PreviewRequest,
)
from app.services.quiz_v5.db_adapter import (
    load_document_chunks as load_v5_document_chunks,
)
from app.services.quiz_v5.engine import (
    run_quiz_v5_engine,
)
from app.services.quiz_v5.persistence import (
    persist_quiz_v5,
)
from app.services.source_access import (
    validate_owned_document_ids,
    validate_owned_subject_id,
)
from app.services.quiz_service import (
    create_quiz,
    generate_quiz,
    generate_weak_topic_quiz,
    generate_adaptive_quiz,
    generate_due_quiz,
    publish_quiz,
    start_attempt,
    submit_attempt,
)

router = APIRouter(
    prefix="/quizzes",
    tags=["quizzes"],
)


# =========================================================
# HELPERS
# =========================================================


def get_visible_quiz(
    db: DbSession,
    user_id: int,
    quiz_id: int,
) -> Quiz:

    row = db.get(
        Quiz,
        quiz_id,
    )

    if row is None:
        raise HTTPException(
            status_code=404,
            detail="Quiz not found",
        )

    if row.owner_id != user_id and not (
        row.status == "PUBLISHED"
        and row.visibility
        in {
            "PUBLIC",
            "UNLISTED",
        }
    ):
        raise HTTPException(
            status_code=404,
            detail="Quiz not found",
        )

    return row


def _previous_subject_question_stems(
    db: DbSession,
    *,
    owner_id: int,
    subject_id: int | None,
) -> set[str]:
    if subject_id is None:
        return set()

    rows = db.scalars(
        select(Question.question_text)
        .join(
            Quiz,
            Quiz.id == Question.quiz_id,
        )
        .where(
            Quiz.owner_id == owner_id,
            Quiz.subject_id == subject_id,
        )
    ).all()
    return {
        str(stem)
        for stem in rows
        if stem
    }


# =========================================================
# LIST QUIZZES
# =========================================================


@router.get(
    "",
    response_model=list[QuizOut],
)
def list_quizzes(
    db: DbSession,
    user: CurrentUser,
    subject_id: int | None = None,
    limit: int = 50,
):
    stmt = select(Quiz).where(Quiz.owner_id == user.id)

    if subject_id is not None:
        stmt = stmt.where(Quiz.subject_id == subject_id)

    return list(db.scalars(stmt.order_by(Quiz.created_at.desc()).limit(limit)).all())


# =========================================================
# CREATE MANUAL QUIZ
# =========================================================


@router.post(
    "",
    response_model=QuizOut,
    status_code=201,
)
def create(
    payload: QuizCreate,
    db: DbSession,
    user: CurrentUser,
):
    return create_quiz(
        db,
        user.id,
        payload,
    )


# =========================================================
# GENERATE NORMAL AI QUIZ
# =========================================================


@router.post(
    "/generate",
    response_model=QuizOut,
    status_code=201,
)
def generate(
    payload: QuizGenerateRequest,
    db: DbSession,
    user: CurrentUser,
):
    return generate_quiz(
        db,
        user.id,
        payload,
    )


# =========================================================
# GENERATE AI QUIZ FROM WEAK TOPICS
# =========================================================
#
# IMPORTANT:
# Keep this route BEFORE /{quiz_id}
#
# Otherwise FastAPI may try to interpret
# "generate-weak-topic" as quiz_id.
# =========================================================


@router.post(
    "/generate-weak-topic",
    response_model=QuizOut,
    status_code=201,
)
def generate_from_weak_topics(
    payload: QuizGenerateRequest,
    db: DbSession,
    user: CurrentUser,
):
    return generate_weak_topic_quiz(
        db=db,
        owner_id=user.id,
        payload=payload,
    )


@router.post(
    "/generate-adaptive",
    response_model=QuizOut,
    status_code=201,
)
def generate_adaptive(
    payload: QuizGenerateRequest,
    db: DbSession,
    user: CurrentUser,
):
    return generate_adaptive_quiz(
        db=db,
        owner_id=user.id,
        payload=payload,
    )


@router.post(
    "/generate-due",
    response_model=QuizOut,
    status_code=201,
)
def generate_due(
    payload: QuizGenerateRequest,
    db: DbSession,
    user: CurrentUser,
):
    return generate_due_quiz(
        db=db,
        owner_id=user.id,
        payload=payload,
    )




# =========================================================
# QUIZ V5 FRESH RANDOMIZED SELECTION AND PERSISTENCE
# =========================================================
#
# Separate production route.
# Existing /generate V4 remains untouched.
# Persist only exact validated V5 results.
# =========================================================


@router.post(
    "/generate-v5",
    response_model=QuizOut,
    status_code=201,
)
def generate_v5(
    payload: QuizV5GenerateRequest,
    db: DbSession,
    user: CurrentUser,
):
    validate_owned_subject_id(
        db,
        user.id,
        payload.subject_id,
    )

    document_ids = validate_owned_document_ids(
        db,
        user.id,
        payload.document_ids,
        subject_id=payload.subject_id,
    )

    try:
        chunks = load_v5_document_chunks(
            db,
            document_ids=document_ids,
            owner_id=user.id,
        )
    except ValueError as exc:
        raise HTTPException(
            status_code=409,
            detail=str(exc),
        ) from exc

    result = run_quiz_v5_engine(
        chunks,
        target=payload.question_count,
        subject_family=payload.subject_family,
        max_per_section=payload.max_per_section,
        previous_question_stems=(
            _previous_subject_question_stems(
                db,
                owner_id=user.id,
                subject_id=payload.subject_id,
            )
        ),
        random_seed=secrets.randbits(64),
    )

    if not result.exact:
        raise HTTPException(
            status_code=422,
            detail={
                "code": (
                    "QUIZ_V5_INSUFFICIENT_VALIDATED_QUESTIONS"
                ),
                "requested": result.requested,
                "generated": len(
                    result.questions
                ),
                "engine_version": result.version,
                "rejected_blueprint_ids": list(
                    result.diagnostics.rejected_blueprint_ids
                ),
            },
        )

    try:
        return persist_quiz_v5(
            db,
            owner_id=user.id,
            request=payload,
            document_ids=document_ids,
            result=result,
        )
    except ValueError as exc:
        raise HTTPException(
            status_code=422,
            detail=str(exc),
        ) from exc


# =========================================================
# QUIZ V5 READ-ONLY PREVIEW
# =========================================================
#
# This route intentionally does NOT persist Quiz/Question rows.
# It is a production-facing integration gate for the deterministic
# V5 engine while the existing /generate V4 path remains untouched.
# Keep this static route before /{quiz_id}.
# =========================================================


@router.post(
    "/generate-v5-preview",
    response_model=QuizV5PreviewOut,
)
def generate_v5_preview(
    payload: QuizV5PreviewRequest,
    db: DbSession,
    user: CurrentUser,
):
    validate_owned_subject_id(
        db,
        user.id,
        payload.subject_id,
    )

    document_ids = validate_owned_document_ids(
        db,
        user.id,
        payload.document_ids,
        subject_id=payload.subject_id,
    )

    try:
        chunks = load_v5_document_chunks(
            db,
            document_ids=document_ids,
            owner_id=user.id,
        )
    except ValueError as exc:
        raise HTTPException(
            status_code=409,
            detail=str(exc),
        ) from exc

    result = run_quiz_v5_engine(
        chunks,
        target=payload.question_count,
        subject_family=payload.subject_family,
        max_per_section=payload.max_per_section,
        previous_question_stems=(
            _previous_subject_question_stems(
                db,
                owner_id=user.id,
                subject_id=payload.subject_id,
            )
        ),
        random_seed=secrets.randbits(64),
    )

    return {
        "engine_version": result.version,
        "subject_family": payload.subject_family,
        "requested": result.requested,
        "generated": len(result.questions),
        "exact": result.exact,
        "source_chars": result.source_chars,
        "knowledge_count": len(result.knowledge),
        "blueprint_count": len(result.blueprints),
        "replacement_iterations": (
            result.diagnostics.iterations
        ),
        "structured_fallback_count": (
            result.diagnostics.structured_fallback_count
        ),
        "rejected_blueprint_ids": list(
            result.diagnostics.rejected_blueprint_ids
        ),
        "questions": [
            {
                "order": order,
                "blueprint_id": item.blueprint.id,
                "blueprint_type": (
                    item.blueprint.blueprint_type.value
                ),
                "knowledge_id": (
                    item.blueprint.knowledge_id
                ),
                "stem": item.blueprint.stem,
                "correct_answer": (
                    item.blueprint.correct_answer
                ),
                "distractors": list(
                    item.distractors
                ),
                "source_document_id": int(
                    item.blueprint.evidence.document_id
                ),
                "source_chunk_id": int(
                    item.blueprint.evidence.chunk_id
                ),
                "source_section_id": (
                    int(
                        item.blueprint.evidence.section_id
                    )
                    if item.blueprint.evidence.section_id
                    is not None
                    else None
                ),
                "evidence": (
                    item.blueprint.evidence.text
                ),
                "quality_score": float(
                    item.blueprint.quality_score
                ),
                "validation_score": float(
                    item.validation_score
                ),
                "distractor_origins": list(
                    item.metadata.get(
                        "distractor_origins",
                        (),
                    )
                    or ()
                ),
            }
            for order, item in enumerate(
                result.questions,
                start=1,
            )
        ],
    }


# =========================================================
# GET QUIZ
# =========================================================


@router.get("/{quiz_id}")
def get_quiz(
    quiz_id: int,
    db: DbSession,
    user: CurrentUser,
):
    quiz = get_visible_quiz(
        db,
        user.id,
        quiz_id,
    )

    questions = list(
        db.scalars(
            select(Question)
            .where(Question.quiz_id == quiz.id)
            .order_by(Question.question_order)
        ).all()
    )

    data = QuizOut.model_validate(quiz).model_dump()

    data["questions"] = []

    for question in questions:

        options = list(
            db.scalars(
                select(QuestionOption)
                .where(QuestionOption.question_id == question.id)
                .order_by(QuestionOption.position)
            ).all()
        )

        question_data = {
            "id": question.id,
            "question_order": question.question_order,
            "question_text": question.question_text,
            "difficulty": question.difficulty,
            "points": float(question.points),
            "explanation": (
                question.explanation if (quiz.owner_id == user.id) else None
            ),
            "source_chunk_id": (
                question.source_chunk_id if (quiz.owner_id == user.id) else None
            ),
            "options": [
                {
                    "id": option.id,
                    "option_key": option.option_key,
                    "option_text": option.option_text,
                    "position": option.position,
                    **(
                        {
                            "is_correct": option.is_correct,
                            "explanation": option.explanation,
                        }
                        if (quiz.owner_id == user.id)
                        else {}
                    ),
                }
                for option in options
            ],
        }

        data["questions"].append(question_data)

    return data


# =========================================================
# PUBLISH QUIZ
# =========================================================


@router.post(
    "/{quiz_id}/publish",
    response_model=QuizOut,
)
def publish(
    quiz_id: int,
    db: DbSession,
    user: CurrentUser,
):
    quiz = db.scalar(
        select(Quiz).where(
            Quiz.id == quiz_id,
            Quiz.owner_id == user.id,
        )
    )

    if quiz is None:
        raise HTTPException(
            status_code=404,
            detail="Quiz not found",
        )

    return publish_quiz(
        db,
        quiz,
    )


# =========================================================
# START ATTEMPT
# =========================================================


@router.post(
    "/{quiz_id}/attempts",
    status_code=201,
)
def begin_attempt(
    quiz_id: int,
    db: DbSession,
    user: CurrentUser,
):
    quiz = get_visible_quiz(
        db,
        user.id,
        quiz_id,
    )

    attempt = start_attempt(
        db,
        user.id,
        quiz,
    )

    questions = list(
        db.scalars(
            select(Question)
            .where(Question.quiz_id == quiz.id)
            .order_by(Question.question_order)
        ).all()
    )

    return {
        "attempt_id": attempt.id,
        "quiz_id": quiz.id,
        "started_at": attempt.started_at,
        "duration_minutes": quiz.duration_minutes,
        "questions": [
            {
                "id": question.id,
                "question_order": question.question_order,
                "question_text": question.question_text,
                "difficulty": question.difficulty,
                "points": float(question.points),
                "options": [
                    {
                        "id": option.id,
                        "option_key": option.option_key,
                        "option_text": option.option_text,
                        "position": option.position,
                    }
                    for option in db.scalars(
                        select(QuestionOption)
                        .where(QuestionOption.question_id == question.id)
                        .order_by(QuestionOption.position)
                    ).all()
                ],
            }
            for question in questions
        ],
    }


# =========================================================
# SUBMIT ATTEMPT
# =========================================================


@router.post(
    "/attempts/{attempt_id}/submit",
    response_model=AttemptOut,
)
def finalize_attempt(
    attempt_id: int,
    payload: AttemptSubmit,
    db: DbSession,
    user: CurrentUser,
):
    attempt = db.scalar(
        select(QuizAttempt).where(
            QuizAttempt.id == attempt_id,
            QuizAttempt.user_id == user.id,
        )
    )

    if attempt is None:
        raise HTTPException(
            status_code=404,
            detail=("Attempt not found"),
        )

    return submit_attempt(
        db,
        attempt,
        [answer.model_dump() for answer in payload.answers],
    )


# =========================================================
# ATTEMPT RESULT
# =========================================================


@router.get("/attempts/{attempt_id}/result")
def attempt_result(
    attempt_id: int,
    db: DbSession,
    user: CurrentUser,
):
    attempt = db.scalar(
        select(QuizAttempt).where(
            QuizAttempt.id == attempt_id,
            QuizAttempt.user_id == user.id,
        )
    )

    if attempt is None:
        raise HTTPException(
            status_code=404,
            detail=("Attempt not found"),
        )

    if attempt.status != "SUBMITTED":
        raise HTTPException(
            status_code=409,
            detail=("Attempt has not " "been submitted"),
        )

    questions = list(
        db.scalars(
            select(Question)
            .where(Question.quiz_id == attempt.quiz_id)
            .order_by(Question.question_order)
        ).all()
    )

    answer_rows = list(
        db.scalars(
            select(UserAnswer).where(
                UserAnswer.attempt_id == attempt.id
            )
        ).all()
    )

    answers_by_question = {
        int(row.question_id): row
        for row in answer_rows
    }

    details = []

    for question in questions:
        options = list(
            db.scalars(
                select(QuestionOption)
                .where(
                    QuestionOption.question_id == question.id
                )
                .order_by(QuestionOption.position)
            ).all()
        )

        answer = answers_by_question.get(int(question.id))
        selected_option = None

        if answer is not None and answer.selected_option_id is not None:
            selected_option = next(
                (
                    option
                    for option in options
                    if int(option.id) == int(answer.selected_option_id)
                ),
                None,
            )

        correct_option = next(
            (option for option in options if option.is_correct),
            None,
        )

        if answer is None or answer.selected_option_id is None:
            answer_status = "UNANSWERED"
        elif bool(answer.is_correct):
            answer_status = "CORRECT"
        else:
            answer_status = "WRONG"

        explanation = (
            question.explanation
            or (
                correct_option.explanation
                if correct_option is not None
                else None
            )
        )

        details.append(
            {
                "question_id": int(question.id),
                "question_order": int(question.question_order),
                "question_text": question.question_text,
                "status": answer_status,
                "is_correct": (
                    None
                    if answer_status == "UNANSWERED"
                    else bool(answer.is_correct)
                ),
                "selected_option": (
                    None
                    if selected_option is None
                    else {
                        "id": int(selected_option.id),
                        "option_key": str(selected_option.option_key),
                        "option_text": selected_option.option_text,
                    }
                ),
                "correct_option": (
                    None
                    if correct_option is None
                    else {
                        "id": int(correct_option.id),
                        "option_key": str(correct_option.option_key),
                        "option_text": correct_option.option_text,
                    }
                ),
                "explanation": explanation,
                "points_awarded": (
                    float(answer.points_awarded or 0)
                    if answer is not None
                    else 0.0
                ),
                "points_possible": float(question.points or 0),
            }
        )

    summary = AttemptOut.model_validate(attempt).model_dump()

    return {
        **summary,
        "answers": details,
    }


@router.delete("/{quiz_id}", response_model=MessageResponse)
def delete_quiz(quiz_id: int, db: DbSession, user: CurrentUser):
    quiz = get_visible_quiz(db, user.id, quiz_id)
    if quiz.owner_id != user.id:
        raise HTTPException(404, "Quiz not found")
    db.delete(quiz)
    db.commit()
    return MessageResponse(message="Quiz deleted")
