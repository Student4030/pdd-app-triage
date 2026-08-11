"""SQLite connection and schema management."""

from __future__ import annotations

import sqlite3

from flask import current_app, g


SCHEMA = """
CREATE TABLE IF NOT EXISTS users (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    full_name TEXT NOT NULL,
    email TEXT NOT NULL UNIQUE COLLATE NOCASE,
    password_hash TEXT NOT NULL,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS triage_assessments (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id INTEGER NOT NULL,
    symptoms TEXT NOT NULL,
    duration TEXT,
    age INTEGER,
    biological_sex TEXT,
    medical_history TEXT,
    urgency TEXT NOT NULL,
    summary TEXT NOT NULL,
    advice TEXT NOT NULL,
    red_flags TEXT NOT NULL DEFAULT '[]',
    source TEXT NOT NULL,
    possible_conditions TEXT NOT NULL DEFAULT '[]',
    clinical_reasoning TEXT NOT NULL DEFAULT '',
    confidence_level TEXT NOT NULL DEFAULT 'Medium',
    home_care_advice TEXT NOT NULL DEFAULT '',
    next_steps TEXT NOT NULL DEFAULT '',
    when_to_consult_doctor TEXT NOT NULL DEFAULT '',
    when_emergency_required TEXT NOT NULL DEFAULT '',
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_triage_user_created
ON triage_assessments (user_id, created_at DESC);
"""


def get_db() -> sqlite3.Connection:
    """Return the request-scoped SQLite connection."""
    if "db" not in g:
        connection = sqlite3.connect(current_app.config["DATABASE_PATH"])
        connection.row_factory = sqlite3.Row
        connection.execute("PRAGMA foreign_keys = ON")
        g.db = connection
    return g.db


def close_db(_error: BaseException | None = None) -> None:
    connection = g.pop("db", None)
    if connection is not None:
        connection.close()


def init_db() -> None:
    """Create the database tables and apply column migrations if needed."""
    db = get_db()
    db.executescript(SCHEMA)
    
    # Ensure existing SQLite tables are seamlessly upgraded with new columns
    cursor = db.execute("PRAGMA table_info(triage_assessments)")
    existing_columns = {row["name"] for row in cursor.fetchall()}
    
    new_columns = {
        "possible_conditions": "TEXT NOT NULL DEFAULT '[]'",
        "clinical_reasoning": "TEXT NOT NULL DEFAULT ''",
        "confidence_level": "TEXT NOT NULL DEFAULT 'Medium'",
        "home_care_advice": "TEXT NOT NULL DEFAULT ''",
        "next_steps": "TEXT NOT NULL DEFAULT ''",
        "when_to_consult_doctor": "TEXT NOT NULL DEFAULT ''",
        "when_emergency_required": "TEXT NOT NULL DEFAULT ''",
    }
    
    for col_name, col_type in new_columns.items():
        if col_name not in existing_columns:
            db.execute(f"ALTER TABLE triage_assessments ADD COLUMN {col_name} {col_type}")
            
    db.commit()


def init_app(app) -> None:
    app.teardown_appcontext(close_db)
    with app.app_context():
        init_db()
