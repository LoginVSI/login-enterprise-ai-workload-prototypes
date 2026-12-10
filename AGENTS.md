# AGENTS.md

Repository conventions for anyone (human or AI agent) working in this repo. This is a Login
Enterprise research prototype, not a production codebase — optimize for simplicity and
reproducibility over architectural sophistication.

## What this repo is

A small Python web app + two Login Enterprise (LE) `.cs` workloads exercising an "AI Knowledge
Worker" persona (read a document, ask AI to summarize it; read a spreadsheet, ask AI to find
trends/exceptions) against either a hosted OpenAI-compatible endpoint or a local Ollama instance.
See `README.md` for the full picture and `reference/` (not distributed) for the originating
product brief and example script this was modeled on.

## Layout

| Path | Purpose |
|---|---|
| `app/` | Flask application: `server.py` (routes), `config.py` (env config), `inference.py` (OpenAI-compatible client + mock client), `data/` (synthetic business content), `templates/` + `static/` (UI). |
| `le-scripts/` | The two Login Enterprise `.cs` workloads (hosted, local). Self-contained compilation units per LE's constraints — see below. |
| `scripts/` | PowerShell setup/run/test/package scripts. All are safe to rerun. |
| `tests/` | Pytest suite, runs entirely against `AI_PROVIDER=mock` — no credentials or network required. |
| `reference/` | Internal-only source material (product brief PDF, example script). Excluded from `dist/`. |

## Build / test / run

```powershell
scripts\setup.ps1          # create venv, install pinned deps
scripts\test.ps1           # pytest, mock mode only
scripts\run-mock.ps1       # demo/dev server, no credentials needed
scripts\run-hosted.ps1 -EndpointUrl <url> -Model <name>   # prompts securely for the API key
scripts\run-local.ps1 -Model <ollama-model>               # requires Ollama already running
scripts\package.ps1        # builds dist\*.zip + .sha256
```

## Important constraints

- **One shared Flask app, two launch configs.** Hosted and local variants are the *same*
  `app/` code; only environment variables (`app/config.py`) and port differ. Never fork the app
  logic per-provider — add a provider branch in `inference.py`/`config.py` instead.
- **Local must never silently fall back to a hosted model.** `Config` raises if
  `AI_PROVIDER=local` is given a non-loopback `AI_BASE_URL` — keep that guard if you touch
  `config.py`.
- **Mock mode is for demos/tests only.** It must never be reachable from the hosted/local LE
  scripts and the UI must always render the mock banner when active.
- **Never log or return the API key.** Use `Config.redacted()` for anything that touches a log
  line or the `/api/health` response.
- **TLS verification stays on.** `AI_CA_BUNDLE` lets a tester trust an enterprise CA; nothing in
  this repo should set `verify=False`.
- **Stable UI ids are the automation contract.** The LE scripts locate elements by `#id` and by
  `data-state` on the status elements (`idle|running|done|error`). If you rename/remove an id in
  `templates/index.html` or change the state machine in `static/app.js`, update both `.cs` scripts.
- **LE scripts are single self-contained compilation units.** LE's scripting host does not support
  multi-file projects or shared libraries between scripts, so the `RunActivity` helper is
  intentionally duplicated between `ai_knowledge_worker_hosted.cs` and
  `ai_knowledge_worker_local.cs` rather than factored out.
- **Timer names are reused across both scripts**: `model_cold_start`, `doc_summary_response`,
  `csv_analysis_response`, plus `navigate_home` via `NavigateAsync`'s `timerName`. None are
  LE-reserved names (`app_start_time`, `app_stop_time`, `page_load_time`, `login_time`,
  `logout_time`) — don't introduce a new timer with one of those names.
- **No real customer/corporate data.** `app/data/` is entirely fictitious (Northwind Fulfillment
  Co.) — keep it that way if you add more synthetic content.

## Validation requirements for LE script changes

Use the installed skills, in order, whenever `le-scripts/*.cs` changes:
1. `login-enterprise-validate-script` — requires a local ScriptEditor deployment
   (`C:\Program Files\Login VSI\ScriptEditor`). If it isn't installed on your machine, say so
   explicitly rather than claiming a script is clean; apply the lexical checks in
   `references/validation-rules.md` by hand as a pre-check only.
2. `login-enterprise-run-script` — requires the real standalone engine; same disclosure rule
   applies if unavailable.

See `VALIDATION_REPORT.md` (generated at package time) for what was actually validated on this
machine versus what still needs a stakeholder with a full ScriptEditor/Engine deployment.

## Python conventions

- Python 3.10+, pinned dependencies in `requirements.txt`.
- Environment-variable configuration only (`app/config.py`) — no secrets in source or in
  `config.example.json` (that file is illustrative, never a real config).
- Keep `app/inference.py` provider-agnostic: hosted and local must go through the same
  `OpenAICompatibleClient` code path.
