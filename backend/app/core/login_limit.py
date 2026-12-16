from __future__ import annotations

import time
from threading import Lock

MAX_FAILURES = 5
WINDOW_SECONDS = 15 * 60
_MAX_KEYS = 10_000

# shortcut: counted in this process and per address + e-mail, move to the database when the API
# runs with several workers or must stop one address from trying many accounts
_attempts: dict[tuple[str, str], list[float]] = {}
_lock = Lock()


def start_attempt(key: tuple[str, str]) -> int:
    """Count a sign-in attempt. Returns the seconds to wait, 0 when it may go on.

    Counting before the password check keeps parallel guesses inside the limit.
    """
    now = time.monotonic()
    with _lock:
        if len(_attempts) >= _MAX_KEYS:
            for old in [k for k, times in _attempts.items() if now - times[-1] >= WINDOW_SECONDS]:
                del _attempts[old]
        recent = [t for t in _attempts.get(key, []) if now - t < WINDOW_SECONDS]
        if len(recent) >= MAX_FAILURES:
            return int(WINDOW_SECONDS - (now - recent[0])) + 1
        _attempts[key] = [*recent, now]
        return 0


def clear(key: tuple[str, str]) -> None:
    with _lock:
        _attempts.pop(key, None)
