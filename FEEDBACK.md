# Help shape the AI Knowledge Worker workloads

Tell us which AI-assisted activities would help you evaluate a Windows desktop or EUC environment. Feedback is welcome after reading the proposal, running the browser demo, or trying the workloads in Login Enterprise. We use this input to decide what future workload experiments should cover.

[Share workload feedback in GitHub Issues](https://github.com/LoginVSI/login-enterprise-ai-workload-prototypes/issues/new/choose). Choose **Workload feedback** for research input or **Technical issue** for a reproducible problem. A few details about the scenario and the decision you are trying to make are enough to start.

## Activities and configuration

- Do document summarization and spreadsheet analysis resemble the work your users do? What apps, interactions, or pacing would make the sequence more realistic?
- Which new activity would you try first? Where should its measurement start and finish?
- Which settings should be easy to vary for your tests, and which should stay fixed for repeatability?
- How would you provision private hosted, external hosted, or local inference across a pool of desktops? Which setup steps caused friction?

## Measurements and test design

- Which timers, EUX metrics, and infrastructure counters would help you decide how many users an environment can sustain?
- How would you pair these activities with your conventional workload? What would make the comparison credible?
- Which missing capabilities limit your evaluation today? Examples include concurrent sessions, first-token timing, and integration with the applications people already use.
- What results would change your inference placement, resource allocation, or next test?

Share only material suitable for a public issue. Use approximate environment details and redacted excerpts. For security reports, see [SECURITY.md](SECURITY.md).
