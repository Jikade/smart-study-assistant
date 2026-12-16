from __future__ import annotations

from typing import Annotated, Literal

from pydantic import BaseModel, StringConstraints


class ContentReportCreate(BaseModel):
    content_type: Literal["QUESTION", "MESSAGE", "FLASHCARD"]
    content_id: int
    reason: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=1000)]
