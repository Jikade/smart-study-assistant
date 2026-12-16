"""Skill-agnostic knowledge tracing: features and numpy inference.

Imported by both the backend and ai/knowledge_tracing, so training and serving
cannot drift apart. Depends on numpy only.
"""

from __future__ import annotations

from collections.abc import Hashable, Iterable, Sequence
from math import log1p
from pathlib import Path
from typing import NamedTuple

import numpy as np

MAX_HISTORY = 400

FEATURE_NAMES = (
    "skill_attempts",
    "skill_correct_rate",
    "skill_last_result",
    "skill_hours_since_practice",
    "total_attempts",
    "overall_correct_rate",
)


class Interaction(NamedTuple):
    skill: Hashable
    correct: bool
    hours: float
    # Answers submitted together share a group and must not see each other.
    group: Hashable


class _History:
    def __init__(self) -> None:
        self.skills: dict[Hashable, tuple[int, int, bool, float]] = {}
        self.total = 0
        self.correct = 0

    def query(self, skill: Hashable, hours: float) -> list[float]:
        attempts, correct, last, last_hours = self.skills.get(skill, (0, 0, False, hours))
        return [
            log1p(attempts) / 5,
            (correct + 1) / (attempts + 2),
            0.0 if attempts == 0 else (1.0 if last else -1.0),
            log1p(max(0.0, hours - last_hours)) / 10,
            log1p(self.total) / 5,
            (self.correct + 1) / (self.total + 2),
        ]

    def record(self, item: Interaction) -> None:
        attempts, correct, _, _ = self.skills.get(item.skill, (0, 0, False, 0.0))
        self.skills[item.skill] = (attempts + 1, correct + item.correct, item.correct, item.hours)
        self.total += 1
        self.correct += item.correct


def _replay(items: Sequence[Interaction]) -> tuple[_History, list[list[float]], list[int]]:
    history = _History()
    queries: list[list[float]] = []
    contexts: list[int] = []
    start = 0
    while start < len(items):
        end = start
        while end < len(items) and items[end].group == items[start].group:
            end += 1
        for item in items[start:end]:
            queries.append(history.query(item.skill, item.hours))
            contexts.append(start)
        for item in items[start:end]:
            history.record(item)
        start = end
    return history, queries, contexts


def sequence_features(items: Sequence[Interaction]) -> tuple[np.ndarray, np.ndarray]:
    """Per answer: its features, and how many earlier answers were already known."""
    _, queries, contexts = _replay(items)
    return (
        np.asarray(queries, dtype=np.float32).reshape(-1, len(FEATURE_NAMES)),
        np.asarray(contexts, dtype=np.int64),
    )


def encoder_inputs(queries: np.ndarray, correct: np.ndarray) -> np.ndarray:
    result = np.where(correct, 1.0, -1.0).astype(np.float32)[:, None]
    return np.concatenate([result, queries], axis=1)


def _sigmoid(x: np.ndarray) -> np.ndarray:
    return 1.0 / (1.0 + np.exp(-x))


class KTModel:
    """Numpy forward pass of the PyTorch GRU exported by train.py."""

    def __init__(self, path: Path) -> None:
        with np.load(path, allow_pickle=False) as data:
            if tuple(data["feature_names"].tolist()) != FEATURE_NAMES:
                raise ValueError(f"{path} was trained with different features; retrain it")
            self.w = {name: data[name] for name in data.files}

    def hidden_states(self, inputs: np.ndarray) -> np.ndarray:
        """States after 0, 1, ..., len(inputs) answers."""
        w = self.w
        h = np.zeros(w["gru.weight_hh_l0"].shape[1], dtype=np.float32)
        states = [h]
        from_input = inputs @ w["gru.weight_ih_l0"].T + w["gru.bias_ih_l0"]
        for x in from_input:
            xr, xz, xn = np.split(x, 3)
            hr, hz, hn = np.split(w["gru.weight_hh_l0"] @ h + w["gru.bias_hh_l0"], 3)
            z = _sigmoid(xz + hz)
            h = (1 - z) * np.tanh(xn + _sigmoid(xr + hr) * hn) + z * h
            states.append(h)
        return np.stack(states)

    def head(self, states: np.ndarray, queries: np.ndarray) -> np.ndarray:
        w = self.w
        x = np.concatenate([states, queries], axis=1)
        x = np.maximum(0.0, x @ w["head.0.weight"].T + w["head.0.bias"])
        return _sigmoid(x @ w["head.2.weight"].T + w["head.2.bias"])[:, 0]

    def predict(
        self,
        items: Sequence[Interaction],
        skills: Iterable[Hashable],
        now_hours: float,
    ) -> dict[Hashable, float]:
        """Probability of answering the next question of each skill correctly."""
        skills = list(skills)
        if not skills:
            return {}
        items = items[-MAX_HISTORY:]
        history, queries, _ = _replay(items)
        inputs = encoder_inputs(
            np.asarray(queries, dtype=np.float32).reshape(-1, len(FEATURE_NAMES)),
            np.array([item.correct for item in items], dtype=bool),
        )
        state = self.hidden_states(inputs)[-1]
        now = np.array([history.query(skill, now_hours) for skill in skills], dtype=np.float32)
        probabilities = self.head(np.tile(state, (len(skills), 1)), now)
        return dict(zip(skills, probabilities.tolist()))
