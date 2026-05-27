#!/usr/bin/env bash
#
# pi-pipeline.sh — fully automated project pipeline:
#   idea → spec → architecture → pi-subagents config → all epics implemented
#
# Phases:
#   0. Phase 0: spec generation       (interactive — asks user / inline idea capture)
#   1. Phase 1: architecture design   (interactive — user reviews PROJECT_STATE.md)
#   2. Phase 2: pi-subagents config   (non-interactive)
#   3. Epic loop: E01, E02, ..., E0N  (non-interactive per epic, stops on review fail)
#
# Usage:
#   pi-pipeline                       # full pipeline from current dir
#   pi-pipeline --yolo                # no confirmations between phases
#   pi-pipeline --from-phase 2        # skip Phase 0+1 (configs+epics only)
#   pi-pipeline --from-phase epics    # only the epic loop
#   pi-pipeline --from-epic E05       # resume epic loop at E05
#   pi-pipeline --help

set -euo pipefail

# ---------- configuration ----------

PROMPTS_DIR="${PIPELINE_PROMPTS_DIR:-$HOME/.config/pi-pipeline/prompts}"
WORK_DIR=".work"
LOG_DIR="$WORK_DIR/pipeline-logs/$(date +%Y%m%d-%H%M%S)"
EDITOR_CMD="${EDITOR:-vi}"

YOLO=false
FROM_PHASE=""
FROM_EPIC=""

# ---------- argument parsing ----------

while [[ $# -gt 0 ]]; do
  case "$1" in
    --yolo)        YOLO=true; shift ;;
    --from-phase)  FROM_PHASE="$2"; shift 2 ;;
    --from-epic)   FROM_EPIC="$2"; shift 2 ;;
    -h|--help)
      sed -n 's/^# \?//;3,30p' "$0"
      exit 0 ;;
    *) echo "Unknown arg: $1" >&2; exit 2 ;;
  esac
done

# ---------- pretty output ----------

if [[ -t 1 ]]; then
  B=$'\e[1m'; R=$'\e[31m'; G=$'\e[32m'; Y=$'\e[33m'; X=$'\e[0m'
else
  B=""; R=""; G=""; Y=""; X=""
fi

mkdir -p "$LOG_DIR"

log()     { echo "[$(date +%H:%M:%S)] $*" | tee -a "$LOG_DIR/pipeline.log"; }
section() { echo; echo "${B}======================================================${X}"; echo "${B}  $*${X}"; echo "${B}======================================================${X}"; }
ok()      { echo "    ${G}✓${X} $*"; }
warn()    { echo "${Y}    !${X} $*" | tee -a "$LOG_DIR/pipeline.log" >&2; }
die()     { echo "${R}    ✗${X} $*" | tee -a "$LOG_DIR/pipeline.log" >&2; exit 1; }

# ---------- TTY-safe confirm ----------

confirm() {
  $YOLO && return 0
  local prompt="$1" def="${2:-y}"
  local hint="[Y/n]"; [[ "$def" == "n" ]] && hint="[y/N]"
  local ans
  if [[ -t 0 ]]; then
    read -r -p "$prompt $hint " ans
  elif [[ -e /dev/tty ]]; then
    read -r -p "$prompt $hint " ans < /dev/tty
  else
    echo "$prompt $hint (no TTY, treating as: $def)"
    [[ "$def" == "y" ]] && return 0 || return 1
  fi
  ans="${ans:-$def}"
  [[ "$ans" =~ ^[Yy] ]]
}

# ---------- prompt-file guard ----------

require_prompt() {
  local p="$PROMPTS_DIR/$1"
  [[ -f "$p" ]] || die "Prompt file not found: $p (set PIPELINE_PROMPTS_DIR or reinstall pi-pipeline)"
}

# ---------- pi invocation helpers ----------

