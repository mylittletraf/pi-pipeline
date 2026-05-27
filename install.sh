#!/usr/bin/env bash
#
# pi-pipeline installer
# https://github.com/mylittletraf/pi-pipeline
#
# Assumes pi is already installed. Installs:
#   - missing system deps (git, jq, awk, sed)  via system package manager
#   - pi-subagents, pi-intercom        (pi extensions)
#   - phase0/1/2 prompts               → ~/.config/pi-pipeline/prompts
#   - pi-pipeline orchestrator         → ~/.local/bin/pi-pipeline
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/mylittletraf/pi-pipeline/main/install.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/mylittletraf/pi-pipeline/main/install.sh | bash -s -- --start
#   curl -fsSL https://raw.githubusercontent.com/mylittletraf/pi-pipeline/main/install.sh | bash -s -- -y --start

set -euo pipefail

REPO_URL="${PI_PIPELINE_REPO:-https://raw.githubusercontent.com/mylittletraf/pi-pipeline/main}"
CONFIG_DIR="${PI_PIPELINE_CONFIG_DIR:-$HOME/.config/pi-pipeline}"
PROMPTS_DIR="$CONFIG_DIR/prompts"
BIN_DIR="${PI_PIPELINE_BIN_DIR:-$HOME/.local/bin}"
WRAPPER_PATH="$BIN_DIR/pi-pipeline"

START_AFTER=false
AUTO_INSTALL_DEPS=false

# ---------- arg parsing ----------

while [[ $# -gt 0 ]]; do
  case "$1" in
    --start)                 START_AFTER=true; shift ;;
    --auto-install-deps|-y)  AUTO_INSTALL_DEPS=true; shift ;;
    -h|--help)
      cat <<EOF
Usage: install.sh [--start] [-y|--auto-install-deps]
  --start                       Launch pi-pipeline in the current directory after install
  -y, --auto-install-deps       Install missing system deps without prompting
EOF
      exit 0 ;;
    *) echo "Unknown arg: $1" >&2; exit 2 ;;
  esac
done

# ---------- pretty output ----------

if [[ -t 1 ]]; then
  B=$'\e[1m'; R=$'\e[31m'; G=$'\e[32m'; Y=$'\e[33m'; D=$'\e[2m'; X=$'\e[0m'
else
  B=""; R=""; G=""; Y=""; D=""; X=""
fi
say()  { echo; echo "${B}==>${X} ${B}$*${X}"; }
ok()   { echo "    ${G}✓${X} $*"; }
warn() { echo "${Y}    !${X} $*"; }
die()  { echo "${R}    ✗${X} $*" >&2; exit 1; }

# ---------- interactive helpers ----------

# Read a [Y/n] confirmation. Works under curl|bash by falling back to /dev/tty.
confirm() {
  local prompt="$1" def="${2:-y}"
  local hint="[Y/n]"; [[ "$def" == "n" ]] && hint="[y/N]"
  local ans
  if [[ -t 0 ]]; then
    read -r -p "$prompt $hint " ans
  elif [[ -e /dev/tty ]]; then
    read -r -p "$prompt $hint " ans < /dev/tty
  else
    # No TTY at all (truly headless, e.g. Docker without -t).
    # Don't auto-elevate to system installs; require explicit -y.
    echo "$prompt $hint (no TTY, treating as: no)"
    return 1
  fi
  ans="${ans:-$def}"
  [[ "$ans" =~ ^[Yy] ]]
}

# ---------- package manager support ----------

detect_pkg_manager() {
  if command -v brew    >/dev/null 2>&1; then echo brew;    return; fi
  if command -v apt-get >/dev/null 2>&1; then echo apt;     return; fi
  if command -v dnf     >/dev/null 2>&1; then echo dnf;     return; fi
  if command -v pacman  >/dev/null 2>&1; then echo pacman;  return; fi
  if command -v zypper  >/dev/null 2>&1; then echo zypper;  return; fi
  if command -v apk     >/dev/null 2>&1; then echo apk;     return; fi
  echo ""
}

# Translate generic tool name to package name for the chosen pkg manager.
# Note on awk: on most Linux distros (Debian/Ubuntu/Fedora/Arch/Alpine), the
# `gawk` package is the cleanest way to get a working `/usr/bin/awk` when
# none is present. On Alpine the package exists in the main repo. If a system
# has busybox-awk already, `command -v awk` succeeds during preflight and
# we never reach this function.
pkg_name_for() {
  local tool="$1" pm="$2"
  case "$tool" in
    awk)
      case "$pm" in
        apk) echo "gawk" ;;   # also available: busybox-extras (provides awk via busybox)
        *)   echo "gawk" ;;
      esac
      ;;
    *) echo "$tool" ;;
  esac
}

