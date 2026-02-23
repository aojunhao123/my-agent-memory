#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BASE_DEFAULT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
BASE="${AI_CONTEXT_DIR:-$BASE_DEFAULT}"

PROJECT=""
QUERY=""
MAX_TOKENS=1200
MAX_L2=3
OUT="-"
NO_L2=0

declare -a FILES=()
declare -a SOURCES=()
declare -a L2_PICKED=()

usage() {
  cat <<'USAGE'
Usage:
  ctx-pack.sh [options]

Options:
  --project <name>      Pack conventional files under memory/context for a project.
  --file <path>         Add file explicitly (repeatable).
  --query <text>        Query hint for selecting L2 files.
  --max-tokens <n>      Token budget (approx bytes/4), default 1200.
  --max-l2 <n>          Max L2 files when --project is used, default 3.
  --no-l2               Disable automatic L2 pickup.
  --out <file|->        Output file path or '-' for stdout (default '-').
  -h, --help            Show help.

Notes:
  - No implicit project fallback is used.
  - This command is capability-focused: gather/pack selected files only.
USAGE
}

err() {
  printf -- 'Error: %s\n' "$1" >&2
  exit 1
}

approx_tokens() {
  local path bytes
  path="$1"
  bytes="$(wc -c < "$path" | tr -d ' ')"
  printf -- '%s\n' "$(( (bytes + 3) / 4 ))"
}

contains_query() {
  local path text
  path="$1"
  text="$2"
  [ -n "$text" ] || return 1
  LC_ALL=C grep -qi --fixed-strings -- "$text" "$path" 2>/dev/null
}

add_source_if_exists() {
  local path
  path="$1"
  [ -f "$path" ] || return 0
  SOURCES+=("$path")
}

append_file() {
  local path required layer used_ref out_ref
  path="$1"
  required="$2"
  layer="$3"
  used_ref="$4"
  out_ref="$5"

  local used tok remain byte_limit
  used="$(cat "$used_ref")"
  tok="$(approx_tokens "$path")"

  if [ "$used" -ge "$MAX_TOKENS" ]; then
    return 1
  fi

  if [ $((used + tok)) -le "$MAX_TOKENS" ]; then
    {
      printf -- '\n## [%s] %s\n\n' "$layer" "$path"
      cat "$path"
      printf -- '\n'
    } >> "$out_ref"
    echo $((used + tok)) > "$used_ref"
    return 0
  fi

  if [ "$required" -eq 1 ]; then
    remain=$((MAX_TOKENS - used))
    [ "$remain" -gt 0 ] || return 1
    byte_limit=$((remain * 4))
    {
      printf -- '\n## [%s] %s (truncated)\n\n' "$layer" "$path"
      head -c "$byte_limit" "$path"
      printf -- '\n\n[Note] File truncated due to budget.\n'
    } >> "$out_ref"
    echo "$MAX_TOKENS" > "$used_ref"
    return 0
  fi

  return 1
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --project)
      PROJECT="${2:-}"
      shift 2
      ;;
    --file)
      FILES+=("${2:-}")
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
    --max-l2)
      MAX_L2="${2:-}"
      shift 2
      ;;
    --out)
      OUT="${2:-}"
      shift 2
      ;;
    --no-l2)
      NO_L2=1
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

