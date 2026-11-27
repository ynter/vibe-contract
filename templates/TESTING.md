# TESTING.md — 测试策略与门禁

> 测试是 AI 生成代码的唯一硬门禁。测试先行：先红 -> AI 实现 -> 转绿 -> 才接受。
> **本文件第 5 节的 `___` 已被填实**：门禁不再是纸面纪律，而是 `scripts/vibe-guard.sh` + `.vibe/hooks/pre-tool-use.sh` + `.github/workflows/ci.yml` 三件套。

## 1. 测试分层

| 层级 | 测什么 | 谁写 | 何时跑 |
|---|---|---|---|
| 单元测试 | 单个函数/模块 | AI 起草，人抽查边界 | 每次改动 |
| 集成测试 | 跨模块接口 | AI 起草，人对契约 | 合并前 |
| 端到端 | 核心用户路径 | 人手写关键路径 | 发布前 |

## 2. 覆盖率门禁

- 行覆盖率不低于：`80%`（环境变量 `VIBE_COVERAGE_THRESHOLD` 可调）
- 分支覆盖率不低于：`___%`
- 关键路径（鉴权、支付、数据写入）必须 100% 覆盖（由 `pre-tool-use.sh` R2 保护路径 + 本门禁双重保证）

> ⚠️ 100% 覆盖率压力会催生"无断言的测试"。对策：对关键路径加**变异测试**（种一个缺陷看测试会不会红），而不是只数覆盖数字。

## 3. 必须覆盖的场景（每个功能至少想一遍）

- [ ] 正常输入
- [ ] 边界值（空、极大、极小）
- [ ] 非法输入 / 异常
- [ ] 并发 / 重复提交
- [ ] 权限不足

> 任务级会话在 `DESIGN/TASK-xxx/DESIGN.md` 第 3 节里，把每个里程碑对应的覆盖场景列出来，引用 `SPEC.md` 的验收标准编号。

## 4. 如何运行

```bash
# 本地预检（= lint + test + coverage + 契约一致性，与 CI 同一条命令）
make verify

# 快速预检（commit 前，不跑覆盖率）
make verify-fast

# 只跑契约一致性
make contract

# 单独跑门禁脚本
scripts/vibe-guard.sh verify         # 完整
scripts/vibe-guard.sh verify-fast    # 快速
scripts/vibe-guard.sh contract       # 只检查契约
scripts/vibe-guard.sh deps           # 只检查依赖登记
scripts/vibe-guard.sh scope DESIGN/TASK-001-xxx   # 检查改动范围

# 项目测试入口（需按实际项目实现 scripts/project-verify.sh）
scripts/project-verify.sh 80
```

> `scripts/project-verify.sh` 是**项目自有**的测试入口，Vibe Contract 只约定它的契约：
> 接受一个参数（覆盖率阈值），测试不过或覆盖率低于阈值时以非零状态退出。
> 其余（用什么测试框架、怎么收集覆盖率）由项目决定——**契约定义属性，不规定实现**。

## 5. 门禁执行方式（门禁必须有强制力，否则形同虚设）

- **门禁脚本**：`scripts/vibe-guard.sh`（本地与 CI 共用同一条命令，杜绝"我本地能跑"）
- **本地钩子**：`templates/hooks/lefthook.yml`
  - `pre-commit` → `vibe-guard.sh hook pre-commit`（依赖登记 / 受保护路径 ADR / 契约一致性 / 里程碑文档）
  - `pre-push` → `vibe-guard.sh hook pre-push`（测试 + 覆盖率）
- **PreToolUse 硬拦截**：`templates/hooks/pre-tool-use.sh`
  - R1 禁止 force push / --no-verify
  - R2 受保护路径改动需 ADR
  - R3 跨 TASK 目录写入拦截
  - R4 AI 不得自写 PITFALLS.md
  - R5 改 ARCHITECTURE.md 需 ADR
  - R6 新增依赖需登记
  - 安装器 `init --enable-hooks`（PS：`-EnableHooks`）**默认开启**：自动写入 `.claude/settings.json` 的 `PreToolUse`；仅 `--no-hooks` / `-NoHooks` 保持 disabled（见 README 快速开始第 3 步），重开会话后生效
- **CI 配置**：`templates/ci/ci.yml`（GitHub Actions；其他 CI 需自行移植）
- **合并保护**：仓库设置中开启 "Require status checks to pass before merging"
- **豁免流程**：如确需临时豁免，**必须写 ADR 说明原因与清理计划**（`DECISIONS.md` 强制规则 5），不得口头豁免
- **fail closed 原则**：门禁脚本缺失、配置缺失、命令不存在，一律按"不通过"处理（exit 2）。绝不允许 `command not found (127)` 被读成 allow
- **桩→真校验一致性（机器强制，别靠记性）**：`scripts/project-verify.sh` 现为 fail-closed 桩（含标记 `VIBE_STUB_FAIL_CLOSED`），仓库自身 CI `.github/workflows/self-test.yml` 的"首次自检"步骤因此带 `continue-on-error: true` 容错。**当你填实 project-verify.sh 并删除该标记时，必须同步摘除这行容错**——否则门禁失效 CI 也不红。此耦合由 `scripts/vibe-guard.sh guard-check` 断言（已纳入 `verify`/`verify-fast`）：真校验已就位而容错仍在 → 门禁非零退出逼你处理。填实步骤：① 替换 project-verify.sh 主体为真实测试+覆盖率命令 ② 删除 `VIBE_STUB_FAIL_CLOSED` 标记 ③ 删 self-test.yml 里该步的 `continue-on-error` ④ 跑 `make verify` 确认转绿。

## 6. 测试写不动的地方（技术债登记）

| 位置 | 为什么测不了 | 计划 |
|---|---|---|
| `___` |  |  |

## 7. 分层判断：哪些规则进门禁，哪些只写文档

> 判断标准：可逆性、可机器验证性、影响半径。
> 主观偏好保留 Agent 弹性；不可逆副作用收回能力。

| 规则性质 | 位置 |
|---|---|
| 危险动作必须阻止（force push、受保护路径、跨任务写入） | **PreToolUse hook** |
| 可机器验证的不变式（类型、lint、覆盖率、依赖登记、契约版本） | **CI / vibe-guard.sh** |
| 全局恒真的项目约定 | **AGENTS.md / PROJECT.md** |
| 特定场景才需要的流程 | **SKILL.md / DESIGN 模板** |

> 全部动作要求人工批准会造成 approval fatigue；全部放行又把风险交回模型。**按风险升级**才是正解。
