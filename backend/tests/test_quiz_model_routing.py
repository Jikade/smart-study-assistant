import json

import httpx
import pytest

from app.services import ai_provider

MESSAGES = [{"role": "user", "content": "x"}]


@pytest.mark.parametrize("base_url", ["http://localhost:11434/v1", "http://192.168.1.20:8000/v1"])
@pytest.mark.parametrize(("quiz_model", "used"), [("question-writer", "question-writer"), ("", "chat"), (None, "chat")])
def test_quiz_model_is_used_when_set(monkeypatch, base_url, quiz_model, used):
    sent = []

    def reply(request):
        sent.append(json.loads(request.content)["model"])
        message = {"content": "{}"}
        return httpx.Response(200, json={"message": message, "choices": [{"message": message}]})

    client = httpx.Client
    monkeypatch.setattr(ai_provider.httpx, "Client", lambda **_: client(transport=httpx.MockTransport(reply)))
    monkeypatch.setattr(ai_provider.settings, "ai_base_url", base_url)
    monkeypatch.setattr(ai_provider.settings, "ai_chat_model", "chat")
    ai_provider.OpenAICompatibleProvider().chat(MESSAGES, json_mode=True, model=quiz_model)
    assert sent == [used]
