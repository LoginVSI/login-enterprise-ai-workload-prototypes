// AI Knowledge Worker prototype - client-side activity runner.
//
// Status elements expose data-state = idle | running | done | error so Login Enterprise
// scripts start from an idle page and wait for a persistent terminal state.

async function runActivity(activity, promptId, statusId, outputId, btnId) {
  const statusEl = document.getElementById(statusId);
  const outputEl = document.getElementById(outputId);
  const btn = document.getElementById(btnId);
  if (btn.disabled) return;
  const promptEl = promptId ? document.getElementById(promptId) : null;
  const prompt = promptEl ? promptEl.value : "";

  btn.disabled = true;
  statusEl.dataset.state = "running";
  statusEl.textContent = "Running...";
  outputEl.textContent = "";

  try {
    const res = await fetch(`/api/run/${activity}`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ prompt }),
    });
    const data = await res.json();
    if (res.ok && data.ok === true && data.activity === activity &&
        data.is_mock === (document.getElementById("provider-banner").dataset.provider === "mock") &&
        typeof data.response === "string" && data.response.trim()) {
      statusEl.textContent = `Done (${data.elapsed_seconds}s)` + (data.is_mock ? " [mock]" : "");
      outputEl.textContent = data.response;
      statusEl.dataset.state = "done";
    } else {
      statusEl.dataset.state = "error";
      statusEl.textContent = "Error: " + (data.error || "unknown error");
    }
  } catch (err) {
    statusEl.dataset.state = "error";
    statusEl.textContent = "Error: request failed";
  } finally {
    btn.disabled = false;
  }
}

function wireCustomizedBadge(promptId, badgeId) {
  const promptEl = document.getElementById(promptId);
  const badgeEl = document.getElementById(badgeId);
  if (!promptEl || !badgeEl) return;
  const update = () => {
    badgeEl.hidden = promptEl.value.trim() === promptEl.dataset.default.trim();
  };
  promptEl.addEventListener("input", update);
  update();
}

function wireReset(buttonId, promptId, badgeId) {
  const btn = document.getElementById(buttonId);
  const promptEl = document.getElementById(promptId);
  if (!btn || !promptEl) return;
  btn.addEventListener("click", () => {
    promptEl.value = promptEl.dataset.default;
    promptEl.dispatchEvent(new Event("input"));
  });
}

document.addEventListener("DOMContentLoaded", () => {
  const warmUpBtn = document.getElementById("btn-warm-up");
  if (warmUpBtn) {
    warmUpBtn.addEventListener("click", () =>
      runActivity("warm-up", null, "status-warm-up", "output-warm-up", "btn-warm-up")
    );
  }

  document.getElementById("btn-run-doc-summary").addEventListener("click", () =>
    runActivity(
      "doc-summary",
      "prompt-doc-summary",
      "status-doc-summary",
      "output-doc-summary",
      "btn-run-doc-summary"
    )
  );
  wireCustomizedBadge("prompt-doc-summary", "badge-doc-customized");
  wireReset("btn-reset-doc-prompt", "prompt-doc-summary", "badge-doc-customized");

  document.getElementById("btn-run-csv-analysis").addEventListener("click", () =>
    runActivity(
      "csv-analysis",
      "prompt-csv-analysis",
      "status-csv-analysis",
      "output-csv-analysis",
      "btn-run-csv-analysis"
    )
  );
  wireCustomizedBadge("prompt-csv-analysis", "badge-csv-customized");
  wireReset("btn-reset-csv-prompt", "prompt-csv-analysis", "badge-csv-customized");

  const testConnBtn = document.getElementById("btn-test-connection");
  if (testConnBtn) {
    testConnBtn.addEventListener("click", async () => {
      const statusEl = document.getElementById("status-test-connection");
      testConnBtn.disabled = true;
      statusEl.dataset.state = "running";
      statusEl.textContent = "Testing...";
      try {
        const res = await fetch("/api/test-connection", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: "{}",
        });
        const data = await res.json();
        statusEl.dataset.state = data.ok ? "done" : "error";
        statusEl.textContent = data.message;
      } catch (err) {
        statusEl.dataset.state = "error";
        statusEl.textContent = "Connection test request failed";
      } finally {
        testConnBtn.disabled = false;
      }
    });
  }
});
