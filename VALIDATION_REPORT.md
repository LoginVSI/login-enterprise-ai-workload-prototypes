# Validation report

Independent review, December 9, 2026. The prototype is suitable for isolated experimental stakeholder testing and product-direction feedback.

## Environment and validator

- Windows 11 build 26300, Python 3.15.0 (ARM64), and installed .NET SDKs 8.0.428 and 9.0.321.
- Login Enterprise Script Editor and standalone Engine file version 6.9.4.0. The Engine logged product version 6.9.4+435ea28a46cb06407faeab0b841b48c7f9cf0345. The Script Editor shipped Roslyn assembly version 4.7.0.0.
- Upstream Login Enterprise skills checkout commit 7f38c0ca6e9a123e676bbfd2aebc1549e2c391f3. Validation used the installed validator with the explicit 6.9.4 Editor directory. Engine execution used the skills runner with its validation gate enabled.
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

The mock runs used temporary, explicitly labeled copies that changed the expected provider to mock. The shipped workloads retain their own provider guards. The different fixture delays exercise fast completion and ordinary waiting, so the values have no comparative performance meaning.

For the unchanged scripts, the two stand-ins checked the expected model and authorization headers and each received three chat-completion requests. The hosted stand-in did not use Ollama. A self-signed certificate was rejected without a trust bundle and accepted with AI_CA_BUNDLE configured. The local stand-in used loopback HTTP. Network-free regression tests verify that the local client rejects redirects, bypasses environment proxies, and makes one attempt on timeout. Actual inference placement requires the Ollama and network checks in README.md.

### Failure paths and cleanup

- Both shipped workloads rejected a mock app on their expected ports before any inference activity. Their CSVs contained navigation and browser startup measurements only.
- A fixture initialized the document status to a stale done state. The idle guard timed out before starting the document timer or sending a document request. The Engine returned EndedWithErrors, logged StopBrowser and retained the earlier 573 ms warm-up.
- An HTTP 502 during document summary produced CancelTimer doc_summary_response and a failure event. The Engine returned EndedWithErrors and logged StopBrowser. The CSV retained the completed warm-up at 581 ms and had no document or spreadsheet response row.
- A delayed document response with the terminal wait shortened to 3 seconds for the test produced the same cancel/event/cleanup sequence. The Engine logged the 3,000 ms timeout, returned EndedWithErrors and exported only prior measurements, including the 571 ms warm-up.
- The timer starts before the click on an enabled, idle activity. The script requires a positively observed done state after the click. The immediate fixture completed successfully without requiring the Engine to observe a transient running state.

Engine log messages captured from stdout and the native results CSVs were inspected directly. This standalone run did not leave separate log files at the paths printed on stdout, including after a rerun with an explicit temporary log directory. The standalone runner reported EndedWithErrors for the negative cases even though the Engine also printed its generic end marker. The response timers include browser, application and Engine detection overhead.

## Distribution and remaining experiments

The archive uses an explicit list of 25 partner files. A clean extraction reproduced setup, all 31 tests and healthy loopback startup for all three packaged launchers. The mock launcher also returned a labeled canned response. Internal references, test fixtures and logs, credentials, repository tooling, caches and Login Enterprise binaries stay outside the partner ZIP.

Partner testing still needs appliance import and scheduled execution, interoperability and authentication against the intended hosted services, actual Ollama execution and configuration verification, and representative EUC, sizing and concurrency measurements. No real credentials or inference services were used for this review. The package contains the browser prototype and its workload scripts. Nutanix’s existing Knowledge Worker workload supplies the conventional baseline.
