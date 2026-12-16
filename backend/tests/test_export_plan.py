from datetime import date
from types import SimpleNamespace

from app.services.export_service import _resource_lines


def test_plan_lines_have_no_internal_codes():
    tasks = [
        SimpleNamespace(task_date=date(2026, 12, 5), task_type="STUDY", title="Học: Section 2", estimated_minutes=30),
        SimpleNamespace(task_date=date(2026, 12, 6), task_type="REVIEW", title="Ôn tập tổng hợp", estimated_minutes=20),
    ]
    db = SimpleNamespace(
        get=lambda *_: SimpleNamespace(id=1, user_id=1, title="Kế hoạch"),
        scalars=lambda _: SimpleNamespace(all=lambda: tasks),
    )
    assert _resource_lines(db, "STUDY_PLAN", 1, 1)[1] == [
        "05/12/2026: Học: Phần 2 (30 phút)", "06/12/2026: Ôn tập tổng hợp (20 phút)"]
