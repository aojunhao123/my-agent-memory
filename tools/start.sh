#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BASE_DEFAULT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
BASE="${AI_CONTEXT_DIR:-$BASE_DEFAULT}"
TOOLS="$BASE/tools"

PROJECT=""
QUERY=""
MAX_TOKENS=1200
OUT=""

declare -a FILES=()

usage() {
  cat <<'USAGE'
Usage:
  start.sh [--project <name>] [--query <text>] [--max-tokens <n>] [--out <file>]

Notes:
  - Optional helper wrapper only.
  - If --project is omitted, this script uses ctx-search to collect likely files from query.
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
    --query)
      QUERY="${2:-}"
      shift 2
      ;;
    --max-tokens)
      MAX_TOKENS="${2:-}"
      shift 2
      ;;
    --out)
      OUT="${2:-}"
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

[ -x "$TOOLS/ctx-pack.sh" ] || err "missing tool: $TOOLS/ctx-pack.sh"
[ -x "$TOOLS/ctx-search.sh" ] || err "missing tool: $TOOLS/ctx-search.sh"

mkdir -p "$BASE/context/runtime"
if [ -z "$OUT" ]; then
  if [ -n "$PROJECT" ]; then
    OUT="$BASE/context/runtime/ctx-pack-${PROJECT}.md"
  else
    OUT="$BASE/context/runtime/ctx-pack-auto.md"
  fi
fi

if [ -n "$PROJECT" ]; then
  "$TOOLS/ctx-pack.sh" --project "$PROJECT" --query "$QUERY" --max-tokens "$MAX_TOKENS" --out "$OUT"
else
  [ -n "$QUERY" ] || err 'provide --query when --project is omitted'

  TMP_FILES="$(mktemp)"
  trap 'rm -f "$TMP_FILES"' EXIT
  "$TOOLS/ctx-search.sh" --query "$QUERY" --files-only --max 8 > "$TMP_FILES" || true

  while IFS= read -r f; do
    [ -n "$f" ] && FILES+=("$f")
  done < "$TMP_FILES"

  if [ "${#FILES[@]}" -eq 0 ]; then
    [ -f "$BASE/memory/user/profile.md" ] && FILES+=("$BASE/memory/user/profile.md")
    [ -f "$BASE/memory/user/preferences.md" ] && FILES+=("$BASE/memory/user/preferences.md")
  fi
  [ "${#FILES[@]}" -gt 0 ] || err 'no candidate files found for pack'

  cmd=("$TOOLS/ctx-pack.sh" --query "$QUERY" --max-tokens "$MAX_TOKENS" --out "$OUT")
  for f in "${FILES[@]-}"; do
    cmd+=(--file "$f")
  done
  "${cmd[@]}"
fi

printf -- 'PACK_FILE=%s\n' "$OUT"
printf -- 'SUMMARY_HINT=%s\n' 'Read PACK_FILE and extract 3-5 key facts before working.'
