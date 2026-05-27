# pi-pipeline

[RU](README_RU.md)

> Fully automated coding workflow built on [pi](https://pi.dev) and
> [pi-subagents](https://pi.dev/packages/pi-subagents). Takes a project
> idea and drives it through spec → architecture → epic-by-epic
> implementation with automated review and per-epic git commits.

## Prerequisites

- Linux, macOS, or WSL
- bash, curl, git, jq, awk, sed (usually pre-installed)
- **pi installed and configured** with a model provider (Anthropic / OpenAI / etc.)

If you don't have pi yet:

\`\`\`bash
npm install -g @earendil-works/pi-coding-agent
pi                              # first run walks you through provider setup
\`\`\`

Pi docs: <https://pi.dev/docs/latest>

## Install pi-pipeline
curl -fsSL https://raw.githubusercontent.com/mylittletraf/pi-pipeline/master/install.sh | bash

Install AND immediately start a new project in the current directory:
curl -fsSL https://raw.githubusercontent.com/mylittletraf/pi-pipeline/master/install.sh | bash -s -- --start

Inspect first (recommended):

\`\`\`bash
curl -fsSL https://raw.githubusercontent.com/mylittletraf/pi-pipeline/master/install.sh -o install.sh
less install.sh
bash install.sh
\`\`\`

## What it installs

| Component | Location | Purpose |
|---|---|---|
| pi-subagents | pi extension | worker / reviewer / oracle / planner delegation |
| pi-intercom | pi extension | child → parent escalation (optional) |
| phase prompts | `~/.config/pi-pipeline/prompts/` | spec / design / bootstrap prompts |
| `pi-pipeline.sh` | `~/.config/pi-pipeline/` | orchestrator |
| `pi-pipeline` | `~/.local/bin/` | thin wrapper |

No `sudo`. Nothing outside your home directory. pi itself is **not** touched.

## Quick start

\`\`\`bash
mkdir my-project && cd my-project
pi-pipeline
\`\`\`

If `idea.md` is missing, the pipeline asks you to write your project idea
inline (multi-line, Ctrl-D when done) before doing anything else.
Alternatively, write `idea.md` in your editor first.

After capturing the idea, the pipeline runs four phases:

1. **Phase 0** — `idea.md` → `project_spec.md`. Agent reads your idea,
   asks ≤10 clarifying questions in one batch (you can answer
   "use defaults" to skip them), and produces a structured spec.
   **You review the spec before continuing.**
2. **Phase 1** — `project_spec.md` → `PROJECT_STATE.md`. Agent designs
   the architecture and breaks work into epics (E01…E0N).
   **You review the plan before continuing.**
3. **Phase 2** — generates `AGENTS.md` + `.pi/` config files tailored
   to the chosen stack (Python / TS / Rust / Go / etc.). Non-interactive.
4. **Epic loop** — for each epic: oracle plan-check → worker implements
   → review-loop (max 3 rounds) → git commit. Non-interactive per epic;
   stops on review failures.

## Modes

\`\`\`
pi-pipeline                       # interactive checkpoints between phases
pi-pipeline --yolo                # no confirmations; agent decides everything
pi-pipeline --from-phase 1        # skip Phase 0 (spec exists)
pi-pipeline --from-phase 2        # configs + epic loop only
pi-pipeline --from-phase epics    # only the epic loop
pi-pipeline --from-epic E05       # resume from a specific epic
\`\`\`

## Stack-agnostic

Prompts auto-detect the right stack and pick canonical tooling:

| Stack | Test | Lint | Format | Types |
|---|---|---|---|---|
| Python | pytest | ruff check | ruff format | mypy |
| TypeScript | vitest/jest | eslint | prettier | tsc |
| Rust | cargo test | clippy | rustfmt | (compiler) |
| Go | go test | golangci-lint | gofmt | (compiler) |

## Files in your project
my-project/
├── idea.md                    # your original prompt (captured inline if absent)
├── project_spec.md            # Phase 0
├── PROJECT_STATE.md           # Phase 1, kept in sync per epic
├── AGENTS.md                  # Phase 2
├── .pi/
│   ├── settings.json
│   ├── reviewer.systemprompt.md
│   └── build-settings.sh
├── .work/                     # gitignored
│   ├── review-E0X.json
│   ├── impl-report-E0X.md
│   └── pipeline-logs/
├── review_E01.md              # one per epic, human-readable
├── ...
└── <your source code>         # generated epic by epic, committed per epic

## Stop conditions

The pipeline halts and waits in these cases (clear resume hint logged):

- review-loop didn't converge in 3 rounds
- tests failed twice in a row after fix attempts
- a CRITICAL/HIGH spec mismatch requires changing the architecture
- a dependency conflict needs a manual version pin
- a UI/GUI epic requires human visual review
- you pressed N at a confirmation prompt

Resume:

\`\`\`bash
pi-pipeline --from-epic E05
\`\`\`

## Security notes

- The installer pipes to bash. If that bothers you, inspect first.
- Pipeline only writes inside your project, `~/.config/pi-pipeline/`,
  and `~/.local/bin/`.
- No `sudo` ever.
- Agents commit locally only — no `git push`, no `npm publish`,
  no `docker push`, no release artifacts. Those are explicitly human-only.

## Customization

| Want to | How |
|---|---|
| Use a different prompts directory | `export PIPELINE_PROMPTS_DIR=/path` |
| Pin to a fork | `export PI_PIPELINE_REPO=https://raw.githubusercontent.com/YOU/fork/main` before installer |
| Adjust severity / output format | Edit prompts in `~/.config/pi-pipeline/prompts/` |
| Change review-loop max rounds | Edit `run_epic` prompt in `~/.config/pi-pipeline/pi-pipeline.sh` |

## Uninstall

\`\`\`bash
rm -rf ~/.config/pi-pipeline ~/.local/bin/pi-pipeline
pi uninstall pi-subagents 2>/dev/null || true
pi uninstall pi-intercom 2>/dev/null || true
\`\`\`

pi itself stays installed.

## License

MIT