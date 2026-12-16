from types import SimpleNamespace

import pytest

from app.services.quiz_domain import invented_name_issue, non_answer_issue, option_shape, person_names, question_word_issue
from app.services.quiz_service import _build_section_distractor_pool, _plan_answerable_sentences, _sanitize_v6_distractors

HISTORY = [
    "Trong suốt hơn 1.000 năm, các triều đại phong kiến phương Bắc thay nhau đô hộ nước ta. Năm 1009, Lý Công Uẩn lên ngôi vua và dời đô.",
    "Năm 1527, Mạc Đăng Dung phế truất vua Lê, lập ra nhà Mạc. Năm 938, Ngô Quyền đánh tan quân Nam Hán trên sông lớn.",
    "Năm 1418, Lê Lợi phất cờ khởi nghĩa ở vùng núi. Theo Hiệp định Geneva, đất nước tạm thời bị chia cắt làm hai miền.",
    "Năm 1075, Lý Thường Kiệt đem quân đánh trước để tự vệ. Miền Nam là \"Thành đồng Tổ quốc\" trong kháng chiến.",
]


@pytest.mark.parametrize("text", [
    "Theo Hiệp định Geneva", "Trong suốt hơn 1.000 năm", "Về quân sự", "LƯỢC SỬ VIỆT NAM",
    "Lược Sử Việt Nam Toàn Tập Trang 3 / 9", "Đây", "Thử thách lớn nhất và cũng",
])
def test_headings_footers_and_adverbials_are_not_options(text):
    assert non_answer_issue(text)


def test_kind_comes_from_the_option_itself():
    assert [option_shape(x) for x in ("1527", "7/5/1954", "Ngô Quyền", "lập ra nhà Mạc", "Từ trường")] == [
        "DATE", "DAY", "PERSON", "CLAUSE", "NOUN"]
    assert non_answer_issue("Từ trường") is None
    assert person_names("Nhà Lê Sơ ở Hà Nội, Hoàng Việt luật lệ, Thành phố Hồ Chí Minh, vua Lê Lợi") == ["Lê Lợi"]


@pytest.mark.parametrize(("question", "answer", "fits"), [
    ("Ai phế truất vua Lê?", "Mạc Đăng Dung", True),
    ("Ai phế truất vua Lê?", "1527", False),
    ("Nhà Mạc được lập khi nào?", "1527", True),
    ("Đại hội Đảng lần thứ mấy đưa ra Đổi Mới?", "1986", False),
    ("Thời gian nào nước ta bị đô hộ?", "lập ra nhà Mạc", False),
    ("Tình trạng phân liệt được gọi là ai?", "Loạn 12 sứ quân", False),
    ("Tình trạng phân liệt được gọi là gì?", "Loạn 12 sứ quân", True),
    ("Điền cụm từ thích hợp vào chỗ trống: Năm _____, nhà Mạc ra đời.", "1527", True),
])
def test_question_word_matches_the_answer(question, answer, fits):
    assert (question_word_issue(question, answer) is None) == fits


def test_every_planned_question_has_four_options_of_one_kind():
    chunks = [SimpleNamespace(id=i, section_id=1, content=text) for i, text in enumerate(HISTORY)]
    pools = _build_section_distractor_pool(chunks)
    planned = _plan_answerable_sentences(chunks, 4, pools)
    assert len({sentence for _chunk, sentence, _answer in planned}) == 4
    distractors, _ = _sanitize_v6_distractors(
        model_distractors=[], answer_text="Mạc Đăng Dung", slot_answers={}, extra_candidates=pools[1],
        evidence_quote="Năm 1527, Mạc Đăng Dung phế truất vua Lê, lập ra nhà Mạc.")
    assert {option_shape(x) for x in distractors} == {"PERSON"}


def test_question_may_not_bring_in_a_name_from_outside_the_source():
    source = "Năm 179 TCN, Âu Lạc rơi vào tay Triệu Đà."
    assert invented_name_issue("Ai đã đánh bại nhà Lý?", source)
    assert invented_name_issue("Ai chiếm nước ta năm 207?", source)
    assert invented_name_issue("Nước Âu Lạc rơi vào tay ai năm 179?", source) is None
    assert invented_name_issue("Điền cụm từ thích hợp: Năm 179 TCN, Âu Lạc rơi vào tay _____.", source) is None
