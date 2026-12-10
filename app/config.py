"""Environment-driven configuration for the AI Knowledge Worker prototype.

Reads configuration from environment variables only - no secrets are ever hardcoded here.
Supports three providers:
  - "hosted": any OpenAI-compatible endpoint (Nutanix Enterprise AI, other private/external hosting).
  - "local": Ollama's OpenAI-compatible endpoint, running on the same desktop/VM. Refuses
             non-loopback URLs. Configure the Ollama server itself for local-only inference.
  - "mock":  canned responses for demos and automated tests. Never used by the LE scripts.
"""
import math
import os
from urllib.parse import urlsplit


class ConfigError(ValueError):
    """Raised when required configuration is missing or invalid."""


class Config:
    def __init__(self, env=None):
        env = env if env is not None else os.environ

        self.provider = env.get("AI_PROVIDER", "").strip().lower()
        if self.provider not in ("hosted", "local", "mock"):
            raise ConfigError(
                "Set AI_PROVIDER explicitly to hosted, local, or mock."
            )

        self.model = (env.get("AI_MODEL", "") or "").strip()
        try:
            self.request_timeout = float(env.get("AI_REQUEST_TIMEOUT", "60"))
            self.port = int(env.get("PORT", "5000"))
        except ValueError as exc:
            raise ConfigError("Invalid request timeout or port.") from exc
        if not math.isfinite(self.request_timeout) or not 0 < self.request_timeout <= 120:
            raise ConfigError("AI_REQUEST_TIMEOUT must be greater than 0 and at most 120 seconds.")
        if not 1 <= self.port <= 65535:
            raise ConfigError("PORT must be between 1 and 65535.")
        self.ca_bundle = (env.get("AI_CA_BUNDLE", "") or "").strip() or None

        if self.provider == "hosted":
            self.base_url = (env.get("AI_BASE_URL", "") or "").strip()
            self.api_key = (env.get("AI_API_KEY", "") or "").strip()
            if not self.base_url:
                raise ConfigError("AI_BASE_URL is required when AI_PROVIDER=hosted")
            if not self.model:
                raise ConfigError("AI_MODEL is required when AI_PROVIDER=hosted")
            self.endpoint_host = _endpoint_host(self.base_url, ("https",))
        elif self.provider == "local":
            self.base_url = (env.get("AI_BASE_URL", "http://localhost:11434/v1") or "").strip()
            self.endpoint_host = _endpoint_host(self.base_url, ("http", "https"))
            if self.endpoint_host not in ("localhost", "127.0.0.1", "::1"):
                raise ConfigError(
                    "AI_PROVIDER=local requires a loopback AI_BASE_URL (localhost/127.0.0.1/::1)."
                )
            # Ollama ignores the key value, but the OpenAI SDK requires a non-empty string.
            self.api_key = "ollama"
            if not self.model:
                self.model = "llama3.2:1b"
            if self.model.lower().endswith(("-cloud", ":cloud")):
                raise ConfigError("Choose a locally installed Ollama model without a cloud tag.")
        else:  # mock
            self.base_url = "mock://local"
            self.endpoint_host = "local"
            self.api_key = ""
            self.model = self.model or "mock-model"

    def redacted(self):
        """Safe-to-log summary of the active configuration. Never includes the API key."""
        return {
            "provider": self.provider,
            "endpoint_host": self.endpoint_host,
            "model": self.model,
            "request_timeout_seconds": self.request_timeout,
            "custom_ca_bundle": bool(self.ca_bundle),
            "api_key_set": bool(self.api_key) if self.provider == "hosted" else None,
        }


def _endpoint_host(url, schemes):
    try:
        endpoint = urlsplit(url)
        port = endpoint.port  # Also reject malformed/out-of-range ports.
        if (
            endpoint.scheme in schemes and endpoint.hostname and port != 0
            and endpoint.username is None and not endpoint.query and not endpoint.fragment
            and not any(char.isspace() or char == "\\" for char in url)
        ):
            return endpoint.hostname.lower()
    except ValueError:
        pass
    raise ConfigError(
        f"AI_BASE_URL must use {' or '.join(schemes)} with a host and no credentials, query or fragment."
    )
