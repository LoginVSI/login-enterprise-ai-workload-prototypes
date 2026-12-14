# Repository instructions

This repository contains an experimental Login Enterprise AI Knowledge Worker prototype. Keep changes focused on reproducible measurement of AI-assisted activity in a Windows test environment. See [README.md](README.md) for setup and [VALIDATION_REPORT.md](VALIDATION_REPORT.md) for verified behavior.

## Architecture and constraints

- Use one Flask application for all modes. Hosted and local requests share `OpenAICompatibleClient` in `app/inference.py` and differ by environment configuration in `app/config.py`.
- Keep the app bound to loopback. Require HTTPS and certificate verification for hosted inference. Use `AI_CA_BUNDLE` for an enterprise CA. Keep local inference on loopback, without proxy use or hosted fallback. Preserve redirect protections.
- Treat `config.example.json` as an illustration of environment variables. Keep credentials in the launcher's process environment or secure prompt and use `Config.redacted()` for startup logs and health responses. Share only synthetic inputs and redacted diagnostics.
- Keep mock mode explicit. Render the mock banner and label the canned responses. The shipped hosted and local C# workloads must reject mock mode.
- Treat UI element IDs and `data-state` values (`idle`, `running`, `done`, `error`) as the automation contract. Update both workloads if the browser contract changes.
- Keep each C# script self-contained for the Login Enterprise scripting host. The duplicated `RunActivity` helper is intentional. Preserve timer names in both variants (`navigate_home`, `model_cold_start`, `doc_summary_response`, `csv_analysis_response`). Avoid Login Enterprise reserved names.
- Keep all workload data fictitious. Keep `reference/`, local configs, secrets, logs, results, caches, and tool metadata out of Git and packages.

## Build, test, and package

Use Windows PowerShell 5.1 or PowerShell 7. The pinned dependencies in `requirements.txt` require Python 3.11 or newer.

```powershell
.\scripts\preflight.ps1 -Mode mock
.\scripts\setup.ps1
.\scripts\test.ps1
.\tests\test-onboarding.ps1
.\scripts\run-mock.ps1
.\scripts\package.ps1
```

The application tests use canned responses and in-process HTTP fixtures without reaching any inference service. The packaging script uses a file allowlist. When changing the package, inspect its contents and test a clean extraction. See the [README](README.md) for hosted and local launcher parameters.

Keep the README, distribution allowlist, and validation evidence in step with implementation changes where applicable. Preserve the interactive and manual entry points, and keep preflight reports free of credentials and private environment details.

## Validate C# changes

Whenever a file under `le-scripts/` changes, use the public [Login Enterprise skills](https://github.com/LoginVSI/loginvsi-skills) in this order.

1. Use `login-enterprise-validate-script` with an installed Login Enterprise Script Editor to validate the script with Roslyn. If it is unavailable, report that gap and use lexical checks only as a pre-check.
2. Use `login-enterprise-run-script` with the standalone Engine and a controlled inference fixture. Check native timer output, provider guards, failure events, and browser cleanup. If the Engine is unavailable, report which checks remain pending.

Record which tools and versions ran and which scenarios were exercised. Keep fixture results separate from real inference measurements.
