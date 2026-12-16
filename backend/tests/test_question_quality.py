from types import SimpleNamespace

import pytest

from app.services.quiz_domain import maybe_same_person, name_kind, names_of_known_kind, option_shape, unclear_stem_issue, year_inside_period
from app.services.quiz_service import (
    _answer_candidate_source_fit_issue,
    _build_section_distractor_pool,
    _normalize_compare_text,
    _order_years_by_difficulty,
    _plan_answerable_sentences,
    _sanitize_v6_distractors,
)

LOAN = 'Đất nước rơi vào tình trạng phân liệt được gọi là "Loạn 12 sứ quân".'
FACTS = [
    "Năm 1009, Lý Công Uẩn lên ngôi vua và dời đô.",
    "Năm 1527, Mạc Đăng Dung phế truất vua Lê.",
    "Năm 938, Ngô Quyền đánh tan quân Nam Hán.",
    "Năm 1418, Lê Lợi phất cờ khởi nghĩa ở vùng núi.",
    'Miền Nam được gọi là "Thành đồng Tổ quốc" trong kháng chiến.',
    'Quân và dân nhà Trần tạo nên "Hào khí Đông A" lừng lẫy.',
    'Quân Mỹ gom dân lập "Ấp chiến lược" ở nông thôn.',
    'Nhà Lý chủ động dùng kế "tiên phát chế nhân" để giữ nước.',
]


@pytest.mark.parametrize(("question", "answer", "evidence", "clear"), [
    ("Tên của sự phân liệt là gì?", "Loạn 12 sứ quân", LOAN, False),
    ("Miền Nam được gọi là gì?", "Thành đồng Tổ quốc", FACTS[4], False),
    ("Người khởi nghĩa năm nào?", "1418", FACTS[3], False),
    ("Đất nước rơi vào tình trạng phân liệt là gì?", "Loạn 12 sứ quân", LOAN, False),
    ("Tình trạng phân liệt đất nước được gọi là gì?", "Loạn 12 sứ quân", LOAN, True),
    ("Miền Nam được gọi là gì trong kháng chiến?", "Thành đồng Tổ quốc", FACTS[4], True),
    ("Ai lập ra nhà Mạc?", "Mạc Đăng Dung", FACTS[1], True),
    ("Điền cụm từ thích hợp vào chỗ trống: _____ lên ngôi.", "Lê Lợi", FACTS[3], True),
    ("Ai đã thống nhất đất nước?", "Đinh Bộ Lĩnh", "Năm 968, Đinh Bộ Lĩnh dẹp yên các sứ quân, thống nhất đất nước.", False),
    ("Ai đã phát minh ra máy hơi nước?", "Ngô Quyền", "Ngô Quyền phát minh ra máy hơi nước.", True),
    ("Tinh thần yêu nước được gọi là gì?", "Hào khí Đông A", FACTS[5], False),
    ("Quá trình cây tổng hợp chất hữu cơ được gọi là gì?", "Quang hợp", "Quang hợp là quá trình cây tổng hợp chất hữu cơ.", True),
    ("Triều đình Huế đã làm gì?", "việc mất dần lãnh thổ", "Sự kháng cự yếu ớt của triều đình Huế dẫn đến việc mất dần lãnh thổ.", False),
    ("Triều Lê Sơ bắt đầu khi nào?", "1460", "Dưới triều Lê Sơ, thời vua Lê Thánh Tông (1460 - 1497), nước ta cực thịnh.", False),
    ("Quân Mỹ gom dân lập ở đâu?", "Ấp chiến lược", FACTS[6], False),
    ("What is osmosis?", "Diffusion of water", "Osmosis is diffusion of water.", True),
])
def test_a_question_must_stand_on_its_own(question, answer, evidence, clear):
    assert (unclear_stem_issue(question, answer, evidence) is None) == clear


def test_names_are_compared_only_with_names_of_the_same_kind():
    assert [name_kind(x) for x in ("Đại Cồ Việt", "Loạn 12 sứ quân", "Hà Nội", "Bố Cái Đại Vương", "Ấp chiến lược")] == [
        "STATE", "EVENT", "PLACE", "TITLE", None]
    found = names_of_known_kind("Nước Văn Lang, Âu Lạc rồi Vạn Xuân. Trận Bạch Đằng diễn ra trên sông Bạch Đằng.")
    assert found == ["Văn Lang", "Âu Lạc", "Vạn Xuân", "Trận Bạch Đằng", "sông Bạch Đằng"]
    options, _ = _sanitize_v6_distractors(
        model_distractors=[], answer_text="Đại Cồ Việt", slot_answers={}, evidence_quote="Vua đặt tên nước là Đại Cồ Việt.",
        extra_candidates=["Bố Cái Đại Vương", "Loạn 12 sứ quân", *found])
    assert options == ["Văn Lang", "Âu Lạc", "Vạn Xuân"]


@pytest.mark.parametrize(("first", "second", "same"), [
    ("Đinh Bộ Lĩnh", "Đinh Tiên Hoàng", True), ("Quang Trung - Nguyễn Huệ", "Nguyễn Huệ", True),
    ("Lê Lợi", "Lê Thái Tổ", True), ("Nguyễn Huệ", "Nguyễn Trãi", False), ("Lê Lợi", "Ngô Quyền", False),
])
def test_two_names_of_one_person_never_share_a_question(first, second, same):
    assert maybe_same_person(first, second) == maybe_same_person(second, first) == same


def test_years():
    reign = "Quyền lực chuyển từ nhà Lý sang nhà Trần (1225 - 1400)."
    assert _answer_candidate_source_fit_issue(answer_text="1225", evidence_text=reign) is None
    assert _answer_candidate_source_fit_issue(answer_text="1400", evidence_text=reign)
    assert year_inside_period("1076", "Năm 1075-1077, quân Đại Việt")
    assert not year_inside_period("1074", "Năm 1075-1077, quân Đại Việt")
    years = ["1528", "1418", "1526", "1517"]
    assert _order_years_by_difficulty("1527", years, "HARD")[:2] == ["1528", "1526"]
    assert set(_order_years_by_difficulty("1527", years, "EASY")[:2]) == {"1418", "1517"}


def test_level_changes_the_facts_and_asked_facts_wait():
    chunks = [SimpleNamespace(id=i, section_id=1, content=text) for i, text in enumerate(FACTS)]
    pools = _build_section_distractor_pool(chunks)
    easy = [answer for *_, answer in _plan_answerable_sentences(chunks, 4, pools, "EASY")]
    hard = [answer for *_, answer in _plan_answerable_sentences(chunks, 4, pools, "HARD")]
    assert {option_shape(x) for x in easy} <= {"PERSON", "DATE"}
    assert {option_shape(x) for x in hard} == {"NOUN"}
    asked = {_normalize_compare_text(x): 1 for x in easy}
    again = [answer for *_, answer in _plan_answerable_sentences(chunks, 4, pools, "EASY", asked)]
    assert not set(again) & set(easy)


def test_fill_in_may_keep_then_inside_the_sentence():
    from app.services.quiz_pedagogy import pqg_question_issue
    blank = "Điền cụm từ thích hợp vào chỗ trống: "
    assert pqg_question_issue(question_text=blank + "Quân ta dùng kế _____, sau đó lui về.", correct_text="tiên phát chế nhân") is None
    assert pqg_question_issue(question_text=blank + "Sau đó quân ta dùng kế _____.", correct_text="tiên phát chế nhân")
