# yamlresume 项目地图

最后更新：2026-02-23

## 仓库
- 本地路径（示例）：`/Users/ajh/ajh-fork/yamlresume`

## 包结构概览
- `packages/core`：核心数据模型与逻辑。
- `packages/json2yamlresume`：转换工具。
- `packages/cli`：命令行入口与命令实现。
- `packages/create-yamlresume`：项目脚手架/初始化。

## 常用命令（pnpm）
- 全量构建：`pnpm build`
- 代码检查（格式/静态检查/类型）：`pnpm check`
- 全量测试：`pnpm test`
- 包级单测：`pnpm <package> test <path/to/test>`

## 协作约定
- 贡献者个人上下文统一在 `~/Documents/ai-context/`，默认不写入仓库。

## 待补充
- 模块边界与调用关系细化。
- 关键数据流。
- 易错点与历史坑位。
