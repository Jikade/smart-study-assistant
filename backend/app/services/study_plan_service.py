from __future__ import annotations

from collections import defaultdict
from datetime import date, datetime, timedelta
from typing import NamedTuple

from fastapi import HTTPException
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.db.models import Document, DocumentChunk, DocumentSection, Notification, StudyPlan, StudyTask, Subject
from app.schemas.study_plans import StudyPlanGenerateRequest
from app.services.analytics_service import MIN_MASTERY_ATTEMPTS, get_subject_topic_mastery
from app.services.source_access import validate_owned_subject_id

REVIEW_HORIZON_DAYS = 14
MIN_UNIT_MINUTES = 15
MAX_UNIT_MINUTES = 45


class TopicPriority(NamedTuple):
    score: float
    reason: str
    attempts: int


NO_TOPIC = TopicPriority(20.0, "Chưa có dữ liệu luyện tập", 0)


def _topic_priority(topic: dict, importance: float, today: date, target_score: float | None = None) -> TopicPriority:
    """Priority = 0.4W + 0.3I + 0.2F + 0.1R, each on 0-100. Starting weights, not validated ones.

    W is how far the topic is below the target; without a target it is how far below 100%.
    """
    attempts = topic["attempts"]
    if attempts == 0:
        score = 0.4 * 50 + 0.3 * importance + 0.1 * 100
        return TopicPriority(score, f"Ưu tiên {score:.0f}/100 · chưa có dữ liệu luyện tập", 0)

    probability = topic["kt_probability"]
    if attempts < MIN_MASTERY_ATTEMPTS:
        weakness, basis = 50.0, "chưa đủ dữ liệu để đánh giá"
    elif probability is not None:
        weakness, basis = _below_target(probability, f"dự đoán trả lời đúng {probability:.0%}", target_score)
    else:
        mastery = topic["mastery_score"]
        weakness, basis = _below_target(mastery / 100, f"mức nắm vững {mastery:.0f}%", target_score)

    practiced: datetime | None = topic["last_practiced_at"]
    idle_days = (today - practiced.astimezone().date()).days if practiced else REVIEW_HORIZON_DAYS
    review = 100 * min(max(idle_days, 0), REVIEW_HORIZON_DAYS) / REVIEW_HORIZON_DAYS
    wrong = topic["wrong_answers"]
    score = 0.4 * weakness + 0.3 * importance + 0.2 * (100 * wrong / attempts) + 0.1 * review
    return TopicPriority(score, f"Ưu tiên {score:.0f}/100 · {basis} · sai {wrong}/{attempts} câu", attempts)


def _below_target(level: float, basis: str, target_score: float | None) -> tuple[float, str]:
    goal = (target_score or 10) / 10
    if target_score:
        basis += f", {'đạt' if level >= goal else 'chưa đạt'} mức cần {goal:.0%}"
    return 100 * max(0.0, goal - level) / goal, basis


def _section_priorities(
    db: Session, user_id: int, document_ids: set[int], today: date, target_score: float | None
) -> dict[int, TopicPriority]:
    # shortcut: section length stands in for importance, replace when teachers can weight topics
    lengths = {
        section_id: int(length)
        for section_id, length in db.execute(
            select(DocumentChunk.section_id, func.sum(func.length(DocumentChunk.content)))
            .where(
                DocumentChunk.document_id.in_(document_ids),
                DocumentChunk.is_active,
                DocumentChunk.section_id.is_not(None),
            )
            .group_by(DocumentChunk.section_id)
        )
    }
    longest = max(lengths.values(), default=0) or 1
    subject_ids = db.scalars(
        select(Subject.id)
        .join(Document, Document.subject_id == Subject.id)
        .where(Document.id.in_(document_ids), Subject.owner_id == user_id, Subject.is_archived.is_(False))
        .distinct()
    ).all()
    return {
        topic["section_id"]: _topic_priority(topic, 100 * lengths.get(topic["section_id"], 0) / longest, today, target_score)
        for subject_id in subject_ids
        for topic in get_subject_topic_mastery(db, user_id=user_id, subject_id=subject_id)["topics"]
    }


