# Stakeholder testing guide

Start with one Windows target. Use the same desktop image, Edge and Login Enterprise versions, test duration and pacing across runs. Record which provider, model, endpoint placement, source data and prompt revisions each run uses. The baseline comes from your existing Knowledge Worker workload.

## Experiments

1. **Conventional Knowledge Worker baseline.** Run your regular workload without AI. Record login and session behavior, representative application timing and EUX where available, failure rate, and infrastructure use.
2. **AI-enabled activity.** Add the research workload to the same test schedule. Keep the desktop image, user count, timing and conventional workload steady. Compare shared session and platform metrics with the baseline. To compare task duration directly, script equivalent non-AI document and spreadsheet tasks using the same sources and explicit start and finish points.
3. **Private versus external hosted inference.** Run the hosted workload twice, changing the endpoint placement. Match model and generation settings where possible. Record differences in model, quantization, output length, endpoint capacity and network path. Keep test windows and request pacing comparable.
4. **Local inference.** Follow the local-only steps in README.md. Record the Ollama build, model digest, and CPU/GPU split reported by Ollama. Compare desktop resource use and responsiveness with hosted placement. Record where compute moved across the VM and inference tiers.
5. **Repeat and scale.** Repeat each scenario at the same load first. Track successful and failed activities and report distributions with sample counts. Increase concurrency across isolated desktops in stages. Compare steady-state resource use, response times, failure rates and where contention first appears. Shared-host multi-session operation requires additional configuration and validation.

## Read the measurements together

- Align Login Enterprise result timestamps with infrastructure monitoring. Use the same clock and sampling interval across the desktop, hypervisor, network and inference tiers.
- Compare response timers with desktop CPU and memory, GPU utilization and memory, network latency and throughput, and endpoint queue depth where available. Track the resources consumed per desktop and across the shared infrastructure as user count changes.
- Compare application responsiveness and EUX where available alongside the prototype timers. The custom timers include the request and the UI response detection. App-level timing covers the server-side call.
- Record first-call and warm runs separately. A model can already be resident when model_cold_start is recorded. Capturing a cold-model result requires independently establishing the model's starting state.
- Count timeouts and errors alongside latency percentiles from successful requests. An earlier step can have a valid timer even when the overall workload fails. Mock results demonstrate control flow only.
- Use this experiment to assess workflow behavior, repeatability and infrastructure consumption. The prototype has no measure of model intelligence or response quality.
