# Contributing

Start with [FEEDBACK.md](FEEDBACK.md) if you have an idea for an activity or test design. For a defect, use the **Technical issue** template and include the prototype version, the workload mode, and the smallest reproduction you can share publicly.

Keep proposed changes focused. If you change the app, run `.\scripts\setup.ps1` and `.\scripts\test.ps1` in PowerShell from the repository root. If you change a C# workload, follow the validation steps in [AGENTS.md](AGENTS.md) and describe the checks you performed. For changes to the distribution, run `.\scripts\package.ps1` and check that the extracted ZIP matches the setup instructions in [README.md](README.md).

Use synthetic inputs and redact environment details before posting results. Report suspected vulnerabilities through the process in [SECURITY.md](SECURITY.md).
