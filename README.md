# 📜 Vibe Contract

[![CI](https://github.com/Ynter/vibe-contract/actions/workflows/self-test.yml/badge.svg)](https://github.com/Ynter/vibe-contract/actions/workflows/self-test.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)](./CHANGELOG.md)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](./CONTRIBUTING.md)

> 面向 AI 协作开发的**契约文件系统 + 机械门禁**。把「契约先于代码、先读后做、里程碑过 Gate」固化为仓库内文件，每次会话 AI 先读契约再动手；再把纸面红线编译成「以非零状态退出的命令」，让 Agent 不是「被劝着守规矩」，而是「守不住就报错」。

Vibe Contract 解决的是 Vibe Coding 最致命的失败模式——**语义漂移**：同一个需求换个会话重新生成，代码和现网冲突；规则写在 AGENTS.md 里，AI 长任务里注意力一漂移就口头答应、实际绕过。本项目的答案是：**契约文件负责让 Agent 知道，`vibe-guard.sh` + `pre-tool-use.sh` + `ci.yml` 负责让 Agent 不能不遵守。**

---

## ✨ 功能特性

- **契约文件系统**：`PROJECT` / `SPEC` / `ARCHITECTURE` / `TASKS` / `TESTING` 五份核心契约 + `AGENTS` / `SESSION_ROUTINE` / `DECISIONS` / `PITFALLS` 四份规定动作，AI 每次开会话先读 `AGENTS.md` 再开工。
- **SPEC 版本锁定**：`spec_version` 贯穿始终，`DESIGN` 只按版本号引用、`CLOSEOUT` 对照引用版本而非最新版，堵住「对着旧描述重新生成」。
- **ADR 强制流程**：接口契约变更必须先写 `DECISIONS` 的 ADR → 再改 `ARCHITECTURE` → 最后改代码，顺序不可颠倒。
- **机械门禁（本版核心）**：`vibe-guard.sh` 统一入口 + `PreToolUse` 钩子硬拦截 + `lefthook` pre-commit/pre-push + GitHub Actions，**每条 MUST 红线都配一个会 `exit` 非 0 的命令**。
- **Fail-Closed 设计**：脚本缺失、命令不存在、桩未填实，一律 `exit 2` 拦住，绝不错把「命令没找到」当成放行。
- **桩→真校验自动切换**：`guard-check` 断言——你一旦把 `project-verify.sh` 从 fail-closed 桩填成真校验却忘了摘 CI 容错，门禁会主动报红，不用你「记得」。
- **双平台一键初始化**：`init.sh`（macOS/Linux，已实跑验证）+ `init.ps1`（Windows PowerShell，已真机验证），一条命令装好门禁骨架。
- **跨 harness 通用**：契约以 `AGENTS.md`（Linux 基金会 Agentic AI Foundation 开放标准）为单源，Claude Code / Codex / Cursor / Qoder / WorkBuddy / CodeBuddy / ZCode / dsh 均可读。

## 🧱 设计哲学

| 层 | 放什么 | 强制手段 |
|---|---|---|
| 危险动作必须阻止 | 禁 force push、禁 `--no-verify`、禁碰受保护路径 | **PreToolUse 钩子**（阻断） |
| 能被编译器/CI 判断 | 类型错误、格式、覆盖率阈值 | **CI + lint + test**（非零退出） |
| 全局恒真项目约定 | 技术栈锁版本、目录约定 | **AGENTS.md / PROJECT.md**（上下文注入） |
| 特定场景流程 | 新增依赖、接口变更、里程碑收口 | **SKILL / DESIGN / Gate 人审** |

> ⚠️ 一句实话：规则文件只是「上下文」，不是「强制执行」。真正不能破的规矩，得靠 `hook` / `CI` / 权限去卡。本项目的价值就在补上这一层。

## 🚀 快速开始

### 方式一：一键初始化（推荐）

```bash
# 1. 建项目、放入本仓库（目录名保持 vibe-contract）
mkdir myproj && cd myproj && git init
cp -r /path/to/vibe-contract .

# 2. 一条命令装门禁 + 开启钩子 + 首次自检（macOS / Linux）
bash vibe-contract/init.sh --enable-hooks

# Windows（PowerShell）：
# powershell -ExecutionPolicy Bypass -File vibe-contract\init.ps1 -EnableHooks
# Windows（装了 Git Bash）也可：bash vibe-contract/init.sh --enable-hooks
```

`init.sh` 会自动：`git init`（幂等）→ 装 `scripts/vibe-guard.sh`、`.vibe/hooks/`、`Makefile`、`.github/workflows/ci.yml` → **写入 `.claude/settings.json` 开启 PreToolUse 钩子** → `chmod +x` → 跑 `make verify-fast`。**首次自检预期 fail-closed 非零退出**（桩未填实），这是设计如此，不是出错。

**钩子开关三选一**（默认会引导询问，非交互环境默认开启）：

| 参数 | 行为 |
|---|---|
| （默认 / 无参数） | 安装后**引导询问**是否写入钩子；非交互环境默认写入 |
| `--enable-hooks`（PS：`-EnableHooks`） | **一步到位**：非交互地写入 `.claude/settings.json` 开启 PreToolUse |
| `--no-hooks`（PS：`-NoHooks`） | 只装脚本，不碰 settings.json，钩子保持 disabled |

> 已存在 `.claude/settings.json` 时会**智能合并** `hooks.PreToolUse`、保留你原有配置（需 `jq` 或 `python3`，缺则提示手动合并）。

### 方式二：发提示词让 AI 落地契约

初始化后，打开 [`00-INIT_PROMPT.md`](./00-INIT_PROMPT.md)，复制「提示词正文」发给 AI、填好末尾「本轮已知信息」。AI 会在 `contract/` 生成 5 份契约初稿 + 复制其余文档 + 把门禁接好 + 自检。详见 [`START_HERE.md`](./START_HERE.md)。

### 方式三：手动装核心 4 件（最小集）

```bash
cp templates/{AGENTS,PROJECT,SPEC,TESTING}.md .
cp scripts/vibe-guard.sh scripts/ && cp templates/Makefile.vibe Makefile
cp templates/hooks/pre-tool-use.sh .vibe/hooks/ && chmod +x scripts/vibe-guard.sh .vibe/hooks/*.sh
make verify-fast   # 预期 fail-closed
```

## ⚙️ 配置

| 环境变量 | 说明 | 默认 |
|---|---|---|
| `VIBE_COVERAGE_THRESHOLD` | 覆盖率门禁阈值（%） | `80` |
| `VIBE_PROTECTED_PATHS` | 受保护路径（改动需 ADR） | `src/auth/ src/crypto/ src/security/` |
| `VIBE_HOOKS_ENABLED` | 启用 PreToolUse 硬拦截 | `1`（`--enable-hooks` 写入 settings 后自动生效） |

> ✅ **钩子不再默认 disabled**：`init.sh --enable-hooks` / `init.ps1 -EnableHooks` 会在安装时把 `PreToolUse` 写进 `.claude/settings.json`，一步到位。只有显式 `--no-hooks` 才保持关闭。不写这段配置等于没装门禁——现在这一步已由安装器自动完成。重开 Claude Code 会话后钩子生效。

## 📡 门禁一览

| 命令 / 钩子 | 作用 | 失败行为 |
|---|---|---|
| `make verify` | 全量门禁：lint + typecheck + test + coverage + contract | 非零退出 |
| `make verify-fast` | 快速预检（本地提交前） | 非零退出 |
| `vibe-guard.sh contract` | 校验契约完整性与版本一致性 | 缺文件 fail-closed `exit 2` |
| `vibe-guard.sh guard-check` | 桩→真校验后逼摘 CI 容错 | 不一致 `exit 1` |
| `pre-tool-use.sh` | 拦 R1~R6：危险 git / 受保护路径 / 跨 TASK 写 / AI 禁写 PITFALLS / 改架构无 ADR / 新增依赖未登记 | 阻断 `exit 2` |
| `lefthook`（pre-commit/pre-push） | staged lint、增量 typecheck | 非零退出 |
| `.github/workflows/self-test.yml` | 仓库自身 CI：语法 + 幂等 + fail-closed + 漂移检查 | 红 |

## 📂 项目结构

```
vibe-contract/
├── 00-INIT_PROMPT.md        # 入口提示词（复制正文发给 AI）
├── START_HERE.md            # 三步上手 + 分平台指引
├── README.md / README.QUICKSTART.md
├── init.sh / init.ps1       # 双平台一键初始化
├── scripts/
│   ├── vibe-guard.sh        # 门禁统一入口（fail-closed）
│   └── project-verify.sh    # 项目校验桩（待填真实测试命令）
├── templates/
│   ├── AGENTS.md / PROJECT.md / SPEC.md / ARCHITECTURE.md / TASKS.md / TESTING.md
│   ├── SESSION_ROUTINE.md / DECISIONS.md / PITFALLS.md
│   ├── DESIGN/_TEMPLATE/    # 任务级模板（DESIGN / M-REPORT / M-CLOSEOUT / CLOSEOUT）
│   ├── Makefile.vibe
│   ├── hooks/               # pre-tool-use.sh + lefthook.yml
│   └── ci/ci.yml
├── .vibe/hooks/             # 钩子备好副本，可直接使用
├── examples/                # 填好的样板 + 门禁拦截示例
├── LICENSE / .gitignore / CHANGELOG.md / CONTRIBUTING.md / SECURITY.md
└── .github/workflows/self-test.yml
```

## 📚 文档

- [`START_HERE.md`](./START_HERE.md) —— 三步上手（含 Windows / macOS / Linux 分平台命令）
- [`README.QUICKSTART.md`](./README.QUICKSTART.md) —— 5 分钟核心 4 件精简版
- [`CONTRIBUTING.md`](./CONTRIBUTING.md) —— 贡献规范（含「模板只读、改动走 ADR」核心规则）
- [`CHANGELOG.md`](./CHANGELOG.md) —— 版本记录与已知限制
- [`SECURITY.md`](./SECURITY.md) —— 漏洞报告渠道与安全边界声明
- [`examples/`](./examples/) —— 样板项目与门禁拦截实测输出

## 🗺️ 路线图

- [ ] 更多 harness 适配器（Cursor rules / Copilot 指令直出）
- [ ] `project-verify.sh` 多语言样例（Python / Go / Node 现成模板）
- [ ] 变异测试集成（对治「假通过」）
- [ ] 契约条款市场（社区共享可复用 MUST 规则）
- [ ] 受保护路径 / 依赖登记改为按包管理器真实解析

## ⚠️ 已知边界

1. 钩子是快速护栏，不是安全边界——真约束仍要靠 CI / 服务端 / 沙箱复核。
2. `project-verify.sh` 是 fail-closed 桩，需按你项目的真实测试命令填实，门禁才从「拦住一切」切到「真校验」。
3. 门禁只覆盖机器可判定部分，三个 Gate（里程碑收口 / 架构变更 / 项目收尾）仍需人拍板。
4. `init.sh` 已在 macOS/Linux 实跑、`init.ps1` 已在 Windows PowerShell 真机验证；如遇环境相关的解析报错请提 Issue，Windows 装了 Git Bash 时也可用 `init.sh`。

## 🤝 贡献

欢迎 Issue / PR。提交前请：① 确认改动不碰 `vibe-contract/` 只读模板（如需改动请先开 ADR）；② 运行 `bash init.sh && make verify-fast` 确认 fail-closed 正常；③ 更新 `CHANGELOG.md`。详见 [`CONTRIBUTING.md`](./CONTRIBUTING.md)。

## 📄 许可证

本项目采用 [MIT License](./LICENSE)。

⭐ 如果 Vibe Contract 帮你少踩了一次「AI 语义漂移」的坑，欢迎 Star！