pkg_manager_label() {
  case "$1" in
    brew)   echo "Homebrew" ;;
    apt)    echo "apt (Debian/Ubuntu)" ;;
    dnf)    echo "dnf (Fedora/RHEL)" ;;
    pacman) echo "pacman (Arch)" ;;
    zypper) echo "zypper (openSUSE)" ;;
    apk)    echo "apk (Alpine)" ;;
    *)      echo "$1" ;;
  esac
}

install_via() {
  local pm="$1"; shift
  local pkgs=("$@")
  case "$pm" in
    brew)
      brew install "${pkgs[@]}"
      ;;
    apt)
      sudo apt-get update
      sudo apt-get install -y "${pkgs[@]}"
      ;;
    dnf)
      sudo dnf install -y "${pkgs[@]}"
      ;;
    pacman)
      sudo pacman -Sy --needed --noconfirm "${pkgs[@]}"
      ;;
    zypper)
      sudo zypper --non-interactive install "${pkgs[@]}"
      ;;
    apk)
      if ! sudo apk add --no-cache "${pkgs[@]}"; then
        # Some Alpine variants lack `gawk` in their configured repos.
        # Try a busybox-based fallback for awk.
        for p in "${pkgs[@]}"; do
          if [[ "$p" == "gawk" ]]; then
            sudo apk add --no-cache busybox-extras || true
          fi
        done
        # Re-verify after fallback; preflight loop will die() if still missing.
      fi
      ;;
    *) die "Unsupported package manager: $pm" ;;
  esac
}

# ---------- preflight ----------

say "Checking environment"

case "$(uname -s)" in
  Linux*)  ok "OS: Linux" ;;
  Darwin*) ok "OS: macOS" ;;
  *) die "Unsupported OS: $(uname -s). pi-pipeline supports Linux, macOS, and WSL." ;;
esac

# These MUST already be present — script can't bootstrap without them.
for hard in bash curl; do
  command -v "$hard" >/dev/null 2>&1 || die "$hard is required but not found in PATH."
done
ok "bash, curl"

# These will be auto-installed if missing.
INSTALLABLE_DEPS=(git jq awk sed)
missing=()
for cmd in "${INSTALLABLE_DEPS[@]}"; do
  if command -v "$cmd" >/dev/null 2>&1; then
    ok "$cmd"
  else
    missing+=("$cmd")
  fi
done

