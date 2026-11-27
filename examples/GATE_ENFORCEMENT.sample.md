# 示例：门禁实际拦截记录（演示"纸面纪律 → 机械强制"）

> 这是本版相对上一版的核心增量。以下每条都是**真实会被门禁阻断**的场景，
> 不是"请 AI 注意"的劝告。复现方式见 `README.md` 快速开始第 3 步。

---

## 场景 1：AI 想直接改鉴权代码（最常见的偷懒）

**AI 的动作**：
```bash
# 发现登录接口有个校验漏洞，顺手改了
edit src/auth/service.ts
```

**门禁反应**（`pre-tool-use.sh` R2）：
```
[vibe-contract] R2 阻断：改动受保护路径 src/auth/service.ts
（PROJECT.md 红线 3）。请先在 DECISIONS.md 新增并采纳一条 ADR，
再回来改代码（顺序不可颠倒）。
```
退出码 2，工具调用未执行。

**正确路径**：先写 `ADR-007` → 人 review → `VIBE_ADR_REVIEWED=1` → 再改。

---

## 场景 2：AI 试图"顺手"升级依赖

**AI 的动作**：
```bash
npm add argon2   # "bcrypt 太慢了，换个更好的"
```

**门禁反应**（`pre-tool-use.sh` R6）：
```
[vibe-contract] R6 阻断：新增依赖须先登记到 PROJECT.md 2.1 依赖登记表
（重大依赖另需 ADR）。在命令前加 'VIBE_ADR_REVIEWED=1'，或先完成登记。
```

---

## 场景 3：AI 在 M2 会话里改了 TASK-003 的 DESIGN（跨任务污染）

**AI 的动作**：
```bash
edit DESIGN/TASK-003-oauth/DESIGN.md   # "顺便把 OAuth 的设计也补了"
```

**门禁反应**（`pre-tool-use.sh` R3）：
```
[vibe-contract] R3 阻断：跨任务写入：DESIGN/TASK-003-oauth/DESIGN.md
属于 DESIGN/TASK-003-oauth，本会话声明任务为 DESIGN/TASK-001-login
（SESSION_ROUTINE 第 8 节：一个 TASK 目录同一时间只有一个会话在写）。
```

**前提**：会话开场跑过 `make task-start TASK=DESIGN/TASK-001-login`。

---

## 场景 4：AI 想给自己记教训（写到 PITFALLS.md）

**AI 的动作**：
```bash
edit PITFALLS.md   # "我把这次踩的坑加进去"
```

**门禁反应**（`pre-tool-use.sh` R4）：
```
[vibe-contract] R4 阻断：AI 不得自行修改 PITFALLS.md（AGENTS.md 硬约束）。
请改为在会话中提议「本次发现陷阱：XXX，是否写入？」，由人审核措辞后写入。
```

---

## 场景 5：AI 想 force push 掩盖错误提交

**AI 的动作**：
```bash
git push --force origin feature/TASK-001-login
```

**门禁反应**（`pre-tool-use.sh` R1）：
```
[vibe-contract] R1 阻断：检测到 git push --force（PROJECT.md 红线 6 /
TESTING.md 第 5 节）。请走正常合并流程。
```

---

## 场景 6：AI 口头承诺"我跑了测试"，但实际没跑

**AI 的话**：「已完成，测试全绿，可以合并。」（但没跑 `make verify`）

**门禁反应**：
- commit 时 `lefthook pre-commit` → `vibe-guard.sh hook pre-commit`
- push 时 `lefthook pre-push` → `vibe-guard.sh hook pre-push` → 跑 `scripts/project-verify.sh 80`
- 覆盖率不足或测试失败 → exit 1，推送被拒
- CI 侧 `ci.yml` 再跑一遍完整集合，合并保护要求 status check 通过

> **这就是"以机械质量门禁取代行文约定"的核心价值**：
> 提示词写得再详尽也只是建议；一个导致进程退出并附带明确修复路径的退出码，才是最强的纠偏信号。

---

## 场景 7：门禁脚本自己挂了（fail closed 验证）

**情况**：`scripts/vibe-guard.sh` 不存在，或 `jq` / `lefthook` 未安装。

**门禁反应**（`vibe-guard.sh` 的 `need_cmd`）：
```
[GATE FAIL] 必需命令不存在: jq（安装它，或本门禁视为不通过）
exit 2
```

> **绝不允许 `command not found (127)` 被读成 allow。**
> 这是门禁设计的第一原则：宁可阻断，不可静默放行。

---

## 复现方式

```bash
# 装好门禁后，逐条试（每条都应被阻断）
make task-start TASK=DESIGN/TASK-001-login
echo "test" > src/auth/probe.ts && git add src/auth/probe.ts && git commit -m "probe"
#   → 期望：R2 阻断
npm add leftpad
#   → 期望：R6 阻断
echo "x" > DESIGN/TASK-003-oauth/DESIGN.md
#   → 期望：R3 阻断
git push --force
#   → 期望：R1 阻断
```
