#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BASE_DEFAULT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
BASE="${AI_CONTEXT_DIR:-$BASE_DEFAULT}"

PROJECT=""
TOPIC=""
TITLE=""
BACKGROUND=""
QUESTION=""
TARGET_FILE=""
FORCE=0
CREATE_PROJECT=0

declare -a CONCLUSIONS=()
declare -a NEXTS=()
declare -a FILES=()
declare -a CMDS=()

usage() {
  cat <<'USAGE'
Usage:
  ctx-log.sh --topic <topic> [options]

Options:
  --project <name>       Target project for session log.
  --target-file <path>   Write directly to a specific file (overrides --project layout).
  --create-project       Create project sessions directory if missing.
  --title <text>
  --background <text>
  --question <text>      Repeatable.
  --conclusion <text>    Repeatable.
  --next <text>          Repeatable.
  --file <path>          Repeatable.
  --command <cmd>        Repeatable.
  --force
  -h, --help
USAGE
}

err() {
  printf -- 'Error: %s\n' "$1" >&2
  exit 1
}

slugify() {
  local s
  s="$1"
  s="$(printf -- '%s' "$s" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' '-')"
  s="${s#-}"
  s="${s%-}"
  printf -- '%s' "$s"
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
    --title)
      TITLE="${2:-}"
      shift 2
      ;;
    --background)
      BACKGROUND="${2:-}"
      shift 2
      ;;
    --question)
      QUESTION+="${2:-}"$'\n'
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
    --file)
      FILES+=("${2:-}")
      shift 2
      ;;
    --command)
      CMDS+=("${2:-}")
      shift 2
      ;;
    --target-file)
      TARGET_FILE="${2:-}"
      shift 2
      ;;
    --create-project)
      CREATE_PROJECT=1
      shift
      ;;
    --force)
      FORCE=1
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

[ -n "$TOPIC" ] || err '--topic is required'
[ -d "$BASE" ] || err "base dir not found: $BASE"

if [ -n "$TARGET_FILE" ] && [ -n "$PROJECT" ]; then
  err 'use either --project or --target-file, not both'
fi

if [ -z "$TARGET_FILE" ]; then
  [ -n "$PROJECT" ] || err 'provide --project or --target-file'
  SESSIONS_DIR="$BASE/context/projects/$PROJECT/sessions"
  if [ ! -d "$SESSIONS_DIR" ]; then
    if [ "$CREATE_PROJECT" -eq 1 ]; then
      mkdir -p "$SESSIONS_DIR"
    else
      err "sessions dir missing: $SESSIONS_DIR (use --create-project)"
    fi
  fi

  DATE_STR="$(date '+%Y-%m-%d')"
  TOPIC_SLUG="$(slugify "$TOPIC")"
  [ -n "$TOPIC_SLUG" ] || TOPIC_SLUG='note'
  HASH="$(printf -- '%s' "$TOPIC" | shasum | awk '{print substr($1,1,6)}')"
  TARGET_FILE="$SESSIONS_DIR/${DATE_STR}-${TOPIC_SLUG}-${HASH}.md"
else
  mkdir -p "$(dirname "$TARGET_FILE")"
fi

if [ -f "$TARGET_FILE" ] && [ "$FORCE" -ne 1 ]; then
  err "file exists: $TARGET_FILE (use --force)"
fi

[ -n "$TITLE" ] || TITLE="$TOPIC"
DATE_STR="$(date '+%Y-%m-%d')"

{
  printf -- '# Session: %s\n\n' "$TITLE"
  printf -- 'Date: %s\n\n' "$DATE_STR"

  printf -- '## Background\n'
  [ -n "$BACKGROUND" ] && printf -- '%s\n\n' "$BACKGROUND" || printf -- '- TBD\n\n'

  printf -- '## Questions\n'
  if [ -n "$QUESTION" ]; then
    while IFS= read -r q; do
      [ -n "$q" ] && printf -- '- %s\n' "$q"
    done <<< "$QUESTION"
    printf -- '\n'
  else
    printf -- '- TBD\n\n'
  fi

  printf -- '## Conclusions\n'
  if [ "${#CONCLUSIONS[@]}" -gt 0 ]; then
    for c in "${CONCLUSIONS[@]}"; do
      printf -- '- %s\n' "$c"
    done
    printf -- '\n'
  else
    printf -- '- TBD\n\n'
  fi

  printf -- '## Files\n'
  if [ "${#FILES[@]}" -gt 0 ]; then
    for f in "${FILES[@]}"; do
      printf -- '- `%s`\n' "$f"
    done
    printf -- '\n'
  else
    printf -- '- None\n\n'
  fi

  printf -- '## Commands\n'
  if [ "${#CMDS[@]}" -gt 0 ]; then
    for c in "${CMDS[@]}"; do
      printf -- '- `%s`\n' "$c"
    done
    printf -- '\n'
  else
    printf -- '- None\n\n'
  fi

  printf -- '## Next\n'
  if [ "${#NEXTS[@]}" -gt 0 ]; then
    for n in "${NEXTS[@]}"; do
      printf -- '- %s\n' "$n"
    done
    printf -- '\n'
  else
    printf -- '- TBD\n'
  fi
} > "$TARGET_FILE"

printf -- 'Generated: %s\n' "$TARGET_FILE"
