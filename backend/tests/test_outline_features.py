import zipfile

import pytest

from app.services.document_service import extract_text
from app.services.reminder_service import reminder_text
from app.services.study_plan_service import _below_target

NS = (
    'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
    'xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" '
    'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"'
)


def test_pptx_text_follows_slide_order_and_keeps_split_runs_together(tmp_path):
    path = tmp_path / "bai.pptx"
    with zipfile.ZipFile(path, "w") as z:
        z.writestr("ppt/presentation.xml", f'<p:presentation {NS}><p:sldIdLst><p:sldId r:id="rId2"/><p:sldId r:id="rId1"/></p:sldIdLst></p:presentation>')
        z.writestr("ppt/_rels/presentation.xml.rels", '<Relationships><Relationship Id="rId1" Target="slides/slide1.xml"/><Relationship Id="rId2" Target="/ppt/slides/slide2.xml"/></Relationships>')
        z.writestr("ppt/slides/slide1.xml", f"<p:sld {NS}><a:tbl><a:p><a:r><a:t>Ô bảng</a:t></a:r></a:p></a:tbl></p:sld>")
        z.writestr("ppt/slides/slide2.xml", f"<p:sld {NS}><a:p><a:r><a:t>Chương 1: Nhà </a:t></a:r><a:r><a:t>Lý</a:t></a:r><a:br/><a:r><a:t>1009</a:t></a:r></a:p></p:sld>")
    assert extract_text(path, "pptx") == ("Chương 1: Nhà Lý 1009\n\nÔ bảng", 2)


def test_target_score_changes_how_weak_a_topic_is():
    assert _below_target(0.4, "x", None) == (pytest.approx(60), "x")
    assert _below_target(0.4, "x", 8)[0] == pytest.approx(50)
    assert _below_target(0.8, "x", 8) == (0, "x, đạt mức cần 80%")


def test_reminder_is_empty_when_there_is_nothing_to_do():
    assert reminder_text(0, 0, 0, []) is None
    assert reminder_text(2, 90, 0, [("Ôn thi", 0)]) == "2 nhiệm vụ trong kế hoạch, khoảng 90 phút. Ôn thi: hôm nay là ngày thi."
