# Changelog

本项目的所有重要变更都将记录在此文件中。

格式基于 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.0.0/)，
并遵循[语义化版本](https://semver.org/lang/zh-CN/)。

## [Unreleased]

### 新增
- **钩子默认开启**：新增 `templates/settings.claude.json`，把 `PreToolUse` 注册进
  `.claude/settings.json`；`init.sh --enable-hooks` / `init.ps1 -EnableHooks` 一步到位写入，
  默认引导询问、非交互默认开启，消除"钩子默认 disabled"这一最易踩的坑。
- 安装器新增 `--no-hooks` / `-NoHooks` 显式跳过；已存在 settings.json 时**智能合并**
  `hooks.PreToolUse` 并保留原有配置（需 `jq` 或 `python3`，缺则提示手动合并）。
- 文档与脚本口径统一：`SECURITY.md`、`templates/TESTING.md`、`Makefile.vibe`、
  `pre-tool-use.sh` 中"钩子默认 disabled"的旧表述全部改为"安装器默认开启"。

### 修复
- **CI exit 126**：`.github/workflows/self-test.yml` 与 `templates/ci/ci.yml` 中脚本改为
  `bash scripts/...` 调用（不再依赖可执行位，规避 zip/Windows 丢 `+x` 导致的 126），
  并给脚本补 `+x` 可执行位；`Makefile.vibe` 的 `verify` / `verify-fast` / `contract` /
  `deps` 四条 `vibe-guard.sh` 调用同样加 `bash` 前缀。
- **Node 20 废弃警告**：`actions/checkout@v4` 升级为 `@v5`，消除
  "Node.js 20 is deprecated" 警告。

### 计划中
- 真实可跑的样板项目（含真测试 + 真覆盖率），替换当前 `examples/` 的文档级示例
- 按包管理器解析的真实依赖检查，替换当前极简粗匹配实现
- 变异测试集成（位置已在 `TESTING.md` 预留）

## [0.1.0] - 2026-11-26

首个可用版本：契约文件系统 + 硬门禁 + 双平台一键初始化。

### 新增
- **契约文件系统**：`AGENTS.md` / `PROJECT.md` / `SPEC.md` / `ARCHITECTURE.md` /
  `TASKS.md` / `TESTING.md` / `SESSION_ROUTINE.md` / `DECISIONS.md` / `PITFALLS.md`
  及 `DESIGN/_TEMPLATE/`，契约先于代码、先读后做。
- **硬门禁层**：`scripts/vibe-guard.sh`（`verify` / `verify-fast` / `contract` /
  `deps` / `scope` / `guard-check` / `hook`），脚本缺失或命令不存在一律
  fail-closed（exit 2）；`templates/hooks/pre-tool-use.sh` 拦截危险 git、受保护
  路径、跨 TASK 写入、AI 禁写 PITFALLS、改架构需 ADR、新增依赖需登记六类动作。
- **一键初始化**：`init.sh`（macOS/Linux，已实跑验证幂等与 fail-closed）、
  `init.ps1`（Windows PowerShell，UTF-8 BOM，未在沙盒实跑）。
- **入口提示词**：`00-INIT_PROMPT.md` 两阶段（出初稿 → 逐轮补齐）+ 自检步骤。
- **仓库自身 CI**：`.github/workflows/self-test.yml` 跑脚本语法、init 幂等、
  fail-closed 自检与 schema 漂移检查；`guard-check` 断言在桩转真校验后自动逼摘容错。
- **发布件**：LICENSE(MIT)、.gitignore、CHANGELOG、CONTRIBUTING、SECURITY、README 徽章。

### 已知限制
- `scripts/project-verify.sh` 为 fail-closed 桩，需按项目真实测试命令填实后才转真校验。
- 钩子经 `init --enable-hooks` 默认开启；仅 `--no-hooks` 保持 disabled，且需**重开会话**后生效。
- 受保护路径默认写死 `src/auth/ src/crypto/ src/security/`（hook 另含 `src/payment`），
  需按项目改 `VIBE_PROTECTED_PATHS`。
- 门禁只覆盖机器可判定的部分，三个 Gate 仍需人工拍板；钩子是快速护栏不是安全边界。

[Unreleased]: https://github.com/Ynter/vibe-contract/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/Ynter/vibe-contract/releases/tag/v0.1.0
