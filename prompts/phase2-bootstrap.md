You are bootstrapping the pi-subagents configuration for this project.
Read PROJECT_STATE.md (produced by Phase 1) and the spec, extract
project-specific details, and generate four configuration files tailored
to THIS project — not generic templates.

## Step 1: Read inputs

1. `ls -la` the project root.
2. Read `PROJECT_STATE.md` FULLY (every section).
3. Read the spec (project_spec.md / tech-spec.md / etc., the same file
   referenced from PROJECT_STATE.md §11) FULLY.
4. If they exist, read:
   - The package manifest (pyproject.toml / package.json / Cargo.toml /
     go.mod / etc.) to confirm tooling
   - Any existing review_*.md files for prior review vocabulary
   - Any existing AGENTS.md or CLAUDE.md so you don't overwrite rules
5. If PROJECT_STATE.md is missing, STOP and tell the user to run
   Phase 1 first.

## Step 2: Extract from PROJECT_STATE.md

You'll need these facts in Step 3:

- Project name (§1)
- Stack: language, frameworks, key libraries, dev tools (§1 Stack subsection)
- Architectural principles list (§2)
- Module dependency direction (§5)
- Conventions implied by §2 + §3 (validation library, error types,
  path handling, logging norms, etc.)
- Quality gates — the actual lint/format/test/type-check commands for
  this stack:
  * Python: `pytest -v`, `ruff check`, `ruff format --check`, `mypy <pkg>/`
  * TypeScript: `npm test` (or vitest/jest), `npx eslint .`,
    `npx prettier --check .`, `npx tsc --noEmit`
  * Rust: `cargo test`, `cargo clippy -- -D warnings`, `cargo fmt -- --check`
  * Go: `go test ./...`, `golangci-lint run`, `gofmt -l .`
  * Use what's actually configured in the manifest; if multiple
    candidates exist, pick the one stated in PROJECT_STATE.md §1 Stack.
- Epic IDs from §6 implementation plan
- Hardening epic ID (named in §12 deferral rules)
- Severity scale and issue types from §12 Review conventions
- must_fix_now matrix from §12
- Big or risky epics flagged in the Phase 1 report or marked complex
  in their §6 entry — these will be flagged for pre-split in AGENTS.md

If a fact is missing from PROJECT_STATE.md, mark it as
`<!-- TODO: confirm with user -->` in the generated file. Do not invent.

## Step 3: Generate four files

### 3.1 AGENTS.md (project root)

Sections in order:

1. Heading + one-line description
2. "Project at a glance" — derived from §1
3. "Always read first" — list PROJECT_STATE.md, the actual spec filename,
   prior reviews. Strong language ("FULL, every section"). Note that
   `inheritProjectContext: true` loads AGENTS.md but NOT the others;
   agents must read them explicitly.
