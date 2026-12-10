# Testing AI-assisted work in Login Enterprise

Start with the one-target run in [README.md](README.md). Define what decision the experiment should inform, such as whether local inference leaves enough desktop resources for other work or how many sessions can share a hosted endpoint at an acceptable response time.

## Build a repeatable comparison

1. **Measure your conventional baseline.** Run an existing Knowledge Worker workload without AI. Capture conventional application timers, session metrics and EUX where available, test failures, and infrastructure utilization.
2. **Add the AI activity.** Keep the desktop image, accounts, user count, test duration, scheduling, and conventional actions comparable. Compare shared application and infrastructure metrics with the baseline. For direct task-duration comparisons, define equivalent manual tasks with the same inputs and explicit start and finish points. The prototype stops once the response is rendered, so account for any human review or editing separately.
3. **Change one placement at a time.** Compare private and external hosting using the same model and generation settings when possible. For local Ollama, verify placement as described in [README.md](README.md#local-ollama-inference). Record the model tag or digest, inference runtime, quantization, CPU/GPU placement, and resource allocation. Hosted and local comparisons include any differences you could not control.
4. **Repeat at fixed load, then scale.** Repeat each scenario in comparable time windows. Increase concurrency in stages across isolated desktops. Record ramp and steady-state periods, request pacing, and errors. Reusing a desktop across sessions can share a loopback listener or inference resources. Verify that setup separately before drawing per-session density conclusions.

Keep a run record covering workload version, Windows image, Edge and Login Enterprise versions, endpoint placement, prompt and source versions, model settings, output lengths where available, session count, and any other activity on shared resources.

## Interpret the results

- Align Login Enterprise timestamps with desktop, hypervisor, network, and inference monitoring. Look at CPU and memory on each tier, GPU use and memory, network latency, and endpoint queue depth where available.
- Record first-request and subsequent measurements separately. Before calling a result cold, verify whether the model was unloaded and document any caches or other clients that could affect the starting state.
- Report sample counts and the distribution of successful durations. Include error and timeout rates with latency percentiles. A failed run can still contain timers for earlier successful activities.
- Look for the point at which added sessions raise latency, increase errors, or reduce EUX. Relate that point to contention and resource use before drawing sizing conclusions.
- Use mock or controlled fixture runs to diagnose automation and measurement behavior. Use real inference runs to assess AI-enabled work.

Share test methods and redacted observations through [FEEDBACK.md](FEEDBACK.md).
