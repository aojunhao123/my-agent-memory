# my-agent-memory

面向 AI 协作的文件系统外部记忆方案，支持通过 Git 在多设备间同步。

## 设计原则

- 脚本提供原子能力（read/search/pack/log/compact），而不是绑定固定工作流。
- 项目选择由 AI 或调用方上下文决定，不使用硬编码兜底策略。
- `context/runtime/` 是派生产物，默认被 git 忽略。
- Skill 负责编排（何时加载/写入），脚本负责能力本身。

## 快速开始

```bash
git clone https://github.com/aojunhao123/my-agent-memory
cd my-agent-memory
./tools/bootstrap.sh
```

这一步会完成三件事：

- 命令链接（`ctx-pack`、`ctx-search`、`ctx-log`、`ctx-compact`、`ctx-start`、`ctx-finish`、`ctx-install-skill`）
- Shell 环境变量 `AI_CONTEXT_DIR` 的配置
- 在 `$HOME/.agents/skills/my-agent-memory-autopilot/SKILL.md` 生成全局 skill

完成后，Codex 可从 `~/.agents/skills` 全局发现该 skill。

## Skill 安装模式

默认全局安装：

```bash
ctx-install-skill
```

安装到指定工作区（仅当你有意使用项目本地 skill 时）：

```bash
ctx-install-skill --workspace /path/to/your/project
```

## 目录结构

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
  runtime/        # 派生 pack 文件（gitignored）

tools/
  bootstrap.sh
  install-skill.sh
  ctx-pack.sh
  ctx-search.sh
  ctx-log.sh
  ctx-compact.sh
  start.sh        # 可选封装
  finish.sh       # 可选封装
```

## 原子命令

- `ctx-search`：按查询检索 memory/context 证据。
- `ctx-pack`：将选中文件打包为一个上下文 bundle。
- `ctx-log`：追加一条会话记忆记录。
- `ctx-compact`：按保留策略归档旧会话。
- `ctx-start` / `ctx-finish`：基于原子命令构建的可选封装。

## 说明

- 不使用默认硬编码项目兜底。
- `AI_CONTEXT_DIR` 可覆盖仓库根目录作为基础目录。
- Runtime 文件属于派生产物；事实来源在 `memory/` 和 `context/projects/` 下。
