import shutil
from zoneinfo import available_timezones

from fastapi import APIRouter, HTTPException, Request
from pydantic import BaseModel, Field, field_validator

from app.api.deps import CurrentUser, DbSession
from app.core import login_limit
from app.core.config import get_settings
from app.core.security import verify_password
from app.schemas.auth import UserOut
from app.schemas.common import InputModel, MessageResponse
from app.services.export_service import EXPORT_DIR

router = APIRouter(prefix="/users", tags=["users"])


class ProfileUpdate(InputModel):
    full_name: str | None = Field(default=None, min_length=2, max_length=150)
    avatar_url: str | None = Field(default=None, pattern="^https?://", max_length=2000)
    timezone: str | None = Field(default=None, max_length=64)
    locale: str | None = Field(default=None, min_length=2, max_length=20)

    @field_validator("full_name", "timezone", "locale")
    @classmethod
    def not_null(cls, value: str | None) -> str:
        if value is None:
            raise ValueError("Leave the field out to keep it, it cannot be empty")
        return value

    @field_validator("timezone")
    @classmethod
    def known_timezone(cls, value: str) -> str:
        if value not in available_timezones():
            raise ValueError("Unknown time zone")
        return value


class AccountDelete(BaseModel):
    password: str


@router.patch("/me", response_model=UserOut)
def update_me(payload: ProfileUpdate, db: DbSession, user: CurrentUser):
    for key, value in payload.model_dump(exclude_unset=True).items():
        setattr(user, key, value)
    db.commit()
    db.refresh(user)
    return user


@router.delete("/me", response_model=MessageResponse)
def delete_me(payload: AccountDelete, request: Request, db: DbSession, user: CurrentUser):
    attempt_key = (request.client.host if request.client else "", user.email)
    wait = login_limit.start_attempt(attempt_key)
    if wait:
        raise HTTPException(429, "Too many wrong passwords. Try again later.", headers={"Retry-After": str(wait)})
    # 403, not 401: the session is fine and the apps must not try to renew it.
    if not verify_password(payload.password, user.password_hash):
        raise HTTPException(403, "Wrong password")
    login_limit.clear(attempt_key)
    user_id = user.id
    db.delete(user)
    db.commit()
    for folder in (get_settings().storage_dir, EXPORT_DIR):
        shutil.rmtree(folder / str(user_id), ignore_errors=True)
    return MessageResponse(message="Account deleted")