def _allocate(count: int, free_minutes: list[int], daily_minutes: int) -> tuple[int, list[int]]:
    """Minutes per unit and the day index of each slot, never exceeding a day's free minutes.

    Units shrink towards MIN_UNIT_MINUTES to fit; fewer than `count` slots means some units do not.
    """
    longest_day = max(free_minutes, default=0)
    if count == 0 or longest_day <= 0:
        return 0, []
    start = min(longest_day, max(MIN_UNIT_MINUTES, min(MAX_UNIT_MINUTES, daily_minutes // 2)))
    for minutes in range(start, min(start, MIN_UNIT_MINUTES) - 1, -1):
        slots = [day for day, free in enumerate(free_minutes) for _ in range(max(0, free) // minutes)]
        if len(slots) >= count:
            break
    return minutes, slots[:count]


def _rank(priorities: list[TopicPriority], keep: int) -> list[int]:
    """Indexes of the units to keep, most urgent first; document order until there is any history."""
    chosen = sorted(range(len(priorities)), key=lambda i: -priorities[i].score)[:keep]
    return chosen if any(p.attempts for p in priorities) else sorted(chosen)


MAX_PLAN_LENGTH = timedelta(days=730)


def _last_study_day(plan_start: date, exam_date: date) -> date:
    """The exam day itself is kept for the final review whenever there is an earlier day."""
    return max(plan_start, exam_date - timedelta(days=1))


def generate_plan(db: Session, user_id: int, payload: StudyPlanGenerateRequest) -> StudyPlan:
    validate_owned_subject_id(
        db,
        user_id,
        payload.subject_id,
    )

    if payload.exam_date < payload.start_date:
        raise HTTPException(400, "exam_date must be on or after start_date")
    today = date.today()
    if not today <= payload.exam_date <= today + MAX_PLAN_LENGTH:
        raise HTTPException(422, "exam_date must be from today to two years ahead")
    # Days that have passed cannot hold tasks.
    payload.start_date = max(payload.start_date, today)

    docs_stmt = select(Document).where(Document.owner_id == user_id, Document.status == "READY")
    if payload.subject_id:
        docs_stmt = docs_stmt.where(Document.subject_id == payload.subject_id)
    docs = list(db.scalars(docs_stmt.order_by(Document.created_at)).all())
    if not docs:
        raise HTTPException(400, "No READY documents found for this study plan")

    units: list[tuple[Document, DocumentSection | None, str]] = []
    for doc in docs:
        sections = list(db.scalars(select(DocumentSection).where(DocumentSection.document_id == doc.id).order_by(DocumentSection.section_order)).all())
        if sections:
            units.extend((doc, section, section.title or f"Section {section.section_order + 1}") for section in sections)
        else:
            units.append((doc, None, doc.original_name))

    by_section = _section_priorities(db, user_id, {doc.id for doc in docs}, date.today(), payload.target_score)
    priorities = [by_section.get(section.id, NO_TOPIC) if section else NO_TOPIC for _, section, _ in units]
    study_days = (_last_study_day(payload.start_date, payload.exam_date) - payload.start_date).days + 1
    minutes, slots = _allocate(len(units), [payload.daily_minutes] * study_days, payload.daily_minutes)
    ranked = _rank(priorities, len(slots))

    notes = "Xếp theo mức độ yếu, độ dài nội dung, tỷ lệ sai và thời gian chưa ôn."
    if len(slots) < len(units):
        notes += f" {len(units) - len(slots)} mục ưu tiên thấp chưa được xếp vì không đủ thời gian."
    plan = StudyPlan(
        user_id=user_id,
        subject_id=payload.subject_id,
        title=payload.title,
        start_date=payload.start_date,
        exam_date=payload.exam_date,
        daily_minutes=payload.daily_minutes,
        target_score=payload.target_score,
        status="ACTIVE",
        generated_by_ai=False,
        generation_notes=notes,
    )
    db.add(plan)
    db.flush()

    for sort_order, (day, index) in enumerate(zip(slots, ranked)):
        doc, section, label = units[index]
        db.add(StudyTask(
            plan_id=plan.id,
            document_id=doc.id,
            section_id=section.id if section else None,
            task_date=payload.start_date + timedelta(days=day),
            task_type="STUDY",
            title=f"Học: {label}"[:300],
            description=f"Tài liệu: {doc.original_name} · {priorities[index].reason}",
            estimated_minutes=minutes,
            sort_order=sort_order,
            status="PENDING",
        ))

    if payload.exam_date > payload.start_date:
        db.add(StudyTask(
            plan_id=plan.id,
            task_date=payload.exam_date,
            task_type="REVIEW",
            title="Ôn tập tổng hợp trước kỳ thi",
            description="Ôn các chủ đề yếu, flashcard đến hạn và các câu hỏi đã làm sai.",
            estimated_minutes=payload.daily_minutes,
            sort_order=0,
            status="PENDING",
        ))
    db.commit()
    db.refresh(plan)
    return plan


def replan_after_quiz(db: Session, user_id: int, subject_id: int | None) -> None:
    """Reorder the not-yet-started study tasks of the learner's active plans."""
    today = date.today()
    plans = db.scalars(
        select(StudyPlan).where(
            StudyPlan.user_id == user_id,
            StudyPlan.status == "ACTIVE",
            StudyPlan.exam_date > today,
            (StudyPlan.subject_id == subject_id) | StudyPlan.subject_id.is_(None),
        )
    ).all()
    for plan in plans:
        change = _replan(db, plan, today)
        if change:
            db.add(Notification(
                user_id=user_id,
                notification_type="PLAN_UPDATED",
                title=f"Kế hoạch đã đổi: {plan.title}"[:300],
                message=f"Sau bài quiz mới nhất, {change}. Mở kế hoạch để xem lý do ở từng nhiệm vụ.",
                payload={"plan_id": plan.id},
            ))
    db.commit()


def _replan(db: Session, plan: StudyPlan, today: date) -> str:
    """Reorder the plan and say what changed; empty when every task keeps its day."""
    tasks = db.scalars(
        select(StudyTask).where(StudyTask.plan_id == plan.id).order_by(StudyTask.task_date, StudyTask.sort_order)
    ).all()
    movable = [t for t in tasks if t.task_type == "STUDY" and t.status == "PENDING"]
    if not movable:
        return ""

    used: dict[date, int] = defaultdict(int)
    for task in tasks:
        if task not in movable and task.status != "SKIPPED":
            used[task.task_date] += task.estimated_minutes

    first_day = max(today, plan.start_date)
    day_count = (_last_study_day(first_day, plan.exam_date) - first_day).days + 1
    days = [first_day + timedelta(days=offset) for offset in range(day_count)]
    minutes, slots = _allocate(len(movable), [plan.daily_minutes - used[day] for day in days], plan.daily_minutes)

    document_ids = {t.document_id for t in movable if t.document_id}
    names = dict(db.execute(select(Document.id, Document.original_name).where(Document.id.in_(document_ids))).all())
    by_section = _section_priorities(db, plan.user_id, document_ids, today, float(plan.target_score) if plan.target_score else None)
    priorities = [by_section.get(task.section_id, NO_TOPIC) for task in movable]
    ranked = _rank(priorities, len(slots))

    def describe(index: int, change: str = "") -> str:
        name = names.get(movable[index].document_id, "đã xóa")
        return f"Tài liệu: {name} · {priorities[index].reason}{change}"

    moved_count = 0
    for sort_order, (day, index) in enumerate(zip(slots, ranked)):
        task, new_date = movable[index], days[day]
        moved_count += new_date != task.task_date
        moved = f" · chuyển từ {task.task_date:%d/%m} sang {new_date:%d/%m} sau bài quiz mới nhất"
        task.description = describe(index, moved if new_date != task.task_date else "")
        task.task_date = new_date
        task.estimated_minutes = minutes
        task.sort_order = sort_order
    dropped = set(range(len(movable))) - set(ranked)
    for index in dropped:
        movable[index].status = "SKIPPED"
        movable[index].description = describe(index, " · bỏ qua vì không đủ thời gian trước ngày thi")

    return ", ".join(
        text
        for count, text in (
            (moved_count, f"{moved_count} nhiệm vụ chuyển sang ngày khác"),
            (len(dropped), f"{len(dropped)} nhiệm vụ bị bỏ qua vì không đủ thời gian"),
        )
        if count
    )
