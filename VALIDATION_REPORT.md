# Validation report

This report records the independent Login Enterprise workload validation and later onboarding checks. Inference tests used controlled fixtures.

## v0.1.3 preflight compatibility

### Windows ARM64

Reproduced the v0.1.2 failure from the published ZIP in an interactive Windows PowerShell 5.1 console on Windows 11 ARM64. PSReadLine 2.0 supplied a type named `RuntimeInformation` without the `OSArchitecture` property. The report tried to call `ToString()` on the missing value and stopped with `InvokeMethodOnNull`. [Upstream report](https://github.com/openai/codex/issues/20782)

Preflight now reads the Windows machine architecture. It reported `Arm64` in the interactive console and from an emulated x86 PowerShell process on the same machine. Regression tests covered `AMD64` mapping to `X64`, missing and unrecognized values, and a failed metadata read. The onboarding tests passed in Windows PowerShell 5.1 and PowerShell 7, and all 31 application tests passed.

From a fresh ZIP extraction, the interactive 5.1 console reported the missing virtual environment and offered setup through `start.ps1`. Setup installed the pinned dependencies, and the launcher opened Edge after the mock app became healthy. A separate Edge profile verified the warm-up, document summary, and spreadsheet analysis buttons and their labeled canned responses. Ctrl+C stopped the app. Repeat setup reused the environment, and mock preflight returned exit code 0.

Real inference and Login Enterprise appliance execution were outside this compatibility check.

### Independent native Intel x64 smoke test, December 15, 2026

The evaluator used native Intel x64 Windows build `10.0.26300.0`, Windows PowerShell `5.1.26100.10248`, and Python `3.15.3` x64, installed separately for the current user. The machine initially restricted PowerShell script execution. The evaluator addressed that manually outside the prototype. Execution policy, prerequisite installation, and organizational security requirements remain the evaluator's responsibility.

- Downloaded the published v0.1.3 ZIP, verified its checksum, and extracted it to a path containing spaces. The target had no existing repository checkout or virtual environment.
- Guided setup installed the dependencies, launched Edge automatically, and started a healthy mock app. All three mock activities returned HTTP 200.
- Repeat setup reused the healthy environment. Preflight returned exit code 0, the onboarding regression checks passed, and all 31 application tests passed in 3.07 seconds.
- Shutdown completed with no remaining listener on port 5000.

This run covered mock onboarding and application verification. Real inference and appliance execution were outside its scope.

## v0.1.2 onboarding verification

The distribution was tested from a clean extraction on Windows 11 ARM64 with Python 3.15.0, Windows PowerShell 5.1, and PowerShell 7. The extraction path contained spaces, and scripts were invoked from outside the extracted folder. Windows x64 is expected to work with compatible Python wheels and has not been tested in this pass.

- The interactive mock path offered first-time dependency installation and ran without an inference endpoint, API key, or Ollama. Setup also recovered an incomplete virtual environment by moving it aside. A repeat run reused the installed packages.
- Preflight detected missing and non-working Python, an incomplete virtual environment, invalid hosted settings, and an occupied port. It identified a healthy prototype already using the selected port. Hosted and mock checks skipped Ollama. Local mode reported the missing server and validated the model listing when a loopback stand-in was available.
- Hosted launch, a PEM trust bundle, and saved settings reuse were verified with a loopback HTTPS fixture. The fixture saw an inference request only after an explicit connection test. A loopback stand-in also verified local launcher startup and an explicit warm-up. Ctrl+C released the app ports in all three modes.
- An invalid hosted configuration failed at startup with a sanitized message. A simulated stalled app exited with code 1 after the startup deadline.
- The onboarding smoke checks passed in both PowerShell versions. All 31 application tests passed in the checkout and in a clean package extraction. The C# workloads retain the independent Roslyn and Engine 6.9.4 validation below.

The onboarding pass did not exercise automatic Edge opening, real Ollama or hosted inference, appliance execution, or concurrent sessions.

### Dependency advisories

OSV reported two findings for the pinned packages. Flask's finding concerns cookie caching for apps that use Flask sessions behind a caching proxy. This app serves loopback and does not use Flask sessions. The pytest finding concerns temporary-directory handling on Unix. The prototype and test instructions target Windows. The validated pins were retained. [Flask advisory](https://github.com/pallets/flask/security/advisories/GHSA-68rp-wp8r-4726) · [pytest advisory](https://github.com/advisories/GHSA-6w46-j5rx-g56g)

## Environment and validator

- Windows 11 on ARM64 with Python 3.15.0.
- Login Enterprise Script Editor and standalone Engine 6.9.4 (file version 6.9.4.0), with Roslyn 4.7.0.0 in the Editor.
- The validator used the 6.9.4 Script Editor. Standalone execution used the runner's validation gate. Both tools were from the [Login Enterprise skills](https://github.com/LoginVSI/loginvsi-skills).
- Bundled positive test measured-notepad.cs compiled with zero findings and exit 0. Bundled negative test _selftest-bad.cs compiled, returned exit 1, and produced exactly SpacelessNameDiagnostic, StartTimerDiagnostic and StopTimerDiagnostic.
- The final hosted and local .cs files each compiled with zero findings and exit 0. The workload helper takes a dynamic timer name, so runtime evidence covers cancellation and pairing on the tested paths.
- The upstream Notepad smoke test returned Ended, runner exit 0, Engine exit 1, and a native type_body measurement of 7,365 ms.
- The original application suite passed 18 of 18 tests. The final suite passed 31 of 31 from a clean package extraction with pinned dependencies. pip check reported no broken requirements.

## Standalone Engine results

Standalone runs used Edge in the authorized Windows test session. The table reports native CSV values in milliseconds. The browser start also emitted a separate Engine page_load row. Successful runs returned Ended, runner exit 0 and Engine exit 1.

| Scenario | navigate_home | model_cold_start | doc_summary_response | csv_analysis_response |
|---|---:|---:|---:|---:|
| Hosted workflow, 400 ms canned response, run 1 | 75 | 588 | 582 | 564 |
| Hosted workflow, 400 ms canned response, run 2 | 40 | 573 | 558 | 555 |
| Hosted workflow, 400 ms canned response, final repeat | 48 | 581 | 547 | 531 |
| Local workflow, immediate canned response, run 1 | 44 | 130 | 106 | 120 |
| Local workflow, immediate canned response, run 2 | 43 | 222 | 108 | 89 |
| Local workflow, immediate canned response, final repeat | 42 | 132 | 124 | 98 |
| Unchanged hosted script, loopback HTTPS stand-in | 63 | 247 | 248 | 206 |
| Unchanged local script, loopback HTTP stand-in | 53 | 130 | 239 | 198 |

The six canned-response runs used temporary copies configured to accept the mock provider. The final two runs used the shipped scripts with their original provider guards and controlled endpoints. The timing differences show how the automation handled fast and delayed responses. Use these numbers as execution evidence only.

For the unchanged scripts, the two stand-ins checked the expected model and authorization headers and each received three chat-completion requests. The hosted stand-in used HTTPS. A self-signed certificate was rejected without a trust bundle and accepted with `AI_CA_BUNDLE` configured. The local stand-in used loopback HTTP. Network-free regression tests cover local redirect rejection, proxy bypass, and the single attempt on timeout.

### Failure paths and cleanup

- Both shipped workloads rejected a mock app on their expected ports before any inference activity. Their CSVs contained navigation and browser startup measurements only.
- A fixture initialized the document status to a stale done state. The idle guard timed out before starting the document timer or sending a document request. The Engine returned EndedWithErrors, logged StopBrowser and retained the earlier 573 ms warm-up.
- An HTTP 502 during document summary produced CancelTimer doc_summary_response and a failure event. The Engine returned EndedWithErrors and logged StopBrowser. The CSV retained the completed warm-up at 581 ms and had no document or spreadsheet response row.
- A delayed document response with the terminal wait shortened to 3 seconds for the test produced the same cancel/event/cleanup sequence. The Engine logged the 3,000 ms timeout, returned EndedWithErrors and exported only prior measurements, including the 571 ms warm-up.
- The timer starts before the click on an enabled, idle activity. The script requires a positively observed done state after the click. The immediate fixture completed successfully without requiring the Engine to observe a transient running state.

Validation examined the Engine's stdout and native results CSVs. Separate Engine log files were unavailable. The runner reported `EndedWithErrors` for the negative cases despite the Engine's generic end marker.

## Distribution and remaining experiments

The independent review verified setup, all 31 tests, and loopback startup of all three launchers from a clean package extraction. Mock mode returned a labeled canned response. The public-readiness pass reran all 31 application tests. Both C# scripts and their UI IDs and state transitions were kept intact. The ZIP ships prototype source, the two workload scripts, application tests, and user documentation.

Real-environment validation covers appliance import and test execution, interoperability and authentication against the selected hosted service, Ollama model execution and placement, and representative EUC and concurrency measurements. The independent review used test credentials and controlled endpoints. Follow [README.md](README.md) for setup and [TESTING.md](TESTING.md) for experiment design.
