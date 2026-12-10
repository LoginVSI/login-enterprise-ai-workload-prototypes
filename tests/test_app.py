"""Flask-level tests, run entirely against AI_PROVIDER=mock - no credentials or network needed."""
import pytest

from app.config import Config
from app.inference import InferenceError
from app.server import create_app


def _mock_app():
    config = Config(env={"AI_PROVIDER": "mock", "PORT": "5099"})
    return create_app(config)


def test_index_renders_mock_banner_and_stable_ids():
    client = _mock_app().test_client()
    resp = client.get("/")
    assert resp.status_code == 200
    body = resp.get_data(as_text=True)
    assert "MOCK MODE" in body
    assert 'id="btn-run-doc-summary"' in body
    assert 'id="btn-run-csv-analysis"' in body
    assert 'id="status-doc-summary"' in body
    assert 'id="status-csv-analysis"' in body
    assert 'id="btn-warm-up"' in body


def test_doc_summary_activity_returns_mock_response():
    client = _mock_app().test_client()
    resp = client.post("/api/run/doc-summary", json={})
    assert resp.status_code == 200
    data = resp.get_json()
    assert data["ok"] is True
    assert data["is_mock"] is True
    assert "West" in data["response"]


def test_csv_analysis_activity_returns_mock_response():
    client = _mock_app().test_client()
    resp = client.post("/api/run/csv-analysis", json={})
    data = resp.get_json()
    assert data["ok"] is True
    assert "September" in data["response"]


def test_warm_up_activity_returns_mock_response():
    client = _mock_app().test_client()
    resp = client.post("/api/run/warm-up", json={})
    data = resp.get_json()
    assert data["ok"] is True
    assert "ready" in data["response"].lower()


def test_unknown_activity_returns_404():
    client = _mock_app().test_client()
    resp = client.post("/api/run/does-not-exist", json={})
    assert resp.status_code == 404


def test_custom_prompt_is_accepted():
    client = _mock_app().test_client()
    resp = client.post("/api/run/doc-summary", json={"prompt": "Custom prompt text"})
    assert resp.status_code == 200
    assert resp.get_json()["ok"] is True


def test_connection_test_not_applicable_in_mock_mode():
    client = _mock_app().test_client()
    resp = client.post("/api/test-connection")
    assert resp.status_code == 400


@pytest.mark.parametrize("body", [[], {"prompt": 12}, {"prompt": False}])
def test_malformed_request_does_not_emit_response_timing(body):
    resp = _mock_app().test_client().post("/api/run/doc-summary", json=body)
    assert resp.status_code == 400
    assert "elapsed_seconds" not in resp.get_json()


def test_rejects_untrusted_host_header():
    resp = _mock_app().test_client().get("/", headers={"Host": "rebound.example.com"})
    assert resp.status_code == 400


def test_health_endpoint_redacts_api_key():
    client = _mock_app().test_client()
    resp = client.get("/api/health")
    data = resp.get_json()
    assert "AI_API_KEY" not in str(data)
    assert data["config"]["provider"] == "mock"


class _FailingClient:
    """Stand-in for OpenAICompatibleClient to test the error path without real network calls."""

    def complete(self, *args, **kwargs):
        raise InferenceError("simulated failure - endpoint unreachable")

    def test_connection(self):
        return False, "simulated failure"


def test_activity_failure_returns_502_with_safe_error_message(monkeypatch):
    import app.server as server_module

    monkeypatch.setattr(server_module, "build_client", lambda config: _FailingClient())
    config = Config(env={"AI_PROVIDER": "mock"})
    client = server_module.create_app(config).test_client()

    resp = client.post("/api/run/doc-summary", json={})
    assert resp.status_code == 502
    data = resp.get_json()
    assert data["ok"] is False
    assert "simulated failure" in data["error"]
    assert "elapsed_seconds" not in data
