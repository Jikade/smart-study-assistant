import pytest

from app.services.quiz_service import (
    _answer_candidate_source_fit_issue,
    _answer_candidates_for_evidence,
    _micro_context_candidates,
)

LONG_TAIL = "để khích lệ tướng sĩ trước cuộc kháng chiến chống quân Nguyên lần thứ hai"


@pytest.mark.parametrize(("sentence", "expected", "never"), [
    (f"Hịch tướng sĩ là tác phẩm do Trần Hưng Đạo soạn {LONG_TAIL}.", "Hịch tướng sĩ", "Hịch tướng sĩ là tác phẩm do Trần Hưng Đạo"),
    (f"Trần Hưng Đạo soạn bài hịch nổi tiếng năm 1284 {LONG_TAIL}.", "1284", "Trần Hưng Đạo soạn bài hịch"),
    ("Năm 1527, Mạc Đăng Dung phế truất vua Lê, lập ra nhà Mạc.", "Mạc Đăng Dung", "lập ra nhà Mạc"),
])
def test_answers_are_whole_terms_never_cut_off_clauses(sentence, expected, never):
    found = _answer_candidates_for_evidence(sentence)
    assert expected in found and never not in found


def test_windows_without_an_answer_are_skipped():
    empty = f"Vị tướng ấy soạn một bài hịch rất nổi tiếng và được truyền tụng rộng rãi khắp cả nước {LONG_TAIL}."
    useful = f"Hịch tướng sĩ là tác phẩm nổi tiếng do Trần Hưng Đạo soạn và được truyền tụng rộng rãi khắp nơi {LONG_TAIL}."
    windows = _micro_context_candidates(f"{empty}\n\n{useful}")
    assert windows and all("Hịch tướng sĩ là" in w["text"] for w in windows)
    assert _micro_context_candidates(empty)


def test_a_year_is_a_standalone_answer_but_a_loose_word_is_not():
    evidence = "Trần Hưng Đạo soạn bài hịch nổi tiếng năm 1284"
    assert _answer_candidate_source_fit_issue(answer_text="1284", evidence_text=evidence) is None
    assert _answer_candidate_source_fit_issue(answer_text="nổi tiếng", evidence_text=evidence)
