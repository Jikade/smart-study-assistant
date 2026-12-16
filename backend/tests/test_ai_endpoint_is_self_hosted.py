import pytest
from pydantic import ValidationError

from app.core.config import Settings


@pytest.mark.parametrize("url", [
    "http://localhost:11434/v1", "http://127.0.0.1:11434/v1", "http://[::1]:11434/v1",
    "http://ollama:11434/v1", "http://192.168.1.20:8000/v1", "http://host.docker.internal:11434/v1",
])
def test_self_hosted_endpoints_are_accepted(url):
    assert Settings(_env_file=None, AI_BASE_URL=url).ai_base_url == url


@pytest.mark.parametrize("url", [
    "https://api.openai.com/v1", "https://generativelanguage.googleapis.com/v1beta/openai", "https://8.8.8.8/v1",
    "http://localhost@api.openai.com/v1", "http://localhost.evil.com/v1", "api.openai.com/v1", "",
])
def test_hosted_endpoints_are_rejected(url):
    with pytest.raises(ValidationError):
        Settings(_env_file=None, AI_BASE_URL=url)