# Interactive pi for design phases. No external session-recording — pi has its own
# session log under ~/.pi/agent/sessions/ which works portably on Linux and macOS.
pi_interactive() {
  local prompt_file="$1" log_name="$2"
  log "Launching interactive pi with $prompt_file"
  log "Type /exit in pi when done to return to the script."
  log "(Session is recorded by pi itself in ~/.pi/agent/sessions/)"
  # Pass the prompt content as the initial message. pi handles TTY natively.
  pi "$(cat "$prompt_file")"
}

# Headless pi for non-interactive phases. Exit code propagates from pi (not tee).
# Caller may use `|| true` if it needs to inspect the log on failure.
pi_headless() {
  local prompt="$1" log_name="$2"
  # Process substitution keeps `pi` as the last command of the foreground pipeline,
  # so $? is pi's exit code (unlike  `pi | tee` where $? would be tee's).
  pi -p "$prompt" > >(tee "$LOG_DIR/$log_name") 2>&1
}

# ============================================================================
# Phase 0: idea -> project_spec.md
#   If idea.md is missing, prompt the user inline before running pi.
# ============================================================================

phase0_spec() {
  section "Phase 0: Idea → project_spec.md"
  require_prompt "phase0-spec.md"

  if [[ ! -f idea.md ]]; then
    section "No idea.md found — capturing your idea"
    cat <<EOF

Describe your project idea below. Be as concrete as you can; the more
detail you provide, the better the generated spec will be.

Good things to mention:
  - what the project does and who uses it
  - the core scenario (user opens app, does X, gets Y)
  - any technologies you definitely want (or want to avoid)
  - the deployment shape (web app, CLI, library, mobile, etc.)
  - any external services you'll integrate with

Press ${B}Ctrl-D${X} on an empty line when done. Press ${B}Ctrl-C${X} to abort.

EOF

    if [[ -t 0 ]]; then
      cat > idea.md
    elif [[ -e /dev/tty ]]; then
      cat > idea.md < /dev/tty
    else
      die "No idea.md and no TTY available. Create idea.md manually and re-run."
    fi
    echo

    if [[ ! -s idea.md ]]; then
      rm -f idea.md
      die "idea.md is empty. Run pi-pipeline again when you're ready."
    fi

    local lines
    lines=$(wc -l < idea.md | tr -d ' ')
    log "Saved $lines line(s) to idea.md"

    if confirm "Open idea.md in \$EDITOR to refine before generating the spec?" "n"; then
      $EDITOR_CMD idea.md
    fi
  fi

  if [[ -f project_spec.md ]] && ! $YOLO; then
    confirm "project_spec.md exists. Re-run Phase 0 and overwrite?" "n" || return 0
  fi

  if $YOLO; then
    log "YOLO: Phase 0 with default-everything mode"
    pi_headless "$(cat "$PROMPTS_DIR/phase0-spec.md")

YOLO MODE: do not ask the user any clarifying questions. Use sensible
defaults for every gap and document each default as a numbered
assumption in §12. Save and exit immediately." "phase0.log"
  else
    pi_interactive "$PROMPTS_DIR/phase0-spec.md" "phase0.log"
  fi

  [[ -f project_spec.md ]] || die "project_spec.md not created"

  section "Review the generated spec"
  log "Phase 0 produced project_spec.md ($(wc -l < project_spec.md | tr -d ' ') lines)."

  if confirm "Open project_spec.md in \$EDITOR for review?"; then
    $EDITOR_CMD project_spec.md
  fi

  if ! confirm "Spec OK — proceed to Phase 1 (architecture)?"; then
    log "Stopped after Phase 0. Edit project_spec.md or idea.md and re-run with:"
    log "  pi-pipeline --from-phase 1     # if spec is final"
    log "  pi-pipeline                    # to regenerate from idea.md"
    exit 0
  fi
}

# ============================================================================
# Phase 1: project_spec.md -> PROJECT_STATE.md
# ============================================================================

