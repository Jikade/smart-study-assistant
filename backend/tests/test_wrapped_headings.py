from types import SimpleNamespace

import pytest

from app.services.document_service import _ensure_document_sections
from app.services.structural_chunker import split_structural_blocks, structural_chunk_text

FIRST = "CHƯƠNG 2: NGHÌN NĂM BẮC THUỘC & KHÁT VỌNG ĐỘC"


@pytest.mark.parametrize(("text", "heading"), [
    (f"{FIRST}\nLẬP\nNăm 179 TCN, Âu Lạc rơi vào tay Triệu Đà.", f"{FIRST} LẬP"),
    (f"{FIRST}\nNăm 179 TCN, Âu Lạc rơi vào tay Triệu Đà.", FIRST),
    (f"{FIRST}\n\nLƯU Ý\nĐọc kỹ.", FIRST),
    (f"{FIRST}\nCHƯƠNG 3: KỶ NGUYÊN ĐẠI VIỆT\nNội dung.", FIRST),
    ("CHƯƠNG 1: MỞ ĐẦU\nMỤC TIÊU\nNội dung.", "CHƯƠNG 1: MỞ ĐẦU"),
    ("Chương 1: Dao động điều hòa và các đại lượng\nADN là gì?", "Chương 1: Dao động điều hòa và các đại lượng"),
])
def test_a_wrapped_title_is_read_whole(text, heading):
    blocks = split_structural_blocks(text)
    assert blocks[0].heading == heading
    assert "".join(b.content.replace("\n", "") for b in blocks) == text.replace("\n", "")


def test_reprocessing_completes_an_old_title_and_keeps_the_section():
    old, other = SimpleNamespace(id=7, title=FIRST), SimpleNamespace(id=8, title="Phần tự đặt")
    db = SimpleNamespace(scalars=lambda _: SimpleNamespace(all=lambda: [old, other]))
    assert _ensure_document_sections(db, SimpleNamespace(id=1), f"{FIRST}\nLẬP\nNội dung.") == [old, other]
    assert (old.id, old.title, other.title) == (7, f"{FIRST} LẬP", "Phần tự đặt")


def test_a_continued_chapter_owns_its_text():
    sections = [{"id": 1, "section_order": 1, "title": "CHƯƠNG 3: BƯỚC ĐẦU TỰ CHỦ"},
                {"id": 2, "section_order": 2, "title": "CHƯƠNG 3 (TIẾP): HÀO KHÍ ĐÔNG A"}]
    short = "CHƯƠNG 3: BƯỚC ĐẦU TỰ CHỦ\nNgô Quyền xưng vương."
    long = "CHƯƠNG 3 (TIẾP): HÀO KHÍ ĐÔNG A\n" + "Nhà Trần ba lần thắng quân Nguyên. " * 40
    chunks = structural_chunk_text(f"{short}\n{long}", sections=sections)
    # The short first part is real text, not a table of contents line for the longer second part.
    assert chunks[0].section_id == 1 and {c.section_id for c in chunks[1:]} == {2}


def test_a_table_of_contents_line_still_belongs_to_its_chapter():
    sections = [{"id": 1, "section_order": 1, "title": "CHƯƠNG 3: BƯỚC ĐẦU TỰ CHỦ"}]
    body = "CHƯƠNG 3: BƯỚC ĐẦU TỰ CHỦ\n" + "Ngô Quyền xưng vương. " * 40
    chunks = structural_chunk_text(f"CHƯƠNG 3: TỰ CHỦ\nTrang 5\n{body}", sections=sections)
    assert {c.section_id for c in chunks} == {1} and "Trang 5" not in chunks[0].content
