"""Flask app for the AI Knowledge Worker research prototype.

Serves one page with three activities (warm-up, document summary, spreadsheet analysis) backed
by an OpenAI-compatible inference client. The same app code runs the hosted and local variants -
only environment configuration (app.config.Config) differs between them.
"""
import csv
import io
import logging
import os
import uuid

from flask import Flask, jsonify, render_template, request
from werkzeug.wsgi import get_host

from .config import Config
from .inference import InferenceError, build_client

logger = logging.getLogger(__name__)

DEFAULT_DOC_PROMPT = (
    "Summarize this operations report in 5 bullet points focused on: delivery performance by "
    "region, the biggest driver of the South region's return rate, and the top priority for "
    "next quarter."
)
DEFAULT_CSV_PROMPT = (
    "Analyze this regional sales data. Identify the overall trend across regions, name any "
    "region with on-time delivery below the 96% target, and call out any one-month exceptions "
    "that look different from the surrounding trend."
)
SYSTEM_PROMPT = (
    "You are a business operations analyst assistant. Be concise and factual, and only use "
    "information supplied in the user's message."
)

_ACTIVITIES = ("warm-up", "doc-summary", "csv-analysis")


def create_app(config=None):
    app = Flask(__name__)
    config = config or Config()
    client = build_client(config)
    doc_text, csv_text = _read_data_files()
    app.ai_config = config

    logger.info("AI Knowledge Worker starting: %s", config.redacted())

    @app.before_request
    def require_loopback_host():
        # Prevent a browser from reaching the loopback service via a rebound public hostname.
        get_host(request.environ, trusted_hosts=["127.0.0.1", "localhost"])

    @app.get("/")
    def index():
        return render_template(
            "index.html",
            provider=config.provider,
            model=config.model,
            base_url_host=config.endpoint_host,
            doc_text=doc_text,
            csv_rows=_parse_csv(csv_text),
            default_doc_prompt=DEFAULT_DOC_PROMPT,
            default_csv_prompt=DEFAULT_CSV_PROMPT,
            is_mock=(config.provider == "mock"),
            show_connection_test=(config.provider == "hosted"),
        )

    @app.get("/api/health")
    def health():
        return jsonify({"status": "ok", "config": config.redacted()})

    @app.post("/api/test-connection")
    def test_connection():
        if config.provider != "hosted":
            return jsonify({
                "ok": False,
                "message": "Connection test only applies to the hosted provider.",
            }), 400
        if not request.is_json:
            return jsonify({"ok": False, "message": "Expected a JSON request."}), 415
        ok, message = client.test_connection()
        return jsonify({"ok": ok, "message": message})

    @app.post("/api/run/<activity>")
    def run_activity(activity):
        if activity not in _ACTIVITIES:
            return jsonify({"ok": False, "error": "Unknown activity."}), 404

        body = request.get_json(silent=True)
        if not isinstance(body, dict) or not isinstance(body.get("prompt", ""), str):
            return jsonify({"ok": False, "error": "Expected a JSON object with a text prompt."}), 400
        prompt = body.get("prompt", "").strip()
        run_id = uuid.uuid4().hex[:8]

        if activity == "warm-up":
            source_text = ""
            prompt = prompt or "Reply with the single word: ready."
        elif activity == "doc-summary":
            source_text = doc_text
            prompt = prompt or DEFAULT_DOC_PROMPT
        else:
            source_text = csv_text
            prompt = prompt or DEFAULT_CSV_PROMPT

        user_prompt = f"{prompt}\n\n---\n{source_text}" if source_text else prompt

        try:
            result = client.complete(SYSTEM_PROMPT, user_prompt, activity=activity)
        except InferenceError as exc:
            logger.warning("Activity '%s' (run %s) failed: %s", activity, run_id, exc)
            return jsonify({"ok": False, "run_id": run_id, "error": str(exc)}), 502

        return jsonify({
            "ok": True,
            "run_id": run_id,
            "activity": activity,
            "response": result.text,
            "elapsed_seconds": round(result.elapsed_seconds, 3),
            "is_mock": config.provider == "mock",
        })

    return app


def _read_data_files():
    data_dir = os.path.join(os.path.dirname(__file__), "data")
    with open(os.path.join(data_dir, "operations_report.md"), encoding="utf-8") as f:
        doc_text = f.read()
    with open(os.path.join(data_dir, "regional_sales.csv"), encoding="utf-8") as f:
        csv_text = f.read()
    return doc_text, csv_text


def _parse_csv(csv_text):
    reader = csv.DictReader(io.StringIO(csv_text))
    return list(reader)


def main():
    app = create_app()
    app.run(host="127.0.0.1", port=app.ai_config.port, debug=False, use_reloader=False)


if __name__ == "__main__":
    main()
