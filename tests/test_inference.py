"""Unit tests for configuration validation, credential redaction, and client selection."""
import httpx
import pytest

from app.config import Config, ConfigError
from app.inference import InferenceError, MockInferenceClient, OpenAICompatibleClient, build_client


def test_hosted_requires_base_url_and_model():
    with pytest.raises(ConfigError):
        Config(env={"AI_PROVIDER": "hosted", "AI_MODEL": "x"})
    with pytest.raises(ConfigError):
        Config(env={"AI_PROVIDER": "hosted", "AI_BASE_URL": "https://x/v1"})


def test_local_refuses_non_loopback_endpoint():
    with pytest.raises(ConfigError):
        Config(env={"AI_PROVIDER": "local", "AI_BASE_URL": "https://not-local.example.com/v1"})


def test_local_defaults_to_documented_ollama_endpoint_and_model():
    config = Config(env={"AI_PROVIDER": "local"})
    assert config.base_url == "http://localhost:11434/v1"
    assert config.model


def test_invalid_provider_rejected():
    with pytest.raises(ConfigError):
        Config(env={"AI_PROVIDER": "not-a-real-provider"})


def test_mock_must_be_explicitly_selected():
    with pytest.raises(ConfigError):
        Config(env={})


@pytest.mark.parametrize("url", [
    "http://example.com/v1",
    "https://user:secret@example.com/v1",
    "https://example.com/v1?token=secret",
])
def test_hosted_rejects_cleartext_and_credentials_in_url(url):
    with pytest.raises(ConfigError) as error:
        Config(env={"AI_PROVIDER": "hosted", "AI_BASE_URL": url, "AI_MODEL": "m"})
    assert "secret" not in str(error.value)


@pytest.mark.parametrize("model", ["example:cloud", "example:large-cloud"])
def test_local_rejects_cloud_model_tags(model):
    with pytest.raises(ConfigError):
        Config(env={"AI_PROVIDER": "local", "AI_MODEL": model})


def test_redacted_never_contains_api_key_value():
    config = Config(env={
        "AI_PROVIDER": "hosted",
        "AI_BASE_URL": "https://example.com/v1",
        "AI_MODEL": "m",
        "AI_API_KEY": "super-secret-value",
    })
    assert "super-secret-value" not in str(config.redacted())
    assert config.redacted()["api_key_set"] is True


def test_ca_bundle_path_is_configurable_and_off_by_default():
    base_config = Config(env={
        "AI_PROVIDER": "hosted", "AI_BASE_URL": "https://example.com/v1",
        "AI_MODEL": "m", "AI_API_KEY": "k",
    })
    assert base_config.ca_bundle is None  # TLS verification uses the default trust store

    with_bundle = Config(env={
        "AI_PROVIDER": "hosted", "AI_BASE_URL": "https://example.com/v1",
        "AI_MODEL": "m", "AI_API_KEY": "k", "AI_CA_BUNDLE": "C:\\certs\\enterprise-ca.pem",
    })
    assert with_bundle.ca_bundle == "C:\\certs\\enterprise-ca.pem"


def test_build_client_selects_mock_implementation():
    config = Config(env={"AI_PROVIDER": "mock"})
    assert isinstance(build_client(config), MockInferenceClient)


def test_build_client_selects_openai_compatible_implementation_for_hosted_and_local():
    hosted = Config(env={
        "AI_PROVIDER": "hosted", "AI_BASE_URL": "https://example.com/v1",
        "AI_MODEL": "m", "AI_API_KEY": "k",
    })
    local = Config(env={"AI_PROVIDER": "local"})
    assert isinstance(build_client(hosted), OpenAICompatibleClient)
    assert isinstance(build_client(local), OpenAICompatibleClient)


def test_mock_client_responds_per_activity_without_network_access():
    config = Config(env={"AI_PROVIDER": "mock"})
    client = build_client(config)
    doc_result = client.complete("system", "user", activity="doc-summary")
    csv_result = client.complete("system", "user", activity="csv-analysis")
    assert "MOCK" in doc_result.text
    assert "MOCK" in csv_result.text
    assert doc_result.text != csv_result.text


@pytest.mark.parametrize("failure", ["redirect", "timeout", "empty"])
def test_local_completion_fails_without_redirect_or_retry(monkeypatch, failure):
    real_client = httpx.Client
    calls = []

    def respond(request):
        calls.append(str(request.url))
        if failure == "timeout":
            raise httpx.ReadTimeout("simulated", request=request)
        if failure == "redirect":
            return httpx.Response(307, headers={"Location": "https://external.example/v1"})
        return httpx.Response(200, json={"choices": []})

    class ClientWithMockTransport(real_client):
        def __init__(self, **kwargs):
            assert kwargs["trust_env"] is False
            assert kwargs["follow_redirects"] is False
            super().__init__(transport=httpx.MockTransport(respond), **kwargs)

    monkeypatch.setattr(httpx, "Client", ClientWithMockTransport)
    client = build_client(Config(env={"AI_PROVIDER": "local"}))
    with pytest.raises(InferenceError):
        client.complete("system", "user")
    assert calls == ["http://localhost:11434/v1/chat/completions"]
