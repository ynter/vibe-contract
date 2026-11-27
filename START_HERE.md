# Vibe Contract 初始化包 · 从这里开始

解压即用。目录名保持 `vibe-contract/` 放进你的项目根目录即可，无需改名。

## 三步上手
1. 新项目先 `git init`，把整个 `vibe-contract/` 目录放到项目根目录（只读模板，别改它）。
2. 打开 `00-INIT_PROMPT.md`，复制其中「提示词正文」整段发给 AI，并把末尾「本轮已知信息」尽量填好。
3. AI 会：在 `contract/` 生成 5 份契约初稿 + 原样复制其余文档 + 安装门禁骨架到 `scripts/`、`.vibe/hooks/`、根目录 Makefile、`.github/workflows/`，并跑一次 `make verify-fast` 自检（此时应 fail-closed，exit 2）。

## 第 2 步之前：一键装门禁 + 开启钩子（可选，推荐）

不想等 AI 装门禁，可以自己先跑一条命令把门禁骨架和 PreToolUse 钩子一次装好——**按你的系统选对应脚本**：

| 系统 | 命令 |
|---|---|
| **macOS / Linux** | `bash vibe-contract/init.sh --enable-hooks` |
| **Windows（PowerShell）** | `powershell -ExecutionPolicy Bypass -File vibe-contract\init.ps1 -EnableHooks` |
| **Windows（装了 Git Bash）** | `bash vibe-contract/init.sh --enable-hooks`（与 macOS/Linux 同一套，已实跑验证） |
| 只装脚本不开启钩子 | 去掉 `--enable-hooks`（默认引导询问），或加 `--no-hooks` / `-NoHooks` |
| 跳过首次自检 | init.sh/init.ps1 加 `--no-hooks` 无关；自检用无参默认跑，PS 加 `-NoSelfCheck` |

两条脚本行为一致，且**幂等**：重复运行不会覆盖你已改动的文件（脚本/钩子已存在时保留你的版本；已存在 `.claude/settings.json` 时只合并 `hooks.PreToolUse`、保留其它配置；Makefile 已存在则模板另存为 `Makefile.vibe` 供你合并）。`--enable-hooks` 会把 `PreToolUse` 写进 `.claude/settings.json`，**钩子不再默认 disabled**；首次自检预期 **fail-closed（非零退出）**，属正常——AI 在第二阶段把真实测试命令填进 `TESTING` 后，门禁才从"拦住一切"切到"真校验"。

> 说明：`init.sh` 已在 macOS/Linux 风格环境实跑验证（`--enable-hooks` 写入、幂等合并、`--no-hooks` 跳过、fail-closed 四态全通过）；`init.ps1` 为 Windows PowerShell 5.1+ 版，已转 UTF-8 BOM 防中文乱码，**已在你 Windows 真机验证过基础流程**，`-EnableHooks` 逻辑与 `init.sh` 对齐但沙盒无 pwsh 未能代跑——首次运行若报解析错，把报错贴回即可即时修。Windows 上有 Git Bash 时，直接用 `init.sh` 更稳。

跑完一键脚本后，再回到上面第 2 步发提示词给 AI 即可。

## 目录速查
- `00-INIT_PROMPT.md` —— **入口提示词**（复制正文发给 AI）
- `init.sh` / `init.ps1` —— **一键初始化**（macOS/Linux / Windows，见上表）
- `templates/` —— 9 份契约文档模板 + `Makefile.vibe` + `ci/` + `hooks/`
- `scripts/vibe-guard.sh` —— 门禁统一入口（fail-closed）
- `.vibe/hooks/` —— PreToolUse 钩子 + lefthook 配置（已备好）
- `examples/` —— 填好的样板（SPEC/DESIGN/M-REPORT + 门禁拦截示例）
- `README.QUICKSTART.md` —— 5 分钟快速开始
- `README.md` —— 完整说明 + 跨 harness 适配 + 已知边界

## 关键纪律
- 模板只读 `vibe-contract/`，产出只写 `contract/` 与门禁约定位置。
- 契约不确定就留 `___`，不编造；**门禁脚本例外——缺命令必须 exit 2，不许静默 exit 0**。
- 两个 Gate 之间靠 `make verify` 兜底；三个里程碑 Gate 仍需人拍板。
