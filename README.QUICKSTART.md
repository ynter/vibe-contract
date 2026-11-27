# ⚡ Vibe Contract 快速开始

[![CI](https://github.com/Ynter/vibe-contract/actions/workflows/self-test.yml/badge.svg)](https://github.com/Ynter/vibe-contract/actions/workflows/self-test.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)](./CHANGELOG.md)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](./CONTRIBUTING.md)

> 5 分钟跑通**核心 4 件**。完整说明见 [`README.md`](./README.md)——本文件只解决一件事：**先跑起来，再谈方法论。**
> 不要一上来就上全套 9 个契约文件——那是进阶，不是入口。

---

## 🎯 目标与前提

跑完这份快速开始，你会有一个**能拦住 AI 跑偏**的最小门禁：`make verify-fast` 能跑、`pre-tool-use.sh` 能阻断危险动作。

前提：

- 一个 Git 仓库（新项目、已有项目都行）
- 本机装了 `git`、`bash`、`jq`；Node / Python / Go 任一 + 你的测试框架
- 一个支持 PreToolUse 钩子的 harness（Claude Code / Codex / ZCode / dsh / Qoder / WorkBuddy 均可，见主 README 适配表）

## 🚀 方式一：一键初始化（推荐）

```bash
# 建项目、放入本仓库（目录名保持 vibe-contract）
mkdir myproj && cd myproj && git init
cp -r /path/to/vibe-contract .

# macOS / Linux：
bash vibe-contract/init.sh --enable-hooks

# Windows（PowerShell，已真机验证）：
# powershell -ExecutionPolicy Bypass -File vibe-contract\init.ps1 -EnableHooks
# Windows（装了 Git Bash）也可：bash vibe-contract/init.sh --enable-hooks
```

一条命令自动完成：`git init`（幂等）→ 装 `scripts/vibe-guard.sh`、`.vibe/hooks/`、`Makefile`、`.github/workflows/ci.yml` → **写入 `.claude/settings.json` 开启 PreToolUse 钩子** → `chmod +x` → 跑首次自检。

> 不想自动开钩子就去掉 `--enable-hooks`（默认会引导询问），或用 `--no-hooks` / `-NoHooks` 显式跳过。

> ⚠️ **首次自检预期 fail-closed 非零退出**（`project-verify.sh` 还是桩），这是设计如此，不是出错——填好真实测试命令后才会转为真校验。

## 🧩 方式二：手动装核心 4 件（想看清每一步）

### ① 拷贝最小集（30 秒）

```bash
# 在你的项目根目录
mkdir -p scripts DESIGN/_TEMPLATE .vibe/hooks .claude
cp /path/to/vibe-contract/templates/{AGENTS,PROJECT,SPEC,TESTING}.md .
cp /path/to/vibe-contract/scripts/vibe-guard.sh scripts/
cp /path/to/vibe-contract/templates/Makefile.vibe Makefile
cp /path/to/vibe-contract/templates/hooks/pre-tool-use.sh .vibe/hooks/
cp /path/to/vibe-contract/templates/hooks/lefthook.yml .
chmod +x scripts/vibe-guard.sh .vibe/hooks/pre-tool-use.sh
```

### ② 填 3 处占位（2 分钟）

- `PROJECT.md` 第 1 节：项目名、一句话目标、**非目标**
- `PROJECT.md` 第 6 节：安装 / 启动 / 测试 / 本地预检的真实命令
- `SPEC.md` 元信息 + 第 4 节：本迭代的第一批 `AC-1`、`AC-2`

> 其余小节可以先留空占位，**不要删**——AI 读到空节会按「未定义」处理并停下来提问（这正是我们要的）。

### ③ 接上你的测试（1 分钟）

`vibe-guard.sh` 只约定「覆盖率不达标就非零退出」，不替你写测试。填 `scripts/project-verify.sh`：

```bash
#!/usr/bin/env bash
set -euo pipefail
THRESHOLD="${1:-80}"
# ↓ 换成你项目的真实命令
npm run lint && npm run typecheck && npm test -- --coverage
COV=$(jq -r '.total.lines.pct' coverage/coverage-summary.json)
awk -v c="$COV" -v t="$THRESHOLD" 'BEGIN{exit !(c>=t)}' || exit 1
```

### ④ 装钩子 + 启用 PreToolUse（1 分钟）

> ✅ 走「方式一 `--enable-hooks`」的话，这一步**已经自动完成**了，可跳过。下面是手动模式才需要的：

```bash
npx lefthook install    # 或 pip install lefthook / brew install lefthook
```

最省事：直接复制仓库自带的 settings 模板（已含 PreToolUse 注册）：

```bash
cp /path/to/vibe-contract/templates/settings.claude.json .claude/settings.json
```

或手写 `.claude/settings.json`（其他 harness 见主 README 适配表）：

```json
{
  "hooks": {
    "PreToolUse": [{
      "matcher": "Bash|Write|Edit|MultiEdit|NotebookEdit",
      "hooks": [{"type": "command", "command": "bash .vibe/hooks/pre-tool-use.sh", "timeout": 10}]
    }]
  }
}
```

> ⚠️ 不写这段配置等于没装门禁。一键安装已替你写好；手动模式请务必补上，重开会话后生效。

## ✅ 验证门禁真的生效（30 秒）

```bash
# 探针 1：碰受保护路径，应被 R2 阻断
echo "x" > src/auth/probe.ts && git add src/auth/probe.ts
git commit -m "probe"                               # 预期被 R2 阻断，非零退出

# 探针 2：跨 TASK 目录写入，应被 R3 阻断
make task-start TASK=DESIGN/TASK-001-demo
mkdir -p DESIGN/TASK-003-x && echo "x" > DESIGN/TASK-003-x/DESIGN.md
                                                    # 预期被 R3 阻断
```

两条都被拦住 → 门禁装好了。（此时 `make verify-fast` 因桩未填实而 fail-closed 非零退出，属正常。）

现在可以开第一个 AI 会话：

```
先读 AGENTS.md，确认理解后再动手。
本次是项目级会话：帮我起草 TASK-001 的 DESIGN.md。
```

## 📡 装好之后你会用到

| 命令 | 作用 | 失败行为 |
|---|---|---|
| `make verify` | 全量门禁：lint + typecheck + test + coverage + contract | 非零退出 |
| `make verify-fast` | 快速预检（本地提交前） | 桩未填实时 fail-closed `exit 2` |
| `vibe-guard.sh contract` | 校验契约完整性与版本一致性 | 缺文件 fail-closed `exit 2` |
| `pre-tool-use.sh` | 拦 R1~R6 危险动作 | 阻断 `exit 2` |

## 🌱 进阶：什么时候上全套

出现以下任一信号，就把 `templates/` 里剩下的契约文档补上：

- 任务开始跨多个会话、M2 会话忘了 M1 做到哪 → 上 `DESIGN/` 四件套 + `TASKS.md`
- 多人 / 多会话并行改同一个仓库 → 上 `ARCHITECTURE.md` 第 3 节接口契约 + `DECISIONS.md`
- AI 在同一个坑里踩了第二次 → 让 AI 提议，你审核后写入 `PITFALLS.md`
- 需要向队友 / 老板解释「为什么这么选」 → 补 `DECISIONS.md` ADR

**完整版不是目标，是长出来的。** 更多见 [`README.md`](./README.md) 与 [`START_HERE.md`](./START_HERE.md)。

## 📄 许可证

本项目采用 [MIT License](./LICENSE)。

⭐ 如果这 5 分钟帮你少踩了一次「AI 语义漂移」的坑，欢迎 Star！
