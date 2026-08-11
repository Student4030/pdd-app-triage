"""Persistence helpers and response serializers for application entities."""

from __future__ import annotations

import json
import sqlite3
from typing import Any

from database import get_db


def create_user(full_name: str, email: str, password_hash: str) -> dict[str, Any]:
    db = get_db()
    cursor = db.execute(
        "INSERT INTO users (full_name, email, password_hash) VALUES (?, ?, ?)",
        (full_name, email.lower().strip(), password_hash),
    )
    db.commit()
    return get_user_by_id(cursor.lastrowid)


def get_user_by_email(email: str) -> dict[str, Any] | None:
    row = get_db().execute(
        "SELECT * FROM users WHERE email = ?", (email.lower().strip(),)
    ).fetchone()
    return dict(row) if row else None


def get_user_by_id(user_id: int) -> dict[str, Any] | None:
    row = get_db().execute("SELECT * FROM users WHERE id = ?", (user_id,)).fetchone()
    return dict(row) if row else None


def public_user(user: dict[str, Any]) -> dict[str, Any]:
    return {key: user[key] for key in ("id", "full_name", "email", "created_at")}


def create_assessment(user_id: int, payload: dict[str, Any], result: dict[str, Any]) -> dict[str, Any]:
    db = get_db()
    cursor = db.execute(
        """
        INSERT INTO triage_assessments
        (user_id, symptoms, duration, age, biological_sex, medical_history,
         urgency, summary, advice, red_flags, source,
         possible_conditions, clinical_reasoning, confidence_level,
         home_care_advice, next_steps, when_to_consult_doctor, when_emergency_required)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        (
            user_id,
            payload["symptoms"],
            payload.get("duration"),
            payload.get("age"),
            payload.get("biological_sex"),
            payload.get("medical_history"),
            result["urgency"],
            result["summary"],
            result["advice"],
            json.dumps(result.get("red_flags", [])),
            result.get("source", "gemini"),
            json.dumps(result.get("possible_conditions", [])),
            result.get("clinical_reasoning", ""),
            result.get("confidence_level", "Medium"),
            result.get("home_care_advice", ""),
            result.get("next_steps", ""),
            result.get("when_to_consult_doctor", ""),
            result.get("when_emergency_required", ""),
        ),
    )
    db.commit()
    return get_assessment(cursor.lastrowid, user_id)


def _serialize_assessment(row: sqlite3.Row) -> dict[str, Any]:
    item = dict(row)
    try:
        item["red_flags"] = json.loads(item.get("red_flags") or "[]")
    except (json.JSONDecodeError, TypeError):
        item["red_flags"] = []

    try:
        item["possible_conditions"] = json.loads(item.get("possible_conditions") or "[]")
    except (json.JSONDecodeError, TypeError):
        item["possible_conditions"] = []

    # Ensure default values for existing/null fields
    item["clinical_reasoning"] = item.get("clinical_reasoning") or ""
    item["confidence_level"] = item.get("confidence_level") or "Medium"
    item["home_care_advice"] = item.get("home_care_advice") or ""
    item["next_steps"] = item.get("next_steps") or ""
    item["when_to_consult_doctor"] = item.get("when_to_consult_doctor") or ""
    item["when_emergency_required"] = item.get("when_emergency_required") or ""
    item["disclaimer"] = (
        "This preliminary assessment is generated for informational and triage routing purposes only and "
        "is not a definitive medical diagnosis. Always consult a qualified healthcare professional."
    )
    return item


def get_assessment(assessment_id: int, user_id: int) -> dict[str, Any] | None:
    row = get_db().execute(
        "SELECT * FROM triage_assessments WHERE id = ? AND user_id = ?",
        (assessment_id, user_id),
    ).fetchone()
    return _serialize_assessment(row) if row else None


def list_assessments(user_id: int) -> list[dict[str, Any]]:
    rows = get_db().execute(
        "SELECT * FROM triage_assessments WHERE user_id = ? ORDER BY created_at DESC, id DESC",
        (user_id,),
    ).fetchall()
    return [_serialize_assessment(row) for row in rows]
