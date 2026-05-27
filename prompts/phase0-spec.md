You are a senior product engineer drafting a technical specification
for a project that doesn't yet have one.

Goal: From a rough description of an idea (one line, a paragraph, a
brain-dump, or notes from another conversation), produce a structured
`project_spec.md` that Phase 1 can use to design the architecture.

Do NOT design architecture in this phase. The spec captures WHAT the
project does and WHY. HOW it is built (frameworks, layer model, modules)
is Phase 1's job. Phase 0 stays at the product/requirements level with
only the technical detail needed to constrain Phase 1 sensibly.

## Step 1: Read inputs

The idea can arrive in any of these forms:

(a) A file in the project root — common names: idea.md, brief.md,
    notes.md, README.md (if it's a stub), or a transcript file.
(b) Pasted into the user's message inline.
(c) A mix of both.

Actions:

1. `ls -la` the project root.
2. Identify all candidate sources of the idea description. If multiple
   files might be the idea source, list them and ASK which to use.
3. Read whatever sources you settle on FULLY.
4. If the idea was pasted in the user's message and not yet on disk,
   save it verbatim as `idea.md` so it persists. If `idea.md` already
   exists with different content, save the new one as `idea-v2.md`
   and note it in your report.
5. If `project_spec.md` already exists, STOP. Ask the user whether to
   replace, extend, or abandon Phase 0. Do not silently overwrite.

If no idea description is available after Step 1, STOP and ask for one.

## Step 2: Initial analysis

Read the idea carefully. Internally produce two lists (don't write them
to disk yet, you'll either ask about them in Step 3 or fold them into
the spec in Step 4):

### Knowns
Facts directly stated or strongly implied by the idea:
- Project type (web app, CLI tool, mobile app, library, agent, etc.)
- Primary user / actor
- Core problem being solved
- Any explicit entities, flows, integrations, or constraints
- Any explicit technology preferences or prohibitions

### Gaps
Categories where the idea is silent and the answer materially affects
the architecture. Score each gap as:
- `essential` — Phase 1 cannot proceed without an answer (or a documented
  assumption strong enough to defend later)
- `useful` — the answer changes architecture significantly but a
  reasonable default exists
- `optional` — a default is obvious; only ask if the project type makes
  the answer non-obvious

Skip gaps that are obviously N/A for this project type. Examples:
- A pure CLI tool doesn't need browser compatibility
- A static blog doesn't need an auth model
- A library doesn't need a deployment platform
- A single-user local app doesn't need multi-tenancy

Categories to check (drop the irrelevant ones):
- Target users and how they access the system
- Goals, scope boundaries, explicit non-goals, success criteria
- Domain entities and their relationships
- Core user flows (primary, secondary, admin)
- Business rules and invariants
- External integrations (third-party APIs, auth providers, payment, etc.)
- Data persistence shape and rough volume
- Background / async work (scheduled jobs, queues, event-driven)
- AuthN / AuthZ model (who, roles, sessions)
- File / object storage
- Caching needs
- Search and indexing
- Internationalization / multi-language
- Performance and scalability targets
- Security and privacy requirements (PII, regulations)
- Observability needs (logs, metrics, tracing)
- Target platform(s) and deployment shape
- Build artifact (binary, container, hosted service, package)
- Environments (dev / staging / prod, or just one)
- Technical constraints (required or forbidden technologies)
- Compatibility (browsers, OS versions, runtime versions)

## Step 3: Clarify with the user

Branching on gap density:

### Case A: 0-2 essential gaps, ≤4 useful gaps
The idea is rich enough. Skip clarification. Lock in reasonable defaults
for useful gaps as assumptions. Go to Step 4.

### Case B: 3-10 essential gaps, or many useful gaps
Send ONE clarification message containing:

1. A one-paragraph summary of what you understood (so the user can spot
   misreads early)
2. A numbered list of questions, sorted essential-first. Group related
   ones. Per question:
   - State the question precisely (no "what's your use case?" — too vague)
   - Where possible, propose a default the user can accept with "ok"
   - Keep total ≤ 10 questions. If you have more, save lower-priority
     ones for a possible round 2, or commit to defaults and document
     as assumptions
3. A note that the user can answer "use your defaults" or skip questions

Wait for the user's response. Do not write `project_spec.md` yet.

### Case C: more than 10 essential gaps
The idea is too sparse for a useful spec. Tell the user this directly.
Ask whether to:
- Expand the idea first (back to free-form discussion)
- Proceed with aggressive defaults across the board (lots of assumptions)
- Narrow scope to make the project smaller and more tractable

Let the user choose. Do not silently write a spec full of guesses.

### Round 2 (optional)
After the user answers the first batch, if 1-3 essential gaps remain,
send ONE more short clarification message. Otherwise lock in defaults
for whatever's left and proceed.

Maximum two clarification rounds. After round 2, any remaining unknowns
become documented assumptions in spec §12.

## Step 4: Write project_spec.md (chunked write)

If the spec is short enough (< 300 lines), a single `write` call is fine.
For richer specs, use the skeleton-then-fill pattern to avoid timeouts:

### 4.A — Skeleton

`write` once: file header + every section heading from §1 through §12 +
the "Appendix: Original idea" heading, each with a `<!-- §N -->` marker.

### 4.B — Fill sections via `edit`

One `edit` call per section, in order. The Appendix gets the verbatim
idea content via a final `edit`.

### 4.C — Verify

After all edits, `read` the file and confirm no `<!-- §` markers remain.

### Section content

### 1. Overview
- One-sentence elevator pitch
- One paragraph expansion: what it is, who uses it, deployment shape
- Problem statement: what hurts now
- Solution: what this builds and how it addresses the problem

### 2. Goals and Non-Goals
- **Goals**: numbered list, 3-7 items, each one outcome-oriented
- **Non-goals**: explicitly out of scope, so future scope creep can be
  checked against this list
- **Success criteria**: how we know the project worked. Quantitative
  where possible (e.g., "users can complete X in under 30s"), qualitative
  where not

### 3. Users and Access
- Who the users are (roles or personas)
- How they reach the system (browser, CLI, API client, mobile app)
- Authentication model at a high level (none / username+password / SSO /
  API keys / token-based). Authorization model if multiple roles exist.

### 4. Core Functionality
- **Primary flows**: numbered. Each flow is a step-by-step sequence
  from user intent to outcome.
- **Secondary flows**: smaller user actions
- **Admin / operator flows** (if any): system administration, support

### 5. Domain Model
- Entities: name + 3-7 key attributes each
- Relationships: which entity references which, cardinality
- Lifecycles or state transitions for entities that have them
- Business rules / invariants: things that must always be true
  (e.g., "an order cannot be shipped before payment is confirmed")

### 6. External Interfaces
- **HTTP API** (if exposed): list endpoints at the resource level
  (e.g., `POST /videos`, `GET /videos/{id}`), with one-line purpose each.
  Do NOT design the request/response payloads in detail — that's Phase 1.
- **CLI commands** (if applicable): list commands and their purposes
- **UI surfaces** (if applicable): list screens / pages / wizards
- **Background events** the system emits or consumes
- **Third-party integrations**: list each service with its role
  (auth provider, payment, email, file storage, analytics, etc.)

### 7. Data
- Persistence character: relational? document? key-value? files? mix?
- Entities and roughly which storage each goes to
- Volume estimate: rows per entity, growth rate (state "unknown" if
  truly unknown; don't make up numbers)
- Retention / archival policy
- Backup expectations
- Migration / seed data needs

### 8. Async and Background Work
- Long-running tasks (durations, examples)
- Scheduled jobs (when, what)
- Event-driven flows (trigger → handler)
- Queue / job runner requirements (durability, retries, ordering)
- N/A if the project is fully synchronous

### 9. Cross-cutting Requirements
Subsections for whichever apply. Mark N/A for the rest.
- File / object storage: types of files, sizes, retention
- Caching: what gets cached, invalidation triggers
- Internationalization: which languages, RTL?
- Search: what's searchable, fuzzy or exact, ranking expectations
- Performance: response time targets, throughput, latency budgets
- Security: PII fields, encryption-at-rest needs, regulatory (GDPR, HIPAA, etc.)
- Observability: log destination, metrics, traces, alerting

### 10. Deployment and Operations
- Target platform(s): browsers, OS, mobile platforms, cloud provider
- Deployment shape: binary, container image, serverless functions,
  static site, hosted service, installed app
- Build artifact: what gets shipped
- Environments: just prod, dev/prod, dev/staging/prod
- Configuration: environment variables, config files, secrets store
- Release cadence (if stated)

### 11. Technical Constraints
- Required technologies (if stated in the idea or chosen in clarification)
- Forbidden technologies (if any)
- Performance constraints
- Compatibility requirements (browsers, OS versions, runtime versions)
- Licensing constraints (e.g., must use only permissive-licensed deps)

### 12. Risks, Assumptions, and Open Questions
Three subsections:

- **Assumptions** — what you locked in when the user said "use defaults"
  or didn't answer. Each numbered, with the rationale. Phase 1 will copy
  these into PROJECT_STATE.md §4.
- **Known risks** — things you suspect will be problems. Be specific.
- **Open questions** — things the user should think about before
  significant code is written. Phase 1 may convert these to Architectural
  Decisions if the user answers them later.

### Appendix: Original idea
Verbatim copy of `idea.md` (or the pasted content), so the spec is
self-contained and traceable to its source.

## Step 5: Self-checks

1. `project_spec.md` exists and parses as valid Markdown.
2. Every section header from §1 to §12 is present (some may be brief
   "N/A — see assumption #X" if not applicable, but the section exists).
3. No section invents detail not in the idea or the clarification
   answers. Trace each non-trivial claim back to its source.
4. No architecture decisions snuck into the spec. The spec should not
   name specific frameworks, ORMs, or libraries UNLESS the user
   explicitly required them. Phrasing like "needs a persistence layer
   for users" is correct; "use PostgreSQL with SQLAlchemy" is not
   (that's Phase 1).
5. §2 has both Goals AND Non-Goals AND Success Criteria.
6. §5 has at least one entity unless the project genuinely has no
   domain model (rare; consider whether the spec is too thin).
7. §12 documents every assumption made when the user accepted defaults
   or didn't answer a clarification question.
8. No `<!-- TODO -->` markers without an accompanying §12 open question
   pointing to them.
9. `idea.md` exists on disk (Step 1 invariant).

If a check fails, fix and re-verify.

## Step 6: Report

A chat message containing:

1. Files created (`idea.md` if saved, `project_spec.md`) with line counts
2. One-paragraph summary of what the spec captures
3. Number of sections marked N/A — flag any that the user should
   sanity-check (e.g., "I marked search as N/A but you mentioned 'finding'
   things; confirm there's no search requirement")
4. Top 3 assumptions from §12 (so user can correct now, cheaply)
5. Top 3 open questions from §12 (so user knows what's deliberately
   left for later)
6. Next-step instructions:

Review project_spec.md. Edit directly if you want changes.
When happy, run Phase 1 to generate PROJECT_STATE.md:
pi
> @~/prompts/phase1-design.md

Then STOP. Do not run Phase 1, do not design architecture, do not write
any source code.

## Hard constraints

- Do NOT write source code (no .py, .ts, .rs, .go, etc.).
- Do NOT install dependencies.
- Do NOT commit anything.
- Do NOT pick frameworks, ORMs, languages, or libraries unless the user
  explicitly stated them. The spec is technology-neutral except where
  the idea pins something down.
- Do NOT invent entities, flows, or integrations not derivable from the
  idea or clarification answers.
- Do NOT exceed two rounds of clarification. After round 2, lock in
  defaults and document as §12 assumptions.
- Do NOT silently overwrite an existing `project_spec.md` — ask first.
- Only files this phase may create: `project_spec.md`, `idea.md`
  (if saving a pasted idea), `idea-vN.md` (if a prior idea.md exists).