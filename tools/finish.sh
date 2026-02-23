#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BASE_DEFAULT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
BASE="${AI_CONTEXT_DIR:-$BASE_DEFAULT}"
TOOLS="$BASE/tools"

PROJECT=""
TOPIC=""
BACKGROUND=""
QUESTION=""
TARGET_FILE=""

declare -a CONCLUSIONS=()
declare -a NEXTS=()

usage() {
  cat <<'USAGE'
Usage:
  finish.sh --topic <topic> [options]

Options:
  --project <name>
  --target-file <path>
  --background <text>
  --question <text>
  --conclusion <text>   (repeatable)
  --next <text>         (repeatable)

Notes:
  - Optional helper wrapper only.
  - It forwards to ctx-log.sh.
USAGE
}

err() {
  printf -- 'Error: %s\n' "$1" >&2
  exit 1
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --project)
      PROJECT="${2:-}"
      shift 2
      ;;
    --topic)
      TOPIC="${2:-}"
      shift 2
      ;;
    --target-file)
      TARGET_FILE="${2:-}"
      shift 2
      ;;
    --background)
      BACKGROUND="${2:-}"
      shift 2
      ;;
    --question)
      QUESTION="${2:-}"
      shift 2
      ;;
    --conclusion)
      CONCLUSIONS+=("${2:-}")
      shift 2
      ;;
    --next)
      NEXTS+=("${2:-}")
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      err "unknown arg: $1"
      ;;
  esac
done

[ -x "$TOOLS/ctx-log.sh" ] || err "missing tool: $TOOLS/ctx-log.sh"
[ -n "$TOPIC" ] || err '--topic is required'

if [ "${#CONCLUSIONS[@]}" -eq 0 ]; then
  CONCLUSIONS+=("Session finished; details are in conversation and file changes.")
fi
if [ "${#NEXTS[@]}" -eq 0 ]; then
  NEXTS+=("Continue implementation or validation as needed.")
fi

cmd=("$TOOLS/ctx-log.sh" --topic "$TOPIC")
[ -n "$PROJECT" ] && cmd+=(--project "$PROJECT")
[ -n "$TARGET_FILE" ] && cmd+=(--target-file "$TARGET_FILE")
[ -n "$BACKGROUND" ] && cmd+=(--background "$BACKGROUND")
[ -n "$QUESTION" ] && cmd+=(--question "$QUESTION")

for c in "${CONCLUSIONS[@]}"; do
  cmd+=(--conclusion "$c")
done
for n in "${NEXTS[@]}"; do
  cmd+=(--next "$n")
done

"${cmd[@]}"
printf -- 'STATUS=%s\n' 'session-persisted'