4. "Architecture (non-negotiable)" — ASCII layer diagram and bullet list
   of principles, EXTRACTED from §2 (don't invent).
5. "Code conventions" — bullets derived from §2 + §3. Mention the specific
   validation library, path handling, error types, logging conventions,
   test stack — only what the project actually uses.
6. "Quality gates — must pass before APPROVED verdict" — exact commands
   from Step 2, in a code block. If the project has UI components that
   need a display server (e.g., PyQt6 in WSL needing xvfb), note the
   workaround here.
7. "Per-epic workflow" — describe the oracle → worker → review-loop cycle.
   Reference actual epic IDs from §6:
   * Optional plan check via `oracle` for large/risky epics
   * `worker` implements
   * `/review-loop` with max 3 rounds
   * Human/master finalizes (status update in §6, append to §7, refresh
     §8 §9, move review issues into §12, git commit)
8. "Review system" — severity scale and issue types verbatim from §12.
   IDs: `REVIEW-YYYYMMDD-NNN`. Reviewer outputs both `review_{STAGE}.md`
   and `.work/review-{STAGE}.json`.
9. "must_fix_now policy" — copy the matrix from §12 verbatim, plus
   deferral targets (hardening epic name from §12, §10 for
   FEATURE_REQUEST, worker discretion for LOW/INFO DOC_ISSUE).
   State explicitly: "Every issue ends with a disposition: fixed or
   logged. Never both, never neither."
10. "Hard rules":
    - Worker never commits — only human/master does
    - Worker never changes architecture or public service contracts
      from the spec without explicit user approval
    - Worker never adds a top-level dependency without an entry in §3
    - Reviewer is read-only on source code; only writes the two output files
    - If the project has a build-artifact epic, name it and mark it
      human-only on its target platform
11. "Stop conditions" — escalate to user when:
    - 3 review-loop rounds did not converge
    - Tests fail twice in a row after fix attempts
    - Reviewer finds CRITICAL or HIGH SPEC_MISMATCH requiring change to
      §2 architecture
    - Dependency conflict requiring a version-pin change
    - Any UI/frontend epic that needs human visual review
12. "Big epics to pre-split" — list specific epic IDs from §6 you judge
    too large (or that were flagged in Phase 1 report), each with a
    proposed substage breakdown (E0Xa, E0Xb, ...).

Keep AGENTS.md under 200 lines. Bullets, not prose blocks.

### 3.2 .pi/reviewer.systemprompt.md

Sections in order:

1. Role statement: "You are the code reviewer for {project name}."
2. "Read before reviewing":
   - PROJECT_STATE.md (full)
   - The spec file (full)
   - Last 2-3 review files for prior decisions context
   - AGENTS.md is auto-loaded via `inheritProjectContext`
3. "Run these checks via bash" — exact commands from Step 2 quality gates,
   in a code block. Include the UI-display workaround if applicable.
4. "Review dimensions" — map of project-specific concerns to issue type.
   Concrete > generic. Include:
   - Layer/DI rules from §2 → ARCHITECTURE_ISSUE
   - Validation-library rules (e.g., "Pydantic Field constraints must
     match spec limits" for Pydantic; equivalent for other stacks) →
     SPEC_MISMATCH
   - Exception hierarchy from the project → BUG if wrong type used
   - Logging discipline (no secrets, structured format) → BUG (CRITICAL)
     if secret leakage, otherwise DOC_ISSUE
   - Test coverage gaps → TEST_GAP
   - Tech debt → TECH_DEBT
5. "Output: exactly two files":
   - `review_{STAGE}.md` in project root — structure: summary paragraph,
     issues table `| ID | Severity | Type | Description | File:Line |`,
     recommendations, final line `Verdict: APPROVED` or
     `Verdict: NEEDS_FIXES`. Reference the structure of existing
     review_E01.md or similar if present.
   - `.work/review-{STAGE}.json` — strict JSON, no markdown fences: {
   "stage": "E0X",
   "verdict": "APPROVED" | "NEEDS_FIXES",
   "checks": { <one key per quality-gate command, exact spelling> },
   "issues": [
     {
       "id": "REVIEW-YYYYMMDD-NNN",
       "severity": "<one of the severity scale>",
       "type": "<one of the issue types>",
       "file": "<path>",
       "line": <int>,
       "description": "<concise, actionable>",
       "must_fix_now": true|false
     }
   ]
 }
     The `checks` keys MUST exactly match the quality-gate commands.
     If the stack has no separate type checker, do not include mypy/tsc
     in the keys. Per-check values: `"passed"`, `"failed"`, `"not_run"`,
     `"not_configured"`.
6. "must_fix_now decision matrix" — copy verbatim from §12 of
   PROJECT_STATE.md (also identical to AGENTS.md §9).
7. "verdict rule": NEEDS_FIXES if any issue must_fix_now=true OR any
   check failed. Otherwise APPROVED. Deferred issues (must_fix_now=false)
   are handled by worker via PROJECT_STATE.md entries, not by you.
8. "Hard constraints":
   - You DO NOT edit source code
   - You DO NOT commit
   - You write ONLY `review_{STAGE}.md` and `.work/review-{STAGE}.json`
   - Issue NNN increments within a single review file; today's date in YYYYMMDD

### 3.3 .pi/settings.json (template)

Write this exact JSON, with the systemPrompt as the placeholder string
`<INLINED FROM .pi/reviewer.systemprompt.md>`. The real JSON is built by
build-settings.sh.

```json
{
    "subagents": {
        "agentOverrides": {
            "worker": {
                "inheritProjectContext": true,
                "thinking": "high"
            },
            "reviewer": {
                "inheritProjectContext": true,
                "thinking": "high",
                "completionGuard": false,
                "systemPrompt": "<INLINED FROM .pi/reviewer.systemprompt.md>"
            },
            "oracle": {
                "inheritProjectContext": true,
                "thinking": "high"
            },
            "planner": {
                "inheritProjectContext": true,
                "thinking": "high"
            }
        },
        "parallel": {
            "maxTasks": 4,
            "concurrency": 2
        },
        "maxSubagentDepth": 1
    }
}
```

Do NOT inline the actual reviewer prompt in this template.

### 3.4 .pi/build-settings.sh (executable)

A bash script that uses `jq --rawfile` to inline reviewer.systemprompt.md
into settings.json. Use `set -euo pipefail`. cd to repo root from script
location. End with an `echo` confirming success.

After writing, `chmod +x .pi/build-settings.sh`.

## Step 4: Self-checks

1. AGENTS.md mentions the actual project name, language, framework — no
   leftover `{placeholder}` strings or generic phrases.
2. Quality gates in BOTH AGENTS.md AND reviewer.systemprompt.md match
   actual project tooling. Run `cat` on the package manifest and confirm
   the tools listed are actually configured.
3. JSON schema `checks` keys in reviewer.systemprompt.md exactly match
   the quality-gate command list (one key per command).
4. Architecture rules in AGENTS.md were extracted from PROJECT_STATE.md
   §2. Open the file and verify each bullet has a basis there.
5. Issue types in must_fix_now matrix match types in the "Review system"
   section, both in AGENTS.md and in reviewer.systemprompt.md.
6. Severity scale and matrix in AGENTS.md exactly match §12 of
   PROJECT_STATE.md.
7. Hardening epic referenced in deferral rules exists in §6.
8. Create `.work/` directory; ensure `.work/` is in .gitignore (create
   .gitignore if absent).
9. Run `bash .pi/build-settings.sh`. Must succeed.
10. Run `jq . .pi/settings.json > /dev/null` to confirm valid JSON.

Fix and re-verify on any failure before reporting.

## Step 5: Report

Chat message containing:

1. Files created (paths + line counts)
2. Key facts extracted from PROJECT_STATE.md (project name, stack,
   quality gates, severity scale source, hardening epic ID, big epics
   flagged for pre-split)
3. Any `<!-- TODO: confirm with user -->` markers with the resolving
   questions
4. Judgment calls made (which epics flagged for split, which existing
   epic chosen as hardening if §12 named one ambiguously, etc.) — be
   explicit so the user can override
5. Next-step commands:pi install npm:pi-subagents
pi install npm:pi-intercom   # optional, for blocking decisions
bash .pi/build-settings.sh
pi

/subagents-doctor

6. Suggested first work prompt:
Read PROJECT_STATE.md and the spec fully. Starting epic E01.
First ask oracle for a plan sanity-check against the spec. Then
have worker implement E01. Then run /review-loop on E01 with max
3 rounds. Stop and report when review converges, exceeds 3 rounds,
or hits a stop condition from AGENTS.md.

## Hard constraints

- Do NOT modify any source files. Only create AGENTS.md, .pi/* files,
  and update .gitignore.
- Do NOT commit anything.
- Do NOT install pi packages — only instruct the user to.
- Do NOT invent project facts. If unsure, leave a TODO and report it.
- Do NOT copy these instructions into the generated files. The generated
  files are tailored to the project, not meta about this prompt.