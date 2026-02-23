# my-agent-memory

Filesystem-based external memory for AI collaboration, designed for Git sync across devices.

[中文版本](./README.zh-CN.md)

## Design Principles

- Scripts provide atomic capabilities (read/search/pack/log/compact), not rigid workflow decisions.
- Project selection is decided by AI or caller context, not hardcoded fallbacks.
- `context/runtime/` is derived output and ignored by git by default.
- Skill handles orchestration (when to load/write), scripts handle capability.

## Quick Start

```bash
git clone https://github.com/aojunhao123/my-agent-memory
cd my-agent-memory
./tools/bootstrap.sh
```

This bootstraps three things:

- command links (`ctx-pack`, `ctx-search`, `ctx-log`, `ctx-compact`, `ctx-start`, `ctx-finish`, `ctx-install-skill`)
- `AI_CONTEXT_DIR` shell environment setup
- global skill generation in `$HOME/.agents/skills/my-agent-memory-autopilot/SKILL.md`

After that, Codex can discover the skill globally from `~/.agents/skills`.

## Skill Installation Modes

Default global install:

```bash
ctx-install-skill
```

Install to a specific workspace (only if you intentionally want project-local skills):

```bash
ctx-install-skill --workspace /path/to/your/project
```

## Directory Layout

```text
memory/
  user/
    profile.md
    preferences.md
  projects/
    <project>/
      project-map.md
      decisions/

context/
  projects/
    <project>/
      next-actions.md
      sessions/
  runtime/        # derived packs (gitignored)

tools/
  bootstrap.sh
  install-skill.sh
  ctx-pack.sh
  ctx-search.sh
  ctx-log.sh
  ctx-compact.sh
  start.sh        # optional wrapper
  finish.sh       # optional wrapper
```

## Atomic Commands

- `ctx-search`: search memory/context evidence by query.
- `ctx-pack`: pack selected files into one context bundle.
- `ctx-log`: append a session memory note.
- `ctx-compact`: archive old sessions by keep policy.
- `ctx-start` / `ctx-finish`: optional wrappers built on top of atomic commands.

## Notes

- No default hardcoded project fallback is used.
- `AI_CONTEXT_DIR` can override the repository root as base dir.
- Runtime files are derived artifacts; source-of-truth is under `memory/` and `context/projects/`.
