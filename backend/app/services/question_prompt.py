"""The question-writing prompt. Shared by the quiz service and the fine-tuning data, so both always match."""

from __future__ import annotations

import json

from app.services.quiz_domain import infer_knowledge_profile, question_guidance

SYSTEM_PROMPT = "Generate compact grounded MCQs for backend-owned slots. Return strict JSON only."


def question_task(slot: str, answer: str, evidence: str, language: str) -> dict:
    profile = infer_knowledge_profile(answer_text=answer, evidence_text=evidence)
    return {
        "slot": slot,
        "correct_answer": answer,
        "answer_kind": profile.knowledge_type,
        "domain": profile.domain,
        "guidance": question_guidance(profile),
        "language": language,
        "evidence": evidence,
    }


def question_messages(task_rows: list[dict], difficulty: str, retry_rows: list[dict] | None = None) -> list[dict]:
    retry_block = ""
    if retry_rows:
        retry_block = f"""
These slots are replacements for rejected candidates.
Create a NEW safer question for every listed slot.

RETRY_CONTEXT:
{json.dumps(retry_rows, ensure_ascii=False)}
""".strip()

    expected_slots = [row["slot"] for row in task_rows]
    task_count = len(task_rows)
    output_skeleton = {"items": [{"slot": slot, "q": "question"} for slot in expected_slots]}

    prompt = f"""
Create exactly {task_count} study-question stem item(s).
There is exactly ONE output item for EACH task.

Difficulty: {difficulty}
Use the same language as each task.

TASK_COUNT: {task_count}
REQUIRED_SLOTS:
{json.dumps(expected_slots, ensure_ascii=False)}

TASKS:
{json.dumps(task_rows, ensure_ascii=False)}

{retry_block}

OUTPUT SHAPE FOR THIS REQUEST:
{json.dumps(output_skeleton, ensure_ascii=False)}

STRICT OUTPUT CONTRACT:
- response.items MUST contain exactly {task_count} item(s);
- include every REQUIRED_SLOTS value exactly once;
- preserve each slot exactly as supplied by backend;
- do NOT stop after the first item;
- return ONLY slot and q;
- do NOT return d, distractors, options, evidence IDs,
  answer IDs, correct keys, explanations, or Markdown.

QUESTION-STEM RULES:
- q must be <= 20 words;
- backend already owns the correct answer and all options;
- write q so the backend-owned correct answer answers q directly;
- NEVER copy the full correct answer into q;
- avoid wording that gives away the answer by repeating most
  of its meaningful words;
- use the same language as the task;
- FOLLOW each task's guidance field and answer_kind;
- TERM: ask a natural definition/identification question;
- PERSON: ask WHO and include role/event context;
- DATE: ask WHEN/WHICH YEAR and name the event;
- PLACE: ask WHERE/WHICH PLACE from an explicit geographic fact;
- EVENT: ask WHICH EVENT using a direct identifying fact;
- PROCESS: ask WHICH PROCESS/MECHANISM from explicit evidence;
- NUMERIC: ask for the VALUE and preserve quantity/unit context;
- FORMULA: ask for the formula/expression with explicit context;
- CHEMICAL_FORMULA: ask only when substance->formula mapping is explicit;
- CHEMICAL_EQUATION: ask only when the full reaction is explicit;
- never use context-poor wording such as "sau khi thay đổi",
  "điều này", "nó", or "khi đó" without naming the subject;
- do not ask plural/list questions unless the supplied answer
  contains multiple elements;
- ask only a direct FACT, DEFINITION, or FORMULA question;
- do not ask why, cause, effect, purpose, requirement,
  inference, or multi-step reasoning;
- if a direct question would reveal the answer, write a
  source-grounded fill-in-the-blank stem instead.
""".strip()

    return [
        {"role": "system", "content": SYSTEM_PROMPT},
        {"role": "user", "content": prompt},
    ]
