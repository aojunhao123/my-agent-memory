#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BASE_DEFAULT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
MEMORY_BASE="${AI_CONTEXT_DIR:-$BASE_DEFAULT}"

WORKSPACE="$HOME"
NAME="my-agent-memory-autopilot"
FORCE=0
DRY_RUN=0

usage() {
  cat <<'USAGE'
Usage:
  install-skill.sh [options]

Options:
  --workspace <dir>    Target workspace where .agents/skills is created (default: $HOME)
  --name <skill-name>  Skill directory name (default: my-agent-memory-autopilot)
  --force              Overwrite existing SKILL.md
  --dry-run            Print actions only
  -h, --help

Notes:
  - Codex reads skills from <workspace>/.agents/skills/<name>/SKILL.md
  - This script generates a skill that uses ctx-search/ctx-pack/ctx-log from AI_CONTEXT_DIR.
USAGE
}

err() {
  printf -- 'Error: %s\n' "$1" >&2
  exit 1
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --workspace)
      WORKSPACE="${2:-}"
      shift 2
      ;;
    --name)
      NAME="${2:-}"
      shift 2
      ;;
    --force)
      FORCE=1
      shift
      ;;
    --dry-run)
      DRY_RUN=1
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

[ -n "$WORKSPACE" ] || err '--workspace cannot be empty'
[ -n "$NAME" ] || err '--name cannot be empty'

SKILL_DIR="$WORKSPACE/.agents/skills/$NAME"
SKILL_FILE="$SKILL_DIR/SKILL.md"

if [ -f "$SKILL_FILE" ] && [ "$FORCE" -ne 1 ]; then
  printf -- "Skill already exists, skip: %s\n" "$SKILL_FILE"
  exit 0
fi

if [ "$DRY_RUN" -eq 1 ]; then
  printf -- '[dry-run] mkdir -p %s\n' "$SKILL_DIR"
  printf -- '[dry-run] write %s\n' "$SKILL_FILE"
  printf -- 'Skill install preview complete.\n'
  exit 0
fi

mkdir -p "$SKILL_DIR"

TMP_TEMPLATE="$(mktemp)"
trap 'rm -f "$TMP_TEMPLATE"' EXIT

cat > "$TMP_TEMPLATE" <<'DOC'
---
name: __SKILL_NAME__
description: Load and persist external memory via ctx-search/ctx-pack/ctx-log, with AI-driven project selection.
---

# My Agent Memory Autopilot

Use this skill when the user asks for context continuity, persistent memory loading/saving, cross-session recall, or external memory synchronization.

## Principles

- Scripts provide capabilities only; do not hardcode project fallbacks.
- Let AI choose project scope using user query, cwd, and search evidence.
- Treat `context/runtime/*` as derived output, not source of truth.

## Base Path

Use the following base path in commands:

```bash
BASE="${AI_CONTEXT_DIR:-__MEMORY_BASE__}"
```

If tools are missing under `$BASE/tools`, ask the user to run bootstrap.

## Load Memory (Start Phase)

1. Decide if the current request needs memory context.
2. Discover evidence files first:

```bash
"$BASE/tools/ctx-search.sh" --query "<user query>" --max 20
```

3. If a likely project is identified, search with project scope:

```bash
"$BASE/tools/ctx-search.sh" --project "<project>" --query "<user query>" --max 20
```

4. Build context pack.

Project mode:

```bash
"$BASE/tools/ctx-pack.sh" --project "<project>" --query "<user query>" --out -
```

File mode (when project is unclear):

```bash
"$BASE/tools/ctx-pack.sh" --query "<user query>" --file "<path1>" --file "<path2>" --out -
```

5. Summarize 3-5 key facts before continuing task execution.

## Persist Memory (Finish Phase)

Persist only durable conclusions and next actions.

Project-scoped write:

```bash
"$BASE/tools/ctx-log.sh" --project "<project>" --create-project --topic "<topic>" --conclusion "<conclusion>" --next "<next step>"
```

If project is unclear, write to a neutral project bucket:

```bash
"$BASE/tools/ctx-log.sh" --project "general" --create-project --topic "<topic>" --conclusion "<conclusion>" --next "<next step>"
```

## Guardrails

- Never store secrets/tokens/passwords in memory files.
- Do not invent project names; infer from evidence.
- Prefer explicit file evidence before writing high-impact memory updates.
DOC

sed -e "s|__SKILL_NAME__|$NAME|g" -e "s|__MEMORY_BASE__|$MEMORY_BASE|g" "$TMP_TEMPLATE" > "$SKILL_FILE"

printf -- 'Generated: %s\n' "$SKILL_FILE"
printf -- 'Skill name: %s\n' "$NAME"
printf -- 'Workspace: %s\n' "$WORKSPACE"
