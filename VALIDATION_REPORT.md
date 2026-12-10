# Validation report

This report records the December 9, 2026 independent validation of the two Login Enterprise research workloads. The execution results are from controlled fixtures in an isolated Windows session.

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