phase1_design() {
  section "Phase 1: project_spec.md → PROJECT_STATE.md"
  require_prompt "phase1-design.md"
  [[ -f project_spec.md ]] || die "project_spec.md missing — run Phase 0 first"

  if [[ -f PROJECT_STATE.md ]] && ! $YOLO; then
    confirm "PROJECT_STATE.md exists. Re-run Phase 1 and overwrite?" "n" || return 0
  fi

  if $YOLO; then
    pi_headless "$(cat "$PROMPTS_DIR/phase1-design.md")" "phase1.log"
  else
    pi_interactive "$PROMPTS_DIR/phase1-design.md" "phase1.log"
  fi

  [[ -f PROJECT_STATE.md ]] || die "PROJECT_STATE.md not created"

  if confirm "Open PROJECT_STATE.md in \$EDITOR for review?"; then
    $EDITOR_CMD PROJECT_STATE.md
  fi

  confirm "Proceed to Phase 2 (pi-subagents config)?" || { log "Stopped after Phase 1"; exit 0; }
}

# ============================================================================
# Phase 2: PROJECT_STATE.md -> AGENTS.md + .pi/* + install pi-subagents
# ============================================================================

phase2_bootstrap() {
  section "Phase 2: bootstrap pi-subagents config"
  require_prompt "phase2-bootstrap.md"
  [[ -f PROJECT_STATE.md ]] || die "PROJECT_STATE.md missing — run Phase 1 first"

  pi_headless "$(cat "$PROMPTS_DIR/phase2-bootstrap.md")" "phase2.log"

  for f in AGENTS.md .pi/reviewer.systemprompt.md .pi/settings.json .pi/build-settings.sh; do
    [[ -f "$f" ]] || die "Phase 2 did not produce $f"
  done

  log "Building .pi/settings.json from reviewer prompt..."
  bash .pi/build-settings.sh

  jq . .pi/settings.json >/dev/null || die ".pi/settings.json is not valid JSON"

  mkdir -p "$WORK_DIR"
  grep -qxF ".work/" .gitignore 2>/dev/null || echo ".work/" >> .gitignore

  log "Phase 2 complete. .pi/* config ready."
  confirm "Proceed to epic loop?" || { log "Stopped after Phase 2"; exit 0; }
}

# ============================================================================
# Epic loop
# ============================================================================

get_next_epic() {
  # Ask pi to read PROJECT_STATE.md and return the next undone epic ID,
  # or 'ALL_DONE' if every epic has status [x]. Format-tolerant.
  pi -p "Read PROJECT_STATE.md §6 Implementation Plan. Print ONLY the ID of the
first epic whose status is not [x] DONE. If all are DONE, print exactly 'ALL_DONE'.
Print nothing else — no markdown, no commentary, no quotes — just the ID or 'ALL_DONE' as the only output." \
    2>/dev/null | tail -1 | tr -d '[:space:]'
}

