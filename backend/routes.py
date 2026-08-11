"""HTTP API routes for authentication and symptom triage."""

from __future__ import annotations

import sqlite3

from flask import Blueprint, g, jsonify, request

from ai_service import assess_symptoms, generate_interactive_triage_step
from auth import create_access_token, hash_password, require_auth, verify_password
from models import (
    create_assessment,
    create_user,
    get_assessment,
    get_user_by_email,
    list_assessments,
    public_user,
)

api = Blueprint("api", __name__, url_prefix="/api")


def _json_body() -> dict:
    body = request.get_json(silent=True)
    if not isinstance(body, dict):
        raise ValueError("Request body must be a JSON object.")
    return body


@api.post("/auth/register")
def register():
    try:
        body = _json_body()
        full_name = str(body.get("full_name", "")).strip()
        email = str(body.get("email", "")).strip()
        password = str(body.get("password", ""))
        if len(full_name) < 2 or "@" not in email or len(password) < 8:
            return jsonify(error="Provide a name, valid email, and password of at least 8 characters."), 400
        user = create_user(full_name, email, hash_password(password))
    except ValueError as error:
        return jsonify(error=str(error)), 400
    except sqlite3.IntegrityError:
        return jsonify(error="An account with this email already exists."), 409
    return jsonify(user=public_user(user), access_token=create_access_token(user["id"])), 201


@api.post("/auth/login")
def login():
    try:
        body = _json_body()
    except ValueError as error:
        return jsonify(error=str(error)), 400
    user = get_user_by_email(str(body.get("email", "")))
    if user is None or not verify_password(user["password_hash"], str(body.get("password", ""))):
        return jsonify(error="Invalid email or password."), 401
    return jsonify(user=public_user(user), access_token=create_access_token(user["id"]))


@api.get("/auth/me")
@require_auth
def me():
    return jsonify(user=public_user(g.current_user))


@api.post("/triage")
@require_auth
def triage():
    try:
        body = _json_body()
        symptoms = str(body.get("symptoms", "")).strip()
        if len(symptoms) < 3:
            return jsonify(error="Please provide symptoms in at least 3 characters."), 400
        if body.get("age") is not None:
            body["age"] = int(body["age"])
            if not 0 < body["age"] < 130:
                return jsonify(error="Age must be between 1 and 129."), 400
        body["symptoms"] = symptoms
        result = assess_symptoms(body)
        assessment = create_assessment(g.current_user["id"], body, result)
        return jsonify(assessment=assessment), 201
    except (ValueError, TypeError) as error:
        return jsonify(error=str(error)), 400


@api.post("/triage/interactive")
@require_auth
def triage_interactive():
    """
    Guided interactive AI symptom triage.
    Asks between 3 and 5 relevant follow-up questions.
    Only stores the final completed assessment in SQLite history.
    """
    try:
        body = _json_body()
        symptoms = str(body.get("symptoms", "")).strip()
        if len(symptoms) < 3:
            return jsonify(error="Please provide symptoms in at least 3 characters."), 400
        if body.get("age") is not None:
            body["age"] = int(body["age"])
            if not 0 < body["age"] < 130:
                return jsonify(error="Age must be between 1 and 129."), 400
        body["symptoms"] = symptoms

        step_output = generate_interactive_triage_step(body)

        if step_output.get("is_complete"):
            result = step_output["assessment_result"]
            assessment = create_assessment(g.current_user["id"], body, result)
            return jsonify(is_complete=True, assessment=assessment), 201

        return jsonify(
            is_complete=False,
            question=step_output["question"],
            options=step_output["options"],
            question_number=step_output["question_number"],
            max_questions=step_output["max_questions"],
        ), 200
    except (ValueError, TypeError) as error:
        return jsonify(error=str(error)), 400


@api.get("/triage/history")
@require_auth
def triage_history():
    return jsonify(assessments=list_assessments(g.current_user["id"]))


@api.get("/triage/<int:assessment_id>")
@require_auth
def triage_detail(assessment_id: int):
    assessment = get_assessment(assessment_id, g.current_user["id"])
    if assessment is None:
        return jsonify(error="Assessment not found."), 404
    return jsonify(assessment=assessment)
