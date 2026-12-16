from datetime import date, datetime, timedelta, timezone

import pytest

from app.services.study_plan_service import NO_TOPIC, TopicPriority, _allocate, _rank, _topic_priority

TODAY = date(2026, 12, 11)


def topic(**overrides):
    return {
        "attempts": 6,
        "wrong_answers": 2,
        "mastery_score": 66.67,
        "kt_probability": None,
        "last_practiced_at": datetime(2026, 12, 11, 5, tzinfo=timezone.utc),
        **overrides,
    }


@pytest.mark.parametrize("count", [0, 1, 5, 7, 40])
@pytest.mark.parametrize("daily", [1, 10, 22, 60, 720])
@pytest.mark.parametrize("busy_first_day", [0, 1, 1000])
def test_allocation_never_exceeds_a_days_budget(count, daily, busy_first_day):
    free = [daily - busy_first_day, daily, daily]
    minutes, slots = _allocate(count, free, daily)
    assert len(slots) <= count and slots == sorted(slots)
    for day, available in enumerate(free):
        assert slots.count(day) * minutes <= max(0, available)


def test_units_shrink_before_any_is_dropped():
    assert _allocate(7, [60] * 5, 90) == (30, [0, 0, 1, 1, 2, 2, 3])


def test_lower_predicted_probability_raises_priority():
    weak = _topic_priority(topic(kt_probability=0.2), 50, TODAY)
    strong = _topic_priority(topic(kt_probability=0.9), 50, TODAY)
    assert weak.score - strong.score == pytest.approx(0.4 * 70)
    assert "20%" in weak.reason


def test_without_a_model_mastery_is_used():
    assert "67%" in _topic_priority(topic(), 50, TODAY).reason


def test_one_wrong_answer_is_not_treated_as_weak():
    once = _topic_priority(topic(attempts=1, wrong_answers=1, mastery_score=0.0), 0, TODAY)
    assert once.score == pytest.approx(0.4 * 50 + 0.2 * 100)


def test_idle_topics_rise_up_to_the_cap():
    old = topic(last_practiced_at=datetime.now(timezone.utc) - timedelta(days=400))
    fresh = topic(last_practiced_at=datetime.now(timezone.utc))
    today = date.today()
    assert _topic_priority(old, 0, today).score - _topic_priority(fresh, 0, today).score == pytest.approx(10)


def test_document_order_is_kept_until_there_is_history():
    new = [NO_TOPIC._replace(score=s) for s in (10, 30, 20)]
    assert _rank(new, 2) == [1, 2]
    assert _rank([*new, TopicPriority(25, "", 3)], 3) == [1, 3, 2]