run_epic() {
  local epic="$1"
  section "Epic $epic"

  # Allow pi to exit non-zero; we inspect the log to determine outcome via markers.
  pi_headless "Read PROJECT_STATE.md and project_spec.md fully. Implementing epic $epic.

Workflow:
1. If this epic is in the AGENTS.md 'Big epics to pre-split' list, FIRST split it in
   PROJECT_STATE.md §6 into substages (${epic}a, ${epic}b, ...) and STOP, writing
   '=== EPIC_SPLIT ===' on the last line.
2. Otherwise: ask oracle for a plan sanity-check against project_spec.md.
3. Have worker implement $epic.
4. Run review-loop on $epic with max 3 rounds.

Exit conditions (write the matching marker as the VERY LAST line):
- Review converged APPROVED →  '=== EPIC_DONE_APPROVED ==='
- 3 rounds exhausted        →  '=== EPIC_DONE_NEEDS_REVIEW ==='
- AGENTS.md stop condition  →  '=== EPIC_STOPPED === <reason>'
- Epic was pre-split        →  '=== EPIC_SPLIT ==='

Do not include the marker anywhere except the last line. Do not commit." \
    "epic-$epic.log" || true

  local last_line
  last_line=$(tail -1 "$LOG_DIR/epic-$epic.log" 2>/dev/null || echo "")

  case "$last_line" in
    *EPIC_DONE_APPROVED*)
      log "Epic $epic: APPROVED"
      finalize_epic "$epic"
      ;;
    *EPIC_SPLIT*)
      log "Epic $epic was split. Continuing to first substage on next iteration."
      ;;
    *EPIC_DONE_NEEDS_REVIEW*)
      log "Epic $epic: review did not converge in 3 rounds. Manual intervention needed."
      log "Resume with: pi-pipeline --from-epic $epic"
      exit 2
      ;;
    *EPIC_STOPPED*)
      log "Epic $epic stopped: $last_line"
      log "Resume with: pi-pipeline --from-epic $epic"
      exit 2
      ;;
    *)
      die "Epic $epic ended without a status marker. See $LOG_DIR/epic-$epic.log"
      ;;
  esac
}

finalize_epic() {
  local epic="$1"
  log "Finalizing $epic..."

  pi_headless "Epic $epic just passed review (verdict APPROVED). Finalize:

1. In PROJECT_STATE.md §6, change status of $epic from [~] IN_PROGRESS to [x] DONE.
2. Append an entry to §7 Completed Work Log for $epic using content from
   .work/impl-report-$epic.md (what was done, files touched, tests added, gates passed).
3. Refresh §8 Current Focus and §9 Next Steps to point at the next non-DONE epic.
4. Append the contents of .work/review-$epic.json issues into §12 Bugs & Fixes Log,
   each with disposition (FIXED in $epic, DEFERRED to <hardening-epic>, or DOCUMENTED in §10).
5. Stage everything and commit:
     git add -A
     git commit -m 'feat($epic): <one-line summary from .work/impl-report-$epic.md>'

Write '=== FINALIZED ===' on the very last line when done." \
    "finalize-$epic.log"

  tail -1 "$LOG_DIR/finalize-$epic.log" | grep -q "FINALIZED" \
    || die "Finalization marker missing for $epic. Check $LOG_DIR/finalize-$epic.log"
}

epic_loop() {
  section "Epic loop"

  [[ -f .pi/settings.json ]] || die ".pi/settings.json missing — run Phase 2 first"

  local epic
  if [[ -n "$FROM_EPIC" ]]; then
    epic="$FROM_EPIC"
    log "Resuming from explicit epic: $epic"
  else
    epic=$(get_next_epic)
  fi

  while true; do
    if [[ "$epic" == "ALL_DONE" || -z "$epic" ]]; then
      section "ALL EPICS COMPLETE"
      log "Pipeline finished. Review final PROJECT_STATE.md and consider tagging a release."
      return 0
    fi

    if ! $YOLO; then
      confirm "Run epic $epic now?" || { log "User stopped at $epic"; exit 0; }
    fi

    run_epic "$epic"
    epic=$(get_next_epic)
  done
}

# ============================================================================
# main
# ============================================================================

log "Pipeline starting. Logs: $LOG_DIR"
log "Mode: $($YOLO && echo YOLO || echo interactive)"

for t in pi jq git awk sed tee; do
  command -v "$t" >/dev/null 2>&1 || die "Required tool not found: $t (re-run installer)"
done

case "$FROM_PHASE" in
  "" | 0)
    phase0_spec
    phase1_design
    phase2_bootstrap
    epic_loop
    ;;
  1)        phase1_design; phase2_bootstrap; epic_loop ;;
  2)        phase2_bootstrap; epic_loop ;;
  3|epics)  epic_loop ;;
  *) die "Unknown --from-phase: $FROM_PHASE (use 0, 1, 2, or epics)" ;;
esac

section "Done."