# Explicit file list from caller.
for f in "${FILES[@]-}"; do
  case "$f" in
    /*) add_source_if_exists "$f" ;;
    *) add_source_if_exists "$BASE/$f" ;;
  esac
done

# Conventional files when project is explicitly provided.
if [ -n "$PROJECT" ]; then
  add_source_if_exists "$BASE/memory/user/profile.md"
  add_source_if_exists "$BASE/memory/user/preferences.md"
  add_source_if_exists "$BASE/memory/projects/$PROJECT/project-map.md"
  add_source_if_exists "$BASE/context/projects/$PROJECT/next-actions.md"

  if [ "$NO_L2" -eq 0 ]; then
    TMP_CAND="$(mktemp)"
    trap 'rm -f "$TMP_CAND"' EXIT

    if [ -d "$BASE/memory/projects/$PROJECT/decisions" ]; then
      find "$BASE/memory/projects/$PROJECT/decisions" -maxdepth 1 -type f -name '*.md' ! -name 'README.md' >> "$TMP_CAND" 2>/dev/null || true
    fi
    if [ -d "$BASE/context/projects/$PROJECT/sessions" ]; then
      find "$BASE/context/projects/$PROJECT/sessions" -maxdepth 1 -type f -name '*.md' ! -name 'README.md' >> "$TMP_CAND" 2>/dev/null || true
    fi

    if [ -s "$TMP_CAND" ]; then
      sort -r -u "$TMP_CAND" -o "$TMP_CAND"
      if [ -n "$QUERY" ]; then
        while IFS= read -r f; do
          if contains_query "$f" "$QUERY"; then
            L2_PICKED+=("$f")
            [ "${#L2_PICKED[@]}" -ge "$MAX_L2" ] && break
          fi
        done < "$TMP_CAND"
      fi

      if [ "${#L2_PICKED[@]}" -eq 0 ]; then
        while IFS= read -r f; do
          L2_PICKED+=("$f")
          [ "${#L2_PICKED[@]}" -ge "$MAX_L2" ] && break
        done < "$TMP_CAND"
      fi

      for f in "${L2_PICKED[@]-}"; do
        SOURCES+=("$f")
      done
    fi
  fi
fi

# de-duplicate sources while preserving first-seen order
if [ "${#SOURCES[@]}" -eq 0 ]; then
  err "no source files selected; provide --project and/or --file"
fi

TMP_SRC="$(mktemp)"
TMP_UNIQ="$(mktemp)"
TMP_USED="$(mktemp)"
TMP_OUT="$(mktemp)"
trap 'rm -f "$TMP_SRC" "$TMP_UNIQ" "$TMP_USED" "$TMP_OUT"' EXIT

for s in "${SOURCES[@]-}"; do
  printf -- '%s\n' "$s" >> "$TMP_SRC"
done
awk '!seen[$0]++' "$TMP_SRC" > "$TMP_UNIQ"

echo 0 > "$TMP_USED"

{
  printf -- '# Context Pack\n\n'
  printf -- '- Generated: %s\n' "$(date '+%Y-%m-%d %H:%M:%S')"
  [ -n "$PROJECT" ] && printf -- '- Project: `%s`\n' "$PROJECT"
  printf -- '- Budget: `%s tokens` (approx)\n' "$MAX_TOKENS"
  [ -n "$QUERY" ] && printf -- '- Query: `%s`\n' "$QUERY"
  printf -- '\n## Sources\n\n'
  while IFS= read -r s; do
    printf -- '- `%s`\n' "$s"
  done < "$TMP_UNIQ"
  printf -- '\n## Content\n'
} > "$TMP_OUT"

while IFS= read -r s; do
  if [ -n "$PROJECT" ] && [ "$s" = "$BASE/memory/user/profile.md" -o "$s" = "$BASE/memory/user/preferences.md" -o "$s" = "$BASE/memory/projects/$PROJECT/project-map.md" -o "$s" = "$BASE/context/projects/$PROJECT/next-actions.md" ]; then
    append_file "$s" 1 "BASE" "$TMP_USED" "$TMP_OUT" || true
  else
    append_file "$s" 0 "ADDON" "$TMP_USED" "$TMP_OUT" || true
  fi
done < "$TMP_UNIQ"

USED="$(cat "$TMP_USED")"
printf -- '\n## Result\n\n- Used budget: `%s/%s tokens` (approx)\n' "$USED" "$MAX_TOKENS" >> "$TMP_OUT"

if [ "$OUT" = '-' ]; then
  cat "$TMP_OUT"
else
  mkdir -p "$(dirname "$OUT")"
  cp "$TMP_OUT" "$OUT"
  printf -- 'Generated: %s\n' "$OUT"
fi
