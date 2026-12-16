from types import SimpleNamespace

import pytest
from docx import Document

from app.api.v1.routers.auth import _user_by_email
from app.core import login_limit
from app.services.document_service import extract_text
from app.services.rag_service import NOT_ENOUGH, keep_grounded

SOURCE = "Năm 1009, Lý Công Uẩn lên ngôi vua lập ra nhà Lý. Năm 1225, Trần Cảnh lên ngôi vua lập ra nhà Trần."


def test_email_lookup_is_exact_not_a_pattern():
    seen = []
    _user_by_email(SimpleNamespace(scalar=seen.append), "A_%@Example.com")
    compiled = seen[0].compile()
    assert "LIKE" not in str(compiled).upper()
    assert "a_%@example.com" in compiled.params.values()


def test_sign_in_is_blocked_after_five_failures_until_the_window_ends(monkeypatch):
    now = [1000.0]
    monkeypatch.setattr(login_limit.time, "monotonic", lambda: now[0])
    key, other = ("ip", "a@example.com"), ("ip", "b@example.com")
    login_limit.clear(key)
    login_limit.clear(other)
    assert [login_limit.start_attempt(key) for _ in range(5)] == [0] * 5
    assert login_limit.start_attempt(key) > 0
    assert login_limit.start_attempt(other) == 0
    now[0] += login_limit.WINDOW_SECONDS
    assert login_limit.start_attempt(key) == 0


def test_docx_keeps_tables_in_reading_order(tmp_path):
    doc = Document()
    doc.add_paragraph("Trước bảng")
    table = doc.add_table(2, 2)
    table.cell(0, 0).merge(table.cell(0, 1)).text = "Các triều đại"
    table.cell(1, 0).text, table.cell(1, 1).text = "Nhà Lý", "1009"
    doc.add_paragraph("Sau bảng")
    doc.save(tmp_path / "a.docx")
    assert extract_text(tmp_path / "a.docx", "docx")[0].split("\n") == [
        "Trước bảng", "Các triều đại", "Nhà Lý | 1009", "Sau bảng",
    ]


@pytest.mark.parametrize("encoding", ["utf-8", "utf-8-sig", "utf-16"])
def test_text_file_encodings(tmp_path, encoding):
    (tmp_path / "a.txt").write_bytes(SOURCE.encode(encoding))
    assert extract_text(tmp_path / "a.txt", "txt")[0] == SOURCE


@pytest.mark.parametrize("data", [SOURCE.encode("utf-16-le"), "Plain".encode("utf-16-le"), "nhà Lý".encode("latin-1")])
def test_unreadable_text_is_refused_not_stored_as_garbage(tmp_path, data):
    (tmp_path / "a.txt").write_bytes(data)
    with pytest.raises(ValueError, match="UTF-8"):
        extract_text(tmp_path / "a.txt", "txt")


def test_invented_facts_are_removed_from_the_answer():
    answer = (
        "Nhà Lý tồn tại từ năm 1009 đến năm 1127. Năm 1009, Lý Công Uẩn lên ngôi vua, lập ra nhà Lý. "
        "Nhà Lý kết thúc khi vua Lý Chiêu Tấn bị phế truất."
    )
    kept = keep_grounded(answer, SOURCE)
    assert kept.startswith("Năm 1009, Lý Công Uẩn lên ngôi vua, lập ra nhà Lý.")
    assert "1127" not in kept and "Chiêu Tấn" not in kept and "lược bỏ" in kept
    assert keep_grounded("Nhà Lý kết thúc năm 1127.", SOURCE) == NOT_ENOUGH


@pytest.mark.parametrize("answer", [
    "Trần Cảnh lập ra nhà Trần.",
    "Có 2 triều đại:\n\n1. **Nhà Lý**: lập năm 1009.\n2. **Nhà Trần**: lập năm 1225.",
    "The Ly Dynasty was founded in 1009.",
    "Tài liệu không có thông tin này.",
])
def test_supported_answers_are_untouched(answer):
    assert keep_grounded(answer, SOURCE) == answer
