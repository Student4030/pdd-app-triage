"""Password and signed bearer-token utilities."""

from __future__ import annotations

from functools import wraps

from flask import current_app, g, jsonify, request
from itsdangerous import BadSignature, SignatureExpired, URLSafeTimedSerializer
from werkzeug.security import check_password_hash, generate_password_hash

from models import get_user_by_id


def hash_password(password: str) -> str:
    return generate_password_hash(password)


def verify_password(password_hash: str, password: str) -> bool:
    return check_password_hash(password_hash, password)


def _serializer() -> URLSafeTimedSerializer:
    return URLSafeTimedSerializer(current_app.config["SECRET_KEY"], salt="ai-triage-auth")


def create_access_token(user_id: int) -> str:
    return _serializer().dumps({"user_id": user_id})


def require_auth(view):
    @wraps(view)
    def wrapped(*args, **kwargs):
        header = request.headers.get("Authorization", "")
        if not header.startswith("Bearer "):
            return jsonify(error="Authentication required."), 401
        token = header.removeprefix("Bearer ").strip()
        try:
            payload = _serializer().loads(
                token, max_age=current_app.config["TOKEN_MAX_AGE_SECONDS"]
            )
            user = get_user_by_id(int(payload["user_id"]))
        except (BadSignature, SignatureExpired, KeyError, ValueError, TypeError):
            return jsonify(error="Invalid or expired access token."), 401
        if user is None:
            return jsonify(error="User account was not found."), 401
        g.current_user = user
        return view(*args, **kwargs)

    return wrapped
