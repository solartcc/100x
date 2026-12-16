#!/usr/bin/env bash
set -euo pipefail

# Read-only bridge to invoke local Antigravity CLI (agy) with Gemini Neon
# for Phase 1 divergent 100x exploration from inside Codex.

MODEL="gemini-4-neon-high"
TIMEOUT="10m"
WORKDIR="$(pwd)"
PROMPT_FILE=""
OUT_FILE=""
ERR_FILE=""
USE_SANDBOX=1

usage() {
  cat <<'EOF'
Usage: explore_with_agy.sh --prompt-file <file> [options]

Options:
  --prompt-file <file>  Required. File containing the read-only exploration prompt.
  --cwd <dir>           Git directory to snapshot (default: current directory).
  --model <model>       agy model ID (default: gemini-4-neon-high).
  --timeout <dur>       agy --print-timeout duration (default: 10m).
  --out <file>          Save verified stdout outside the source repository.
  --err <file>          Save agy diagnostics outside the source repository.
  --no-sandbox          Disable agy --sandbox (sandbox is enabled by default).
  -h, --help            Show this help message.
EOF
}

require_arg() {
  local flag="$1"
  local remaining="$2"
  if [[ "$remaining" -lt 2 ]]; then
    echo "Error: $flag requires a value." >&2
    usage >&2
    exit 2
  fi
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --prompt-file) require_arg "$1" "$#"; PROMPT_FILE="$2"; shift 2 ;;
    --cwd) require_arg "$1" "$#"; WORKDIR="$2"; shift 2 ;;
    --model) require_arg "$1" "$#"; MODEL="$2"; shift 2 ;;
    --timeout) require_arg "$1" "$#"; TIMEOUT="$2"; shift 2 ;;
    --out) require_arg "$1" "$#"; OUT_FILE="$2"; shift 2 ;;
    --err) require_arg "$1" "$#"; ERR_FILE="$2"; shift 2 ;;
    --no-sandbox) USE_SANDBOX=0; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
done

if [[ -z "$PROMPT_FILE" || ! -r "$PROMPT_FILE" ]]; then
  echo "Error: --prompt-file is required and must be readable." >&2
  exit 2
fi

if [[ ! -d "$WORKDIR" ]]; then
  echo "Error: --cwd directory does not exist: $WORKDIR" >&2
  exit 2
fi

resolve_agy() {
  if [[ -n "${AGY_BIN_OVERRIDE:-}" ]]; then
    if [[ -x "$AGY_BIN_OVERRIDE" ]]; then
      printf '%s\n' "$AGY_BIN_OVERRIDE"
      return 0
    fi
    return 1
  fi
  if [[ -x "$HOME/.local/bin/agy" ]]; then
    printf '%s\n' "$HOME/.local/bin/agy"
    return 0
  fi
  if command -v agy >/dev/null 2>&1; then
    command -v agy
    return 0
  fi
  local found=""
  if [[ -x "/bin/zsh" ]]; then
    found="$(/bin/zsh -lic 'command -v agy' 2>/dev/null | tail -n 1 || true)"
  elif [[ -x "/bin/bash" ]]; then
    found="$(/bin/bash -lc 'command -v agy' 2>/dev/null | tail -n 1 || true)"
  fi
  if [[ -n "$found" && -x "$found" ]]; then
    printf '%s\n' "$found"
    return 0
  fi
  return 1
}

AGY_BIN="$(resolve_agy || true)"
if [[ -z "$AGY_BIN" ]]; then
  echo "Error: local 'agy' CLI not found." >&2
  exit 127
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
CMD=("$AGY_BIN" --model "$MODEL" --mode plan --print-timeout "$TIMEOUT")
if [[ "$USE_SANDBOX" -eq 1 ]]; then
  CMD+=(--sandbox)
fi

exec python3 -B "$SCRIPT_DIR/run_in_snapshot.py" \
  "$WORKDIR" "$PROMPT_FILE" "$OUT_FILE" "$ERR_FILE" "${CMD[@]}"