if (( ${#missing[@]} > 0 )); then
  PM=$(detect_pkg_manager)

  if [[ -z "$PM" ]]; then
    echo
    warn "Missing required tools: ${missing[*]}"
    warn "No supported package manager detected (brew/apt/dnf/pacman/zypper/apk)."
    echo
    echo "    Install them manually, then re-run this installer. Hints:"
    echo "      macOS:        install Homebrew first (https://brew.sh), then 'brew install ${missing[*]}'"
    echo "      Debian/Ubuntu: sudo apt-get install -y ${missing[*]/awk/gawk}"
    echo "      Fedora/RHEL:  sudo dnf install -y ${missing[*]/awk/gawk}"
    echo "      Arch:         sudo pacman -S --needed ${missing[*]/awk/gawk}"
    echo "      Alpine:       sudo apk add ${missing[*]/awk/gawk}"
    exit 1
  fi

  # Build the actual package list for this pkg manager.
  pkgs=()
  for tool in "${missing[@]}"; do
    pkgs+=("$(pkg_name_for "$tool" "$PM")")
  done

  echo
  warn "Missing required tools: ${missing[*]}"
  ok "Package manager: $(pkg_manager_label "$PM")"
  echo "    Will install: ${pkgs[*]}"
  if [[ "$PM" != "brew" ]]; then
    echo "    (requires sudo — you may be prompted for your password)"
  fi

  if $AUTO_INSTALL_DEPS; then
    say "Installing dependencies (--auto-install-deps)"
    install_via "$PM" "${pkgs[@]}"
  else
    if confirm "Install these now?"; then
      say "Installing dependencies"
      install_via "$PM" "${pkgs[@]}"
    else
      die "Aborted by user. Install ${missing[*]} manually and re-run, or use --auto-install-deps."
    fi
  fi

  # Verify everything is actually present after install.
  for tool in "${missing[@]}"; do
    command -v "$tool" >/dev/null 2>&1 \
      || die "$tool still not found after install attempt. Check package $(pkg_name_for "$tool" "$PM") for $(pkg_manager_label "$PM")."
    ok "$tool now available"
  done
fi

# ---------- pi presence check (required, NOT installed by this script) ----------

say "Checking pi (must be pre-installed)"

if ! command -v pi >/dev/null 2>&1; then
  echo
  die "$(cat <<EOF
pi is not installed.

pi-pipeline does not install pi for you — install it first, configure
your model provider, then re-run this installer.

  Install pi:
    ${D}npm install -g @earendil-works/pi-coding-agent${X}

  Configure your model provider (Anthropic / OpenAI / OpenRouter / etc.):
    ${D}pi${X}     # first run opens provider setup in TUI

  Docs:
    ${D}https://pi.dev/docs/latest${X}

After pi works (you can run 'pi' and it prompts for input), re-run:
  ${D}curl -fsSL $REPO_URL/install.sh | bash${X}
EOF
)"
fi
ok "pi found: $(command -v pi)"
ok "pi version: $(pi --version 2>/dev/null || echo 'version unknown')"

PI_CONFIG_DIR="${PI_HOME:-$HOME/.pi}"
if [[ ! -d "$PI_CONFIG_DIR" ]]; then
  warn "pi config dir ($PI_CONFIG_DIR) not found — you may not have configured a model provider yet."
  warn "After install, run 'pi' once in TUI to set up before launching the pipeline."
fi

# ---------- install pi extensions ----------

say "Installing pi extensions"
if pi install npm:pi-subagents 2>&1 | sed 's/^/    /'; then
  ok "pi-subagents installed"
else
  warn "pi-subagents install reported issues — retry: pi install npm:pi-subagents"
fi
if pi install npm:pi-intercom 2>&1 | sed 's/^/    /'; then
  ok "pi-intercom installed (optional, for blocking decisions)"
else
  warn "pi-intercom install reported issues — optional, skip if not needed"
fi

# ---------- download prompts ----------

say "Installing prompts to $PROMPTS_DIR"
mkdir -p "$PROMPTS_DIR"
for f in phase0-spec.md phase1-design.md phase2-bootstrap.md; do
  curl -fsSL "$REPO_URL/prompts/$f" -o "$PROMPTS_DIR/$f"
  ok "$f"
done

# ---------- download pipeline script ----------

say "Installing pipeline script"
mkdir -p "$CONFIG_DIR"
curl -fsSL "$REPO_URL/bin/pi-pipeline.sh" -o "$CONFIG_DIR/pi-pipeline.sh"
chmod +x "$CONFIG_DIR/pi-pipeline.sh"
ok "$CONFIG_DIR/pi-pipeline.sh"

mkdir -p "$BIN_DIR"
cat > "$WRAPPER_PATH" <<EOF
#!/usr/bin/env bash
# pi-pipeline wrapper — installed by pi-pipeline installer
export PIPELINE_PROMPTS_DIR="\${PIPELINE_PROMPTS_DIR:-$PROMPTS_DIR}"
exec "$CONFIG_DIR/pi-pipeline.sh" "\$@"
EOF
chmod +x "$WRAPPER_PATH"
ok "$WRAPPER_PATH"

# ---------- PATH check ----------

if ! echo ":$PATH:" | grep -q ":$BIN_DIR:"; then
  warn "$BIN_DIR is not in your PATH."
  echo
  echo "    Add this to your shell rc (~/.bashrc, ~/.zshrc, ~/.profile, etc.):"
  echo
  echo "      ${D}export PATH=\"$BIN_DIR:\$PATH\"${X}"
  echo
  echo "    Then either restart the shell or run:  source ~/.bashrc"
fi

# ---------- summary ----------

cat <<EOF

${G}${B}✓ pi-pipeline installed.${X}

  ${D}Prompts: $PROMPTS_DIR
  Script:  $CONFIG_DIR/pi-pipeline.sh
  Wrapper: $WRAPPER_PATH${X}

${B}Quick start:${X}
  ${D}mkdir my-project && cd my-project${X}
  ${D}pi-pipeline${X}                  # pipeline will ask for your idea inline if idea.md is missing
  ${D}pi-pipeline --yolo${X}           # autonomous, no confirmations
  ${D}pi-pipeline --help${X}           # all options

EOF

if $START_AFTER; then
  say "Launching pi-pipeline in $(pwd)"
  if [[ -e /dev/tty ]]; then
    exec "$WRAPPER_PATH" < /dev/tty
  else
    exec "$WRAPPER_PATH"
  fi
fi