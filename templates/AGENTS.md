# AGENTS.md — AI 协作入口

> 本文件是工具原生入口（Cursor / Claude Code / Copilot / Qoder / ZCode 等会自动读取或可配置读取）。
> 它只做一件事：把 AI 引导到契约文档。详细规则不写在这里，写在这里会漂移。
>
> 本项目使用**契约文档驱动协作**。契约文档在仓库根目录，任务级设计文档在 `DESIGN/`。

## 第一步：判断会话类型

开工前先判断本次是哪种会话：

- **项目级会话**：规划、跨任务决策、基础设施搭建、契约变更
- **任务级会话**：推进某一个 `TASK-xxx` 的某个里程碑

## 第二步：按类型读文件

### 项目级会话必读（按顺序）

1. `PROJECT.md` — 项目身份、技术栈、红线、宏观状态
2. `TASKS.md` — 大任务清单与状态
3. `SESSION_ROUTINE.md` — 开场白 / 干活规则 / 收尾清单

### 任务级会话必读（按顺序）

1. `PROJECT.md` — 项目身份与红线
2. `TASKS.md` — 找到本次 `TASK-xxx` 条目和状态
3. `SESSION_ROUTINE.md` — 任务级会话的专门规则
4. `DESIGN/TASK-xxx/DESIGN.md` — 本任务的详细设计与变更记录
5. **上一个里程碑的 `M[y]-CLOSEOUT.md`**（如果存在）—— 上一步实际做到哪
6. `SPEC.md` 对应章节 — 验收标准的原始来源（注意 DESIGN 引用的版本号）

### 按需读取

- 跨模块改动 → `ARCHITECTURE.md` 第 3 节接口契约
- 涉及取舍 → `DECISIONS.md` 看有没有已否决的方案
- 需要测试 → `TESTING.md` 的门禁规则
- AI 曾犯过的错 → `PITFALLS.md` 相关类别

**未读完对应路径的文件，不得开始写代码。**

## 硬约束

- 遇到规格空白或契约未定义，停下来提问，不要自行决定
- DESIGN 与实际执行不符时，先更新 `DESIGN.md` 的「变更记录」，再继续
- 不要修改 `PITFALLS.md`（可提议，由人审核写入）
- 不要跨 `TASK` 目录修改其他任务的 DESIGN 或报告

## ⚠️ 硬约束的强制力说明（必读）

**本文件与 `CLAUDE.md` / `AGENTS.md` 是上下文注入，不是强制执行。**
官方明确：*"规则文件并非强制执行的设定。若要阻止某个动作，请改用 PreToolUse hook。"*

因此上面四条硬约束 + `PROJECT.md` 第 4 节红线，全部有对应的**机械门禁**：

| 条款 | 强制手段 | 触发时机 |
|---|---|---|
| 不引入未登记依赖 | `scripts/vibe-guard.sh deps` | pre-commit / CI |
| 不碰鉴权/加密不经 review | `.vibe/hooks/pre-tool-use.sh` R2 | 工具调用前 |
| 不跨 TASK 目录修改 | `pre-tool-use.sh` R3 + `make task-start` | 工具调用前 |
| 不修改 PITFALLS.md | `pre-tool-use.sh` R4 | 工具调用前 |
| 契约变更先写 ADR | `pre-tool-use.sh` R5 + `vibe-guard.sh contract` | 工具调用前 / pre-commit |
| CI 不通过不合并 | `.github/workflows/ci.yml` | PR 合并保护 |
| 禁止 force push / --no-verify | `pre-tool-use.sh` R1 | 工具调用前 |

**规则文件负责让 Agent 知道；上面这些负责让 Agent 不能不遵守。**
若门禁未装（无 hook、无 CI），本套契约退化为"劝告"，长任务中必然漂移——见 `README.md` 快速开始第 3 步。
