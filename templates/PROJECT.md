# PROJECT.md — 项目身份与当前状态

> 每个会话开头必读。新会话用"读 AGENTS.md，然后做 XX"一句话启动。
> 本文件的"当前状态"记**宏观**；具体任务的微观进度写在 `TASKS.md` 和 `DESIGN/TASK-xxx/`。

## 1. 项目身份

- **项目名称**：`___`
- **一句话目标**：（这个项目解决什么问题，给谁用）
- **非目标**：（明确不做什么，防止 AI 过度发挥）

## 2. 技术栈（锁定版本，别让 AI 随便升级）

- 语言 / 运行时：`___`
- 框架：`___`
- 关键依赖：`___`
- 包管理器：`___`
- 禁止引入的依赖：（小众包、有争议的许可、被放弃维护的）

### 2.1 依赖登记表（新增依赖必须登记在此）

| 依赖 | 版本 | 引入原因 | 登记日期 | 关联 ADR |
|---|---|---|---|---|
| `___` | `___` | `___` | `___` | `___` |

> 规则：未在本表登记的第三方依赖，一律视为违反红线。
> **门禁**：`scripts/vibe-guard.sh deps` 在 pre-commit / CI 自动校验；`pre-tool-use.sh` R6 在 `npm add` / `pip install` / `go get` / `cargo add` 时即时拦截。

## 3. 目录结构约定

```
src/
  ___/        # 职责：
  ___/        # 职责：
tests/
DESIGN/       # 任务级设计文档，按 TASK-xxx 分子目录
  _TEMPLATE/  # 模板，新任务从这里复制
  TASK-001-.../
.vibe/        # 契约门禁本地状态（.current-task 等），不进 Git 或仅进 .gitignore
scripts/      # vibe-guard.sh（门禁入口）+ project-verify.sh（项目测试入口）
```

> AI 生成新文件时，必须放进约定目录，不许自建顶层目录。

## 4. 硬性约束（红线，合并前必查）

> 每行的「门禁」列是这条红线由谁强制。**没有门禁的红线等于没有红线。**

| # | 红线 | 门禁（以非零状态退出的命令） |
|---|---|---|
| 1 | 不引入未在 2.1 依赖登记表中登记的第三方依赖 | `vibe-guard.sh deps` / hook R6 |
| 2 | 不改数据模型/schema 而不先更新 `DECISIONS.md` | `vibe-guard.sh contract` / hook R5 |
| 3 | 不碰鉴权/加密/权限相关代码而不经人 review | hook R2（受保护路径 + ADR 校验） |
| 4 | 对外 API 契约变更必须同步 `ARCHITECTURE.md`，且先写 ADR | hook R5 / `vibe-guard.sh contract` |
| 5 | 所有新代码必须有对应测试 | `vibe-guard.sh verify`（覆盖率阈值） |
| 6 | CI 不通过不允许合并，任何人（包括人）不得绕过 | `ci.yml` + 分支保护 Require status checks |
| 7 | 每个任务必须有 `DESIGN.md`，且经 Gate 1 通过后才能开始开发 | `vibe-guard.sh contract`（DESIGN 须引 SPEC 版本） |
| 8 | 每个里程碑必须有 `M-REPORT.md` 和 `M-CLOSEOUT.md` | `vibe-guard.sh hook pre-commit` 检查成对 |
| 9 | 任务收口必须有 `CLOSEOUT.md`，且对照 DESIGN 引用的 SPEC 版本 | `vibe-guard.sh hook pre-commit` |
| 10 | 不得 force push / `--no-verify` | hook R1 |

## 5. 当前状态（每个会话结尾更新，记宏观）

- **当前里程碑**：`___`
- **整体进度**：`___%`（粗估即可）
- **当前阻塞**：`___`
- **正在进行的任务**：`___`（指向 `TASKS.md` 中的 TASK 编号）

> 具体"下一个会话从哪开始"写在 `TASKS.md` 的交接区或对应 `DESIGN/TASK-xxx/M[y]-CLOSEOUT.md`，不写在这里。

## 6. 环境与命令

- 安装依赖：`___`
- 本地启动：`___`
- 跑测试：`___`
- 跑 lint/format：`___`
- 构建：`___`
- **本地预检（= lint + test + coverage + 契约一致性，与 CI 同一条命令）**：`make verify`
- 快速预检（commit 前）：`make verify-fast`
- 声明任务范围：`make task-start TASK=DESIGN/TASK-001-xxx`
