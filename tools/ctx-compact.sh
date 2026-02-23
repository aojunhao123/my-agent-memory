#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BASE_DEFAULT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
BASE="${AI_CONTEXT_DIR:-$BASE_DEFAULT}"

PROJECT=""
KEEP=12
APPLY=0

usage() {
  cat <<'USAGE'
Usage:
  ctx-compact.sh --project <name> [--keep <n>] [--apply]

Notes:
  - Dry-run by default.
  - With --apply, old sessions beyond keep are moved to sessions/archive/.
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
    --keep)
      KEEP="${2:-}"
      shift 2
      ;;
    --apply)
      APPLY=1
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

[ -n "$PROJECT" ] || err '--project is required'

CTX_PROJ_DIR="$BASE/context/projects/$PROJECT"
SESSIONS_DIR="$CTX_PROJ_DIR/sessions"
ARCHIVE_DIR="$SESSIONS_DIR/archive"
REPORT="$CTX_PROJ_DIR/memory-health.md"

[ -d "$SESSIONS_DIR" ] || err "sessions dir missing: $SESSIONS_DIR"
mkdir -p "$ARCHIVE_DIR"

TMP_SESS="$(mktemp)"
TO_ARCHIVE="$(mktemp)"
trap 'rm -f "$TMP_SESS" "$TO_ARCHIVE"' EXIT

find "$SESSIONS_DIR" -maxdepth 1 -type f -name '*.md' ! -name 'README.md' | sort -r > "$TMP_SESS" || true
TOTAL="$(wc -l < "$TMP_SESS" | tr -d ' ')"

if [ "$TOTAL" -gt "$KEEP" ]; then
  tail -n +$((KEEP + 1)) "$TMP_SESS" > "$TO_ARCHIVE"
fi

if [ "$APPLY" -eq 1 ] && [ -s "$TO_ARCHIVE" ]; then
  while IFS= read -r f; do
    mv "$f" "$ARCHIVE_DIR/"
  done < "$TO_ARCHIVE"
fi

ACTIVE_AFTER="$(find "$SESSIONS_DIR" -maxdepth 1 -type f -name '*.md' ! -name 'README.md' | wc -l | tr -d ' ')"
ARCHIVE_COUNT="$(find "$ARCHIVE_DIR" -maxdepth 1 -type f -name '*.md' | wc -l | tr -d ' ')"

{
  printf -- '# Memory Health\n\n'
  printf -- '- Generated: %s\n' "$(date '+%Y-%m-%d %H:%M:%S')"
  printf -- '- Project: `%s`\n' "$PROJECT"
  printf -- '- Mode: `%s`\n' "$( [ "$APPLY" -eq 1 ] && printf -- 'apply' || printf -- 'dry-run' )"

  printf -- '\n## Stats\n\n'
  printf -- '- sessions before: `%s`\n' "$TOTAL"
  printf -- '- sessions active: `%s`\n' "$ACTIVE_AFTER"
  printf -- '- sessions archived: `%s`\n' "$ARCHIVE_COUNT"
  printf -- '- keep threshold: `%s`\n' "$KEEP"

  if [ -s "$TO_ARCHIVE" ]; then
    printf -- '\n## Archive Candidates\n\n'
    while IFS= read -r f; do
      printf -- '- `%s`\n' "$f"
    done < "$TO_ARCHIVE"
  fi
} > "$REPORT"

printf -- 'Generated: %s\n' "$REPORT"
if [ "$APPLY" -eq 1 ] && [ -s "$TO_ARCHIVE" ]; then
  printf -- 'Archived old sessions to: %s\n' "$ARCHIVE_DIR"
fi
