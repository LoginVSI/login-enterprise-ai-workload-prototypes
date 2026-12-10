"""OpenAI-compatible inference client, shared by the hosted and local variants.

Both variants use the identical client code path - only base_url/api_key/model (from
app.config.Config) differ. TLS certificate verification is always enabled; an optional
AI_CA_BUNDLE path lets the underlying HTTP client trust an enterprise CA without disabling
verification.
"""
import logging
import ssl
import time

import httpx
from openai import (
    APIConnectionError,
    APIStatusError,
    APITimeoutError,
    AuthenticationError,
    OpenAI,
)

logger = logging.getLogger(__name__)


def _remove_authorization(request):
    request.headers.pop("Authorization", None)


class InferenceError(Exception):
    """Raised when an inference call fails. Message text is safe to log/display (no secrets)."""


class InferenceResult:
    def __init__(self, text, elapsed_seconds):
        self.text = text
        self.elapsed_seconds = elapsed_seconds


class OpenAICompatibleClient:
    """Thin wrapper around the official OpenAI SDK pointed at a custom base_url."""

    def __init__(self, config):
        self._config = config
        http_client = httpx.Client(
            timeout=config.request_timeout,
            verify=ssl.create_default_context(cafile=config.ca_bundle) if config.ca_bundle else True,
            trust_env=config.provider != "local",
            follow_redirects=False,
            event_hooks={"request": [_remove_authorization]} if not config.api_key else None,
        )
        self._client = OpenAI(
            base_url=config.base_url,
            api_key=config.api_key or "unused",
            http_client=http_client,
            timeout=config.request_timeout,
            max_retries=0,
        )

    def complete(self, system_prompt, user_prompt, activity=None):
        start = time.monotonic()
        try:
            response = self._client.chat.completions.create(
                model=self._config.model,
                messages=[
                    {"role": "system", "content": system_prompt},
                    {"role": "user", "content": user_prompt},
                ],
                temperature=0.2,
            )
        except AuthenticationError as exc:
            raise InferenceError("Authentication failed - check the configured API key.") from exc
        except APITimeoutError as exc:
            raise InferenceError(f"Request timed out after {self._config.request_timeout}s.") from exc
        except APIConnectionError as exc:
            raise InferenceError(f"Could not reach inference endpoint at {self._mask_url()}.") from exc
        except APIStatusError as exc:
            raise InferenceError(f"Inference endpoint returned HTTP {exc.status_code}.") from exc

        elapsed = time.monotonic() - start
        choices = getattr(response, "choices", None)
        content = choices[0].message.content if choices else None
        text = content.strip() if isinstance(content, str) else ""
        if not text:
            raise InferenceError("Inference endpoint returned an empty response.")
        return InferenceResult(text=text, elapsed_seconds=elapsed)

    def test_connection(self):
        """Minimal round trip for /api/test-connection. Never returns the API key."""
        try:
            self._client.chat.completions.create(
                model=self._config.model,
                messages=[{"role": "user", "content": "ping"}],
                max_tokens=1,
            )
            return True, f"Reachable at {self._mask_url()} (model: {self._config.model})."
        except AuthenticationError:
            return False, f"Reached {self._mask_url()} but authentication failed."
        except APITimeoutError:
            return False, f"Timed out contacting {self._mask_url()}."
        except APIConnectionError:
            return False, f"Could not reach {self._mask_url()}."
        except APIStatusError as exc:
            return False, f"{self._mask_url()} returned HTTP {exc.status_code}."

    def _mask_url(self):
        # Scheme+host only - never a path, query string, or embedded credentials.
        try:
            parsed = httpx.URL(self._config.base_url)
            return f"{parsed.scheme}://{parsed.host}"
        except Exception:
            return "<configured endpoint>"


class MockInferenceClient:
    """Deterministic canned responses for demo mode and automated smoke tests.

    Mock mode is never wired into the hosted/local LE scripts and the UI always labels
    mock output explicitly - this must never be mistaken for a real inference measurement.
    """

    _RESPONSES = {
        "doc-summary": (
            "[MOCK RESPONSE] Q3 was solid overall: East and Central hit delivery targets. "
            "West remains below target (91.2% on-time) due to a forklift-operator shortage. "
            "North had a nine-day carrier disruption in August, absorbed via Central with only "
            "a two-day delay. South's September return-rate spike traces to one defective SKU "
            "(FB-2240), now resolved. Priorities for Q4: fix West staffing, review Meridian "
            "Freight, and confirm South's return rate stays normal."
        ),
        "csv-analysis": (
            "[MOCK RESPONSE] Trend: East and Central show steady month-over-month growth in "
            "revenue and on-time delivery across Jul-Sep. Exceptions: West's on-time delivery "
            "declined every month (94.8% to 91.2%). West and South stayed below 96%, Central "
            "missed in July, and North dipped in August (88.3%) before recovering in September. "
            "South's return rate spiked to 4.7% in September from 1.4-1.5%."
        ),
        "warm-up": "[MOCK RESPONSE] ready.",
    }

    def __init__(self, config):
        self._config = config

    def complete(self, system_prompt, user_prompt, activity=None):
        time.sleep(0.4)  # simulated latency so the UI's running-state transition is observable
        text = self._RESPONSES.get(activity, self._RESPONSES["doc-summary"])
        return InferenceResult(text=text, elapsed_seconds=0.4)

    def test_connection(self):
        return True, "Mock mode - no real endpoint is configured."


def build_client(config):
    if config.provider == "mock":
        return MockInferenceClient(config)
    return OpenAICompatibleClient(config)
