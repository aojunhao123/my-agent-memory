#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BASE_DEFAULT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
BASE="${AI_CONTEXT_DIR:-$BASE_DEFAULT}"

QUERY=""
PROJECT=""
MAX=30
FILES_ONLY=0

declare -a PATHS=()
declare -a FINAL_PATHS=()

usage() {
  cat <<'USAGE'
Usage:
  ctx-search.sh --query <text> [options]

Options:
  --project <name>    Search under memory/projects/<name> + context/projects/<name>.
  --path <path>       Add custom search path (repeatable, abs or relative to base).
  --max <n>           Limit output lines (default 30).
  --files-only        Output unique matching file paths only.
  -h, --help          Show help.

Notes:
  - Default scope (no --project/--path): base memory/ + context/.
  - This command only searches and returns evidence. It does not decide workflow.
USAGE
}

err() {
  printf -- 'Error: %s\n' "$1" >&2
  exit 1
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --query)
      QUERY="${2:-}"
      shift 2
      ;;
    --project)
      PROJECT="${2:-}"
      shift 2
      ;;
    --path)
      PATHS+=("${2:-}")
      shift 2
      ;;
    --max)
      MAX="${2:-}"
      shift 2
      ;;
    --files-only)
      FILES_ONLY=1
      shift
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

[ -d "$BASE" ] || err "base dir not found: $BASE"
[ -n "$QUERY" ] || err "--query is required"

if [ -n "$PROJECT" ]; then
  [ -d "$BASE/memory/projects/$PROJECT" ] && PATHS+=("$BASE/memory/projects/$PROJECT")
  [ -d "$BASE/context/projects/$PROJECT" ] && PATHS+=("$BASE/context/projects/$PROJECT")
fi

if [ "${#PATHS[@]}" -eq 0 ]; then
  [ -d "$BASE/memory" ] && PATHS+=("$BASE/memory")
  [ -d "$BASE/context" ] && PATHS+=("$BASE/context")
fi

if [ "${#PATHS[@]}" -eq 0 ]; then
  err "no searchable paths found"
fi

TMP_PATHS="$(mktemp)"
TMP_FINAL="$(mktemp)"
trap 'rm -f "$TMP_PATHS" "$TMP_FINAL"' EXIT

for p in "${PATHS[@]}"; do
  case "$p" in
    /*) printf -- '%s\n' "$p" >> "$TMP_PATHS" ;;
    *) printf -- '%s\n' "$BASE/$p" >> "$TMP_PATHS" ;;
  esac
done

awk '!seen[$0]++' "$TMP_PATHS" | while IFS= read -r p; do
  [ -e "$p" ] && printf -- '%s\n' "$p" >> "$TMP_FINAL"
done

while IFS= read -r p; do
  [ -n "$p" ] && FINAL_PATHS+=("$p")
done < "$TMP_FINAL"

[ "${#FINAL_PATHS[@]}" -gt 0 ] || err "all search paths are missing"

if [ "$FILES_ONLY" -eq 1 ]; then
  rg -n --no-heading --color never -S -- "$QUERY" "${FINAL_PATHS[@]}" \
    | awk -F: '{print $1}' \
    | awk '!seen[$0]++' \
    | head -n "$MAX"
else
  rg -n --no-heading --color never -S -- "$QUERY" "${FINAL_PATHS[@]}" | head -n "$MAX"
fi
