import json

from evaluate import parse_questions, score
from prepare import evidence_around, is_history, leaks, to_item, to_row

TEXT = "Nhà Trần ra đời năm 1225. Lý Chiêu Hoàng nhường ngôi cho Trần Cảnh. Triều đại này ba lần thắng quân Nguyên."


def item(question="Lý Chiêu Hoàng nhường ngôi cho ai ?", answer="Trần Cảnh"):
    return to_item("Nhà Trần", TEXT, question, answer, TEXT.index(answer))


def test_item_keeps_the_answer_in_whole_sentences():
    built = item()
    assert built["question"] == "Lý Chiêu Hoàng nhường ngôi cho ai?"
    assert built["evidence"] == "Nhà Trần ra đời năm 1225. Lý Chiêu Hoàng nhường ngôi cho Trần Cảnh."
    assert evidence_around("a" * 600, 5, "a") is None


def test_questions_the_prompt_forbids_are_dropped():
    assert item("Trần Cảnh là ai?") is None  # gives the answer away
    assert item("Ông ấy nhường ngôi cho ai?") is None
    assert item("Tại sao nhường ngôi?") is None
    assert item("ai " * 21) is None


def test_leaks_compares_whole_words():
    assert leaks("Sự kiện năm 1010 là gì?", "1010")
    assert not leaks("Sự kiện năm 10100 là gì?", "1010")


def test_history_needs_a_topic_and_a_past_date():
    assert is_history("Chiến tranh nổ ra năm 1858")
    assert not is_history("Chiến dịch quảng cáo năm 2019")


def test_target_parses_back_and_scores_as_usable():
    built = item()
    row = to_row([built, built], "EASY")
    assert "Create exactly 2" in row["messages"][1]["content"]
    ok, questions = parse_questions(row["completion"], 2)
    assert ok and questions == [built["question"]] * 2
    assert score(questions[0], built, "cho Trần Cảnh")["usable"]
    assert not score(questions[0], built, "quân Nguyên")["usable"]
    assert not score("", built, "Trần Cảnh")["usable"]


def test_bad_replies_do_not_count():
    assert parse_questions("not json", 1) == (False, [""])
    assert parse_questions("[]", 1) == (False, [""])
    assert parse_questions(json.dumps({"items": [{"slot": "0", "q": "A?"}]}), 2) == (False, ["A?", ""])
