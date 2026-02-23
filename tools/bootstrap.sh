#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BASE="$(cd -- "$SCRIPT_DIR/.." && pwd)"
LINK_DIR="${HOME}/.local/bin"
NO_SHELL=0
DRY_RUN=0
FORCE=0
RC_FILE=""

INSTALL_SKILL=1
SKILL_WORKSPACE=""
SKILL_NAME="my-agent-memory-autopilot"
SKILL_FORCE=0

usage() {
  cat <<'USAGE'
Usage:
  bootstrap.sh [options]

Options:
  --link-dir <dir>        Directory for command symlinks (default ~/.local/bin)
  --rc-file <path>        Shell rc file to patch (default: detect from $SHELL)
  --no-shell              Skip shell rc updates
  --dry-run               Print actions only
  --force                 Replace existing managed shell block
  --no-skill              Skip skill installation
  --skill-workspace <dir> Workspace where .agents/skills should be generated (default: $HOME)
  --skill-name <name>     Skill directory name (default: my-agent-memory-autopilot)
  --skill-force           Overwrite existing generated SKILL.md
  -h, --help

After bootstrap, commands are available:
  ctx-pack, ctx-log, ctx-search, ctx-compact, ctx-start, ctx-finish, ctx-install-skill
USAGE
}

err() {
  printf -- 'Error: %s\n' "$1" >&2
  exit 1
}

do_cmd() {
  if [ "$DRY_RUN" -eq 1 ]; then
    printf -- '[dry-run] %s\n' "$*"
  else
    "$@"
  fi
}

detect_rc() {
  if [ -n "$RC_FILE" ]; then
    return
  fi
  case "$(basename "${SHELL:-}")" in
    zsh) RC_FILE="$HOME/.zshrc" ;;
    bash) RC_FILE="$HOME/.bashrc" ;;
    *) RC_FILE="$HOME/.zshrc" ;;
  esac
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --link-dir)
      LINK_DIR="${2:-}"
      shift 2
      ;;
    --rc-file)
      RC_FILE="${2:-}"
      shift 2
      ;;
    --no-shell)
      NO_SHELL=1
      shift
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    --force)
      FORCE=1
      shift
      ;;
    --no-skill)
      INSTALL_SKILL=0
      shift
      ;;
    --skill-workspace)
      SKILL_WORKSPACE="${2:-}"
      shift 2
      ;;
    --skill-name)
      SKILL_NAME="${2:-}"
      shift 2
      ;;
    --skill-force)
      SKILL_FORCE=1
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

[ -n "$SKILL_WORKSPACE" ] || SKILL_WORKSPACE="$HOME"

do_cmd mkdir -p "$BASE/memory/user" "$BASE/memory/projects" "$BASE/context/projects" "$BASE/context/runtime"

if [ ! -f "$BASE/memory/user/profile.md" ]; then
  if [ "$DRY_RUN" -eq 1 ]; then
    printf -- '[dry-run] create %s\n' "$BASE/memory/user/profile.md"
  else
    cat > "$BASE/memory/user/profile.md" <<'DOC'
# User Profile

- Name: TBD
- Role: TBD
- Long-term goals: TBD
DOC
  fi
fi

if [ ! -f "$BASE/memory/user/preferences.md" ]; then
  if [ "$DRY_RUN" -eq 1 ]; then
    printf -- '[dry-run] create %s\n' "$BASE/memory/user/preferences.md"
  else
    cat > "$BASE/memory/user/preferences.md" <<'DOC'
# Collaboration Preferences

- Language: TBD
- Communication style: TBD
- Coding preferences: TBD
DOC
  fi
fi

for f in "$BASE/tools"/*.sh; do
  [ -f "$f" ] && do_cmd chmod +x "$f"
done

do_cmd mkdir -p "$LINK_DIR"
for pair in \
  "ctx-pack:$BASE/tools/ctx-pack.sh" \
  "ctx-log:$BASE/tools/ctx-log.sh" \
  "ctx-search:$BASE/tools/ctx-search.sh" \
  "ctx-compact:$BASE/tools/ctx-compact.sh" \
  "ctx-start:$BASE/tools/start.sh" \
  "ctx-finish:$BASE/tools/finish.sh" \
  "ctx-install-skill:$BASE/tools/install-skill.sh"
do
  name="${pair%%:*}"
  target="${pair#*:}"
  do_cmd ln -sf "$target" "$LINK_DIR/$name"
done

if [ "$NO_SHELL" -eq 0 ]; then
  detect_rc
  [ -n "$RC_FILE" ] || err 'failed to detect shell rc file'

  START='# >>> my-agent-memory >>>'
  END='# <<< my-agent-memory <<<'
  BLOCK="$START
export AI_CONTEXT_DIR=\"$BASE\"
export PATH=\"$LINK_DIR:\$PATH\"
$END"

  if [ "$DRY_RUN" -eq 1 ]; then
    printf -- '[dry-run] patch shell rc: %s\n' "$RC_FILE"
  else
    mkdir -p "$(dirname "$RC_FILE")"
    [ -f "$RC_FILE" ] || touch "$RC_FILE"

    if grep -qF "$START" "$RC_FILE"; then
      if [ "$FORCE" -eq 1 ]; then
        tmp="$(mktemp)"
        awk -v s="$START" -v e="$END" '
          $0==s{skip=1; next}
          $0==e{skip=0; next}
          skip==0{print}
        ' "$RC_FILE" > "$tmp"
        mv "$tmp" "$RC_FILE"
        printf -- '\n%s\n' "$BLOCK" >> "$RC_FILE"
      fi
    else
      printf -- '\n%s\n' "$BLOCK" >> "$RC_FILE"
    fi
  fi
fi

if [ "$INSTALL_SKILL" -eq 1 ]; then
  if [ "$DRY_RUN" -eq 1 ]; then
    printf -- '[dry-run] %s/tools/install-skill.sh --workspace %s --name %s%s\n' \
      "$BASE" "$SKILL_WORKSPACE" "$SKILL_NAME" "$( [ "$SKILL_FORCE" -eq 1 ] && printf -- ' --force' || printf -- '' )"
  else
    install_cmd=("$BASE/tools/install-skill.sh" --workspace "$SKILL_WORKSPACE" --name "$SKILL_NAME")
    [ "$SKILL_FORCE" -eq 1 ] && install_cmd+=(--force)
    "${install_cmd[@]}"
  fi
fi

printf -- 'Bootstrap complete.\n'
printf -- 'Base dir: %s\n' "$BASE"
printf -- 'Commands linked in: %s\n' "$LINK_DIR"
if [ "$NO_SHELL" -eq 0 ]; then
  printf -- 'Reload your shell: source %s\n' "$RC_FILE"
else
  printf -- 'Set env manually: export AI_CONTEXT_DIR="%s"\n' "$BASE"
  printf -- 'Add PATH manually: export PATH="%s:$PATH"\n' "$LINK_DIR"
fi
if [ "$INSTALL_SKILL" -eq 1 ]; then
  printf -- 'Skill installed in: %s/.agents/skills/%s\n' "$SKILL_WORKSPACE" "$SKILL_NAME"
fi
