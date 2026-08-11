"""Runnable entry point for the AI Symptom Triage System API."""

from __future__ import annotations

from flask import Flask, jsonify
from flask_cors import CORS

from config import Config
from database import init_app as init_database
from routes import api


def create_app(test_config: dict | None = None) -> Flask:
    app = Flask(__name__)
    app.config.from_object(Config)
    if test_config:
        app.config.update(test_config)

    CORS(app, resources={r"/api/*": {"origins": "*"}})
    init_database(app)
    app.register_blueprint(api)

    @app.get("/health")
    def health_check():
        return jsonify(status="ok", service="AI Symptom Triage System API")

    @app.errorhandler(404)
    def not_found(_error):
        return jsonify(error="Endpoint not found."), 404

    return app


app = create_app()


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=True)
