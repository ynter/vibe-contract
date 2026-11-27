# DESIGN/ — 任务级设计文档目录

> 本目录存放每个 TASK 的设计、里程碑报告、收口文档。
> 顶层契约文档（AGENTS / PROJECT / SPEC / ARCHITECTURE 等）仍在仓库根目录，不在这里。

## 目录结构

```
DESIGN/
├── README.md                 ← 本文件
├── _TEMPLATE/                ← 空白模板，新任务从这里复制
│   ├── DESIGN.md
│   ├── M-REPORT.md
│   ├── M-CLOSEOUT.md
│   └── CLOSEOUT.md
├── _archive/                 ← 已完成并归档的任务
│   └── TASK-000-.../
├── TASK-001-<短标识>/        ← 进行中或待评审的任务
│   ├── DESIGN.md             ← 任务级设计（含变更记录）
│   ├── M1-REPORT.md
│   ├── M1-CLOSEOUT.md
│   ├── M2-REPORT.md
│   ├── M2-CLOSEOUT.md
│   └── CLOSEOUT.md
└── TASK-002-<短标识>/
    └── ...
```

## 命名规范

- **任务 ID**：`TASK-001`、`TASK-002`（三位数，全局唯一，只增不减）
- **目录名**：`TASK-001-<短标识>`，短标识用小写连字符，例：`TASK-001-login`
- **里程碑**：`M1`、`M2`、`M3`（不超过 5 个；超过说明任务该拆）
- **文件**：
  - `DESIGN.md`（唯一）
  - `M<y>-REPORT.md`（每个里程碑一个）
  - `M<y>-CLOSEOUT.md`（每个里程碑一个，Gate 2 通过后写）
  - `CLOSEOUT.md`（唯一，任务总收口）

## 新任务启动流程

1. 从 `DESIGN/_TEMPLATE/` 复制四个模板到新建的 `TASK-xxx-<短标识>/` 目录
2. 删除暂不使用的模板（如只有 M1 时，先保留 M-REPORT / M-CLOSEOUT 空白即可；CLOSEOUT 等到总收口前再建）
3. `make task-start TASK=DESIGN/TASK-xxx-<短标识>` 声明任务范围（**否则 hook R3 会阻断写入**）
4. 让 AI 起草 `DESIGN.md`，人做 Gate 1 评审
5. Gate 1 通过后，`TASKS.md` 状态改为 `进行中(M1)`

## 归档规则

- 任务 `CLOSEOUT.md` 通过 Gate 3 后，整个 `TASK-xxx-<短标识>/` 目录移到 `DESIGN/_archive/`
- 归档后该目录只读；如需变更，新开 `TASK-yyy` 走完整流程

## 重要约束

- **一个 TASK 目录同一时间只允许一个会话写入**（hook R3 强制，见 `pre-tool-use.sh`）
- **DESIGN 与 SPEC 的职责边界**：SPEC 写"用户要什么"，DESIGN 写"这个任务怎么实现"，不重复描述
- **报告不是流水账**：M-REPORT 必填四节必须逐条对照 `SPEC.md` 的验收标准编号（`AC-x`）
- **门禁校验点**：`vibe-guard.sh contract` 会检查每个进行中 TASK 的 DESIGN.md 是否引用了 SPEC 版本号
