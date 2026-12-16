# Login Enterprise AI Knowledge Worker research prototypes

These experimental workloads let Login Enterprise customers, technology partners, vendors, and the end-user computing (EUC) community try two examples of AI-assisted office work. The goal is to see whether repeatable activities help teams measure application performance, user experience, resource consumption, and consistency, and make better-informed capacity, density, and sizing decisions.

Login Enterprise measures the performance of AI-enabled work. The experiment does not score the intelligence, accuracy, or general quality of the model. You supply the Windows test environment, AI model, and inference infrastructure. This is a product discovery project without formal product support, a validated reference architecture, or a roadmap commitment.

**Tell us what would make this workload useful in your environment.** Share your experience or ideas in [GitHub Issues](https://github.com/LoginVSI/login-enterprise-ai-workload-prototypes/issues/new/choose). The questions in [FEEDBACK.md](FEEDBACK.md) are a starting point. Feedback will help shape future workload design.

## Available workloads

| Mode | Where inference runs | Login Enterprise workload | App URL |
|---|---|---|---|
| Hosted | An OpenAI-compatible HTTPS endpoint on private infrastructure or with an external provider | [ai_knowledge_worker_hosted.cs](le-scripts/ai_knowledge_worker_hosted.cs) | `http://127.0.0.1:5001` |
| Local | Ollama running an installed model inside the tested Windows desktop or VM | [ai_knowledge_worker_local.cs](le-scripts/ai_knowledge_worker_local.cs) | `http://127.0.0.1:5002` |
| Mock | The app returns labeled canned responses without calling an inference service | Browser demo and application verification only | `http://127.0.0.1:5000` by default |

**Both C# files require the accompanying Python application to be running on the Windows target.** The scripts drive Edge against that app and check their respective provider before submitting any requests. Mock mode is for exploring the app and checking changes. Both workloads reject it.

The script first sends a short warm-up request. It then asks for a summary of a [synthetic operations report](app/data/operations_report.md) and for trends, below-target delivery figures, and exceptions in a [synthetic regional sales table](app/data/regional_sales.csv). The app submits the default prompts with the corresponding source text and renders the complete, non-streaming response. The Engine confirms that the activity reached the completed state and records a native Login Enterprise timer. The sequence ends after the last response. It does not automate native Office apps or review and edit the generated text.

## Quick start in 5 steps

1. **Get the preview.** Download the [v0.1.3 research preview](https://github.com/LoginVSI/login-enterprise-ai-workload-prototypes/releases/tag/v0.1.3) and [verify and extract the ZIP](#1-obtain-the-prototype-on-the-target-desktop) on the Windows desktop or VM that will run the test session.
2. **Run the launcher.** Open Windows PowerShell 5.1 or PowerShell 7 in the extracted folder and run `.\start.ps1`. The launcher checks for Python 3.11 or newer, Microsoft Edge, and other prerequisites. If needed, it offers to install the pinned packages from your configured Python package index.
3. **Choose a mode.** [Hosted inference](#hosted-inference) is recommended for Login Enterprise testing and needs an OpenAI-compatible HTTPS endpoint. The mock demo uses canned responses and needs neither an endpoint nor Ollama. [Local Ollama inference](#local-ollama-inference) is optional and uses a model installed on the target. Keep the app running while you test.
4. **Import the workload in the appliance.** For hosted or local mode, the launcher displays the exact C# path. [Import that file](#5-import-the-workload-in-the-login-enterprise-appliance) and add it to a test configured for the Windows target. Use mock mode to explore the browser app without an appliance run.
5. **Run the test and share feedback.** Start a [single-session Application Test](#6-run-a-one-target-test-from-the-appliance) and review its timers and events. Tell us which activities and measurements would help in your environment. [Share feedback](FEEDBACK.md)

## Architecture

The desktop runs one Flask app per selected mode. The same inference client handles hosted and local requests. Mock mode uses a separate canned-response client.

```mermaid
flowchart LR
    subgraph Target["Tested Windows desktop or VM"]
        subgraph Session["Test session"]
            Engine["Login Enterprise Engine"] -->|Drives| Browser["Microsoft Edge and workload UI"]
        end
        Browser -->|Loopback HTTP| App["Flask application"]
        App --> Client["OpenAI-compatible inference client"]
        App -->|Mock mode| Mock["Canned-response client"]
        Client -->|Local mode via loopback| Ollama["Ollama and installed model"]
    end
    Client -->|Hosted mode via HTTPS| Private["Private hosted inference"]
    Client -->|Hosted mode via HTTPS| External["External hosted inference"]
```

After navigation and the provider check, the Engine repeats this sequence for each of the three requests. The app includes the source text on the summary and analysis requests.

```mermaid
sequenceDiagram
    participant LE as Login Enterprise Engine
    participant UI as Workload UI in Edge
    participant App as Flask application
    participant Client as Inference client
    participant AI as Configured inference endpoint
    LE->>UI: Confirm activity is idle and enabled
    LE->>LE: Start native response timer
    LE->>UI: Click activity button
    UI->>App: Submit activity request
    App->>Client: Pass prompt and any source text
    Client->>AI: Request chat completion
    alt Text response received and rendered
        AI-->>Client: Return complete response
        Client-->>App: Return text and call duration
        App-->>UI: Return activity result
        UI->>UI: Render text and mark done
        LE->>UI: Confirm done
        LE->>LE: Stop and record timer
    else Activity error or completion wait expires
        LE->>LE: Cancel timer, record failure, and end workload
    end
    Note over LE,UI: Engine closes Edge when the workload exits
```

## Manual setup on Windows

### 1. Obtain the prototype on the target desktop

Download the [prototype ZIP](https://github.com/LoginVSI/login-enterprise-ai-workload-prototypes/releases/download/v0.1.3/ai-knowledge-worker-prototype.zip) and its [SHA-256 checksum](https://github.com/LoginVSI/login-enterprise-ai-workload-prototypes/releases/download/v0.1.3/ai-knowledge-worker-prototype.zip.sha256). From the download folder, verify the ZIP and extract it.

```powershell
$archive = 'ai-knowledge-worker-prototype.zip'
$expected = (Get-Content "${archive}.sha256" -Raw).Trim() -split '\s+' | Select-Object -First 1
if ((Get-FileHash $archive -Algorithm SHA256).Hash -ne $expected) { throw 'SHA-256 mismatch' }
Expand-Archive $archive -DestinationPath .\ai-knowledge-worker-prototype
Set-Location .\ai-knowledge-worker-prototype
```

If you have Git, you can clone instead.

```powershell
git clone https://github.com/LoginVSI/login-enterprise-ai-workload-prototypes.git
Set-Location .\login-enterprise-ai-workload-prototypes
```

### 2. Prepare the Windows target and install dependencies

Use an isolated Windows desktop or VM with Microsoft Edge, Windows PowerShell 5.1 or PowerShell 7, and Python 3.11 or newer available as `python` on PATH. Use a Python build appropriate for the Windows target and a package index with compatible wheels. Evaluators are responsible for installing system prerequisites and meeting their organization's security requirements.

The v0.1.3 ZIP passed first-run mock smoke tests in Windows PowerShell 5.1 on ARM64 and native Intel x64 Windows. The x64 run was an independent customer-style check. See the [validation report](VALIDATION_REPORT.md#v013-preflight-compatibility) for the tested versions and scope.

For appliance runs, configure Login Enterprise to launch a session on this target. The Script Editor is useful for standalone validation.

Run the following from the extracted folder. Setup creates `.venv\`, installs the pinned dependencies from PyPI or your configured package mirror, and checks dependency consistency. Repeated setup uses the existing environment if its packages already pass the checks.

```powershell
python --version
.\scripts\setup.ps1
```

The scripts locate their files relative to the extraction folder. You can also invoke one by its full path, including from a different working directory.

### 3. Configure and start one mode on the Windows target

Follow [Hosted inference](#hosted-inference) or [Local Ollama inference](#local-ollama-inference) for a Login Enterprise run. Hosted mode uses your HTTPS endpoint directly and does not require Ollama. Keep the app launcher open while testing. The browser and Engine reach the app over loopback on the Windows test target.

To explore without an inference endpoint, start mock mode. Open `http://127.0.0.1:5000` in Edge, check the mock banner, and try the activities. For automated application verification, run the network-free suite.

```powershell
.\scripts\test.ps1
.\scripts\run-mock.ps1
```

### 4. Verify the app on the Windows target

Open a second PowerShell window on that desktop. Run the health check for the mode you started.

```powershell
# Hosted
Invoke-RestMethod 'http://127.0.0.1:5001/api/health' | ConvertTo-Json
# Local
Invoke-RestMethod 'http://127.0.0.1:5002/api/health' | ConvertTo-Json
# Mock (default port)
Invoke-RestMethod 'http://127.0.0.1:5000/api/health' | ConvertTo-Json
```

Check for `status: ok` and the expected provider, model, and endpoint host. A healthy app can start before inference is reachable. For a preflight, try the warm-up from Edge. Hosted mode also has a **Test Connection** button that sends a small completion request. Run either check separately from first-request measurements because it may warm the model.

### 5. Import the workload in the Login Enterprise appliance

Under **Configuration > Applications**, select **+ > Import Application** and upload the matching `.cs` file from `le-scripts\`. Confirm validation, the Microsoft Edge browser, and the target URL and port from the mode table, then save the Application. [Configuring Applications for Testing](https://docs.loginvsi.com/login-enterprise/6.9/configuring-applications-for-testing)

### 6. Run a one-target test from the appliance

Under **Configuration > Manage Tests > Application Tests**, create a test for the target session. Set the connector and associated account and launcher settings for your environment. Add the imported Application under **Actions** and save it. Confirm the app is still running on the target, then select **Run Test**. Try this single-session check before adding the workload to a Load or Continuous Test. [Configuring Application Testing](https://docs.loginvsi.com/login-enterprise/6.9/configuring-application-testing)

### 7. Review the results in the appliance

Under **Results > Application Testing**, open the completed run and inspect the application measurements and **Events**. Compare the three response timers and navigation time described below. Record any errors and missing measurements alongside successes. [Viewing Application Testing Results](https://docs.loginvsi.com/login-enterprise/6.9/viewing-application-testing-results)

### Shutdown

Let the test finish or stop it from the appliance before stopping the app. Press **Ctrl+C** in the PowerShell window running the app. For local runs, stop Ollama in its own console if you started it for the experiment. The workload closes the browser it controls at the end of execution.

## Hosted inference

Supply the HTTPS API base URL and the model or deployment identifier your endpoint expects in the `model` field. Use the provider's documented API prefix, commonly `/v1`. The client appends `/chat/completions`. Keep credentials, query strings, and fragments out of the URL. Replace the placeholders before starting the app.

```powershell
.\scripts\run-hosted.ps1 -EndpointUrl 'https://inference.example.com/v1' -Model 'your-model-id'
```

The launcher reads `AI_API_KEY` from its process environment or prompts for it with hidden input. The client uses Bearer authentication when a key is supplied. Use `-NoApiKey` for an endpoint that accepts requests without that header. Avoid putting the key in command history or files. Use only synthetic data and approved prompts, because the configured server receives both.

TLS verification is enabled. For a private or enterprise CA, provide the appropriate PEM trust bundle with `-CaBundlePath`. The endpoint certificate must match the hostname and chain to a trusted CA. Verify compatibility in your environment. The workload sends system and user messages and `temperature` and expects a nonempty text completion. **Test Connection** also uses `max_tokens` for its separate probe. Endpoint authentication requirements and supported fields can vary. [Chat Completions API reference](https://developers.openai.com/api/reference/resources/chat/subresources/completions/methods/create)

## Local Ollama inference

Ollama runs language models on the tested desktop and provides the OpenAI-compatible API used by the app. Install it manually on the Windows target using the [Ollama Windows guide](https://docs.ollama.com/windows). Choose a downloadable text model that fits the CPU or GPU memory and disk available on the desktop, and review its license. The example uses the small [`llama3.2:1b` model](https://ollama.com/library/llama3.2:1b). The prototype launcher does not install Ollama or pull a model.

Quit any running Ollama tray app or server so the test uses the settings below. Start the server in PowerShell and confirm the startup log reports `Ollama cloud disabled: true`. Keep this window open.

```powershell
$env:OLLAMA_NO_CLOUD = '1'
$env:OLLAMA_HOST = '127.0.0.1:11434'
ollama serve
```

In a separate PowerShell window, download the example only if you have selected it and it is absent. Run `ollama list` to confirm the exact installed tag. Then start the prototype from its root.

```powershell
# Optional provisioning step for this example
ollama pull llama3.2:1b
ollama list
.\scripts\run-local.ps1 -Model 'llama3.2:1b'
```

The default inference URL is `http://localhost:11434/v1`. Use `-EndpointUrl` if Ollama uses another loopback URL. The app rejects non-loopback inference hosts and common cloud model tags, bypasses environment proxies for local requests, and does not follow redirects. To verify local execution, confirm the listener belongs to Ollama, check `ollama ps` during or immediately after a request for the loaded model and CPU/GPU placement, and check network telemetry or enforce egress controls after provisioning. A loopback URL alone cannot tell you what the listening process does with the request. [Ollama CLI](https://docs.ollama.com/cli) · [Local-only mode](https://docs.ollama.com/faq) · [OpenAI compatibility](https://docs.ollama.com/api/openai-compatibility)

## Troubleshooting

| Symptom | Check |
|---|---|
| PowerShell blocks a downloaded script | In the PowerShell session where the script was blocked, run `Get-ExecutionPolicy` to see the effective policy and `Get-ExecutionPolicy -List` to see the settings by scope. Group Policy takes precedence over local settings. Depending on how the ZIP was downloaded and extracted, files may retain an internet-zone marker, which can cause `RemoteSigned` to block unsigned scripts. Verify the ZIP checksum and follow your organization's approved process for running downloaded scripts. [PowerShell execution policies](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_execution_policies?view=powershell-5.1) |
| Python is missing or opens the Microsoft Store | Check `python --version` and `Get-Command python`. Install an approved Python 3.11+ build, then use a fresh PowerShell window with that installation on PATH. [Python for Windows](https://www.python.org/downloads/windows/) |
| Setup was interrupted or the virtual environment is broken | Rerun `.\scripts\setup.ps1`. If the environment cannot start, use `.\scripts\setup.ps1 -Repair` to rename the broken folder and recreate it. A failed package download usually needs only a normal rerun once the package index is reachable. |
| Health check fails or the Engine rejects the page | Check the app console, confirm Edge is on the Windows target, and verify the launcher, port, and provider. Stop any conflicting listener. The scripts use fixed ports. |
| Hosted connection or inference fails | Check the HTTPS base URL, model identifier, key, certificate chain, and any required proxy or trust bundle. A passed connection probe still leaves the workload's request fields to verify. |
| Local inference fails | Confirm Ollama is running on loopback, the model tag appears in `ollama list`, and the desktop has enough memory. |
| Requests time out | Review the app console and inference service logs for errors or queueing. The launchers accept a whole-number `-TimeoutSeconds` from 1 through 120 and default to 60 for hosted and 120 for local. The C# scripts wait up to 150 seconds for a terminal UI state after clicking. |

The launchers set the environment variables listed in [config.example.json](config.example.json). That file documents the settings. The app reads its process environment.

### Preflight and shareable diagnostics

Use option **4** in `start.ps1` for an environment check. For automation, select a mode directly and add `-Json` to capture a sanitized report. These commands do not send inference requests.

```powershell
.\scripts\preflight.ps1 -Mode mock
.\scripts\preflight.ps1 -Mode hosted -EndpointUrl 'https://inference.example.com/v1' -Model 'your-model-id' -Json
.\scripts\preflight.ps1 -Mode local -Model 'llama3.2:1b'
```

Exit code **0** means no blockers or warnings, **1** means a check failed, and **2** means warnings without a failed check. An existing healthy app occupies the port and blocks a second launch. Local preflight lists models through the loopback Ollama API. Confirm cloud features are disabled separately.

Preflight distinguishes environment prerequisites, installed dependencies, and app health. Inference is a separate check. If you want to make a real request, use **Test Connection** in hosted mode or **Warm Up Model** in local mode. These requests may incur charges or warm the model. Verify Login Enterprise execution from the appliance. The JSON output includes versions, statuses, and remediation and omits keys, endpoint addresses, model IDs, machine names, and local paths. Diagnostics stay on your machine unless you share them.

Architecture in the JSON report describes the Windows machine. If Windows does not provide a recognized value, preflight reports `Unknown` and continues its checks.

The interactive launcher can save one set of non-sensitive settings in `config.local.json`. It can reuse the selected mode's URL, model, timeout, and CA bundle path. Only save values you intend to keep on the target. The file is ignored by Git and omitted from the ZIP. Hosted keys continue to come from `AI_API_KEY` or the secure prompt.

## Measurements and expectations

| Native Login Enterprise timer | What it measures |
|---|---|
| `navigate_home` | Explicit navigation to the app. Browser startup can also emit an Engine `page_load` measurement. |
| `model_cold_start` | The warm-up request, which is the first timed request in each workload run. A previously loaded or shared model can already be warm. |
| `doc_summary_response` | From immediately before the summary click through Engine confirmation of the rendered response. |
| `csv_analysis_response` | From immediately before the analysis click through Engine confirmation of the rendered response. |

The response timers cover browser interaction, app processing, network and inference time, rendering, and Engine detection. The app's displayed duration covers the narrower server-side completion call. The app returns the whole response, so these timers cannot give time to first token. On an activity error or timeout, the script cancels the affected timer and ends. Earlier successful measurements can still appear.

Read the timers alongside conventional application timings, EUX and session resource metrics where available, and infrastructure monitoring. Compare repeated runs with the same model, prompts, and serving configuration where feasible. Output length, model size and quantization, shared endpoint load, and inference placement can all change elapsed time. Claim a cold-model result only if you verified the model's initial state. [TESTING.md](TESTING.md) describes baseline and scaling experiments.

## Validation and limitations

The network-free application suite, Login Enterprise Roslyn validation, and standalone Engine 6.9.4 execution cover configuration guards, request handling, timer recording, and failure paths. The Engine runs used canned responses and controlled loopback endpoints. Their timings show that the flow recorded measurements and carry no real AI performance meaning.

Appliance test execution, real endpoint and Ollama interoperability, representative concurrency, and deployment sizing remain environment-specific experiments. See [VALIDATION_REPORT.md](VALIDATION_REPORT.md) for the evidence and its scope.

## License

The prototype code and documentation are licensed under [Apache License 2.0](LICENSE). See [NOTICE](NOTICE) for copyright attribution. Login Enterprise software, third-party dependencies, and AI models are governed by their own terms.
