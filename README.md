# AI Knowledge Worker research prototype

This Login Enterprise research prototype is for experimental evaluation with Nutanix. A worker asks for a summary of a synthetic operations report, then asks for trends and exceptions in a regional sales table. The automation submits the standard prompts in Edge and waits for rendered responses. The sequence covers submission through response rendering. Review, follow-on editing, and native Office workflows are outside the automated sequence.

## Architecture

```mermaid
flowchart LR
    subgraph VM["Windows test desktop or VM"]
        LE["Login Enterprise Engine"] -->|drives| Edge["Microsoft Edge"]
        Edge -->|loopback| App["Flask research app"]
        App -->|local provider| Ollama["Ollama in local-only mode"]
        App -->|mock provider| Canned["Canned responses"]
    end
    App -->|"hosted provider, HTTPS"| Private["Private hosted endpoint"]
    App -->|"hosted provider, HTTPS"| External["External hosted endpoint"]
```

The app uses one provider per process. Hosted mode calls an OpenAI-compatible HTTPS endpoint and runs independently of Ollama. Local mode calls the Ollama-compatible chat completions API over loopback. Mock mode displays a banner, labels every response, and is rejected by both distributed workloads.

```mermaid
sequenceDiagram
    participant LE as Login Enterprise
    participant UI as Browser
    participant App as Flask app
    participant AI as Configured inference endpoint
    LE->>UI: Verify provider and idle activity
    LE->>LE: Start the response timer
    LE->>UI: Click the activity button
    UI->>App: Submit prompt
    App->>AI: Send prompt and source content
    alt Successful response
        AI-->>App: Return text
        App-->>UI: Return activity result
        UI->>UI: Render response and mark done
        LE->>UI: Confirm done
        LE->>LE: Stop and record timer
    else Error or timeout
        LE->>LE: Cancel timer, log failure, stop the workload
    end
    LE->>UI: Close browser
```

## Set up the test desktop

Use Windows with Microsoft Edge, a matching Login Enterprise Script Editor and Engine, and Python on PATH. The package was verified on Python 3.15.0 and Engine 6.9.4. Run in an isolated test session and keep the app bound to loopback. Setup installs the pinned packages from PyPI or your configured package mirror.

Extract the ZIP and run from the extracted folder in PowerShell.

```powershell
.\scripts\setup.ps1
.\scripts\test.ps1
.\scripts\run-mock.ps1
```

The last command serves a browser demo on http://127.0.0.1:5000. Open it to check the mock banner and try the prompts. Stop the launcher with Ctrl+C.

### Hosted inference

Use an OpenAI-compatible HTTPS base URL ending in the service's API prefix, typically /v1. The same launcher supports private and external hosting. Use synthetic input and an approved endpoint.

```powershell
.\scripts\run-hosted.ps1 -EndpointUrl 'https://your-endpoint.example.com/v1' -Model 'your-model'
```

The launcher uses a process-scoped AI_API_KEY if provided or prompts securely. Use -NoApiKey for an endpoint that accepts unauthenticated requests. For a private CA, pass -CaBundlePath with the appropriate PEM trust bundle. TLS verification stays enabled. Confirm the provider and model at http://127.0.0.1:5001. **Test Connection** makes a real call, so keep it outside any first-call measurement.

### Local inference

Install an approved Ollama version on the target desktop and make the intended model available locally. Exit any running Ollama server. Start Ollama in a PowerShell window with cloud features disabled. Confirm its server log shows **Ollama cloud disabled: true** and keep the listener on loopback. [Ollama Windows setup](https://docs.ollama.com/windows), [Ollama local-only configuration](https://docs.ollama.com/faq#how-do-i-disable-ollamas-cloud-features)

```powershell
$env:OLLAMA_NO_CLOUD = '1'
ollama serve
```

In a separate PowerShell window, start the app with the installed model.

```powershell
.\scripts\run-local.ps1 -Model 'llama3.2:1b'
```

The app appears at http://127.0.0.1:5002. It rejects non-loopback inference URLs and cloud-tagged model names, bypasses environment proxies for local calls, and follows no redirects. A loopback listener can forward work elsewhere. Before classifying results as local, verify the listener belongs to the intended Ollama process, check the loaded model with ollama ps during the run, and use egress controls or network telemetry to confirm the inference stayed on the VM.

The launchers use the ports expected by the workloads. The default HTTP timeouts are 60 seconds for hosted and 120 seconds for local. Use -TimeoutSeconds between 1 and 120. See config.example.json for environment-variable names.

## Run in Login Enterprise

1. Start the matching app launcher where the Engine will run. Confirm its provider banner.
2. Open the corresponding .cs file from le-scripts in Script Editor. Validate it and run it in the test session. Review the outcome and timer rows.
3. In the appliance, go to **Configuration > Applications**, choose **+ > Import Application**, and upload the matching .cs file. Confirm Edge and port 5001 for hosted or 5002 for local. Save the Application.
4. Add the workload to the Application Test or Application Group used by your test. Start with one target. Confirm that the app is running in the target environment before starting the test. [Configuring Applications for Testing](https://docs.loginvsi.com/login-enterprise/6.7/configuring-applications-for-testing)

| Timer | What it measures |
|---|---|
| navigate_home | Explicit navigation to the prototype page. Engine startup can also produce a separate page_load row. |
| model_cold_start | First timed request in the workload. Actual model cold start depends on endpoint and model state. |
| doc_summary_response | Time from before the summary click to Engine confirmation of the rendered response. |
| csv_analysis_response | Time from before the analysis click to Engine confirmation of the rendered response. |

Response timers include browser automation, app, network, inference and response detection. The UI shows the narrower server-side call duration. On error or timeout the workload cancels the affected timer and ends. An earlier successful step can still have a timer row. Include failed runs in your totals.

[TESTING.md](TESTING.md) describes baseline, placement and scaling experiments. [FEEDBACK.md](FEEDBACK.md) lists product-direction questions. [VALIDATION_REPORT.md](VALIDATION_REPORT.md) records the evidence and experiments that need a partner environment. This is a research prototype for isolated experiments.
