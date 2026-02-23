# 会话：上下文系统初始化

日期：2026-02-23

## 背景
用户希望为后续 `yamlresume` 协作建立可持久化的上下文系统。

## 关键问题
- 协作文档存放在哪里？
- 新会话无法自动继承记忆时，是否需要额外沉淀用户偏好与认知？

## 关键结论
- 默认存储位置：`~/Documents/ai-context/`。
- 贡献者个人协作文档不进入开源仓库目录。
- 新会话默认从零开始，需要通过上下文文件回灌。
- 项目上下文与用户偏好上下文都需要维护。
- 协作主语言设为中文。

## 涉及文件
- `~/Documents/ai-context/index.md`
- `~/Documents/ai-context/user-profile.md`
- `~/Documents/ai-context/collaboration-preferences.md`
- `~/Documents/ai-context/bootstrap-prompt.md`
- `~/Documents/ai-context/projects/yamlresume/project-map.md`
- `~/Documents/ai-context/projects/yamlresume/decisions/README.md`
- `~/Documents/ai-context/projects/yamlresume/sessions/README.md`
- `~/Documents/ai-context/projects/yamlresume/sessions/2026-02-23-context-bootstrap.md`
- `~/Documents/ai-context/projects/yamlresume/next-actions.md`

## 下一步
- 进入实现问答阶段，每轮对话更新一条 `sessions`。
- 稳定决策同步写入 `decisions`。
