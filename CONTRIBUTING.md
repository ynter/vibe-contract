# 贡献指南

感谢你考虑为 Vibe Contract 做贡献！本文件说明如何参与。

## 核心规则（违反会被 PR 检查拦下）

1. **`vibe-contract/` 是只读模板**：本仓库里的 `templates/`、契约模板、
   `scripts/`、`hooks/` 是“模板源”。对模板的**结构性改动**（改章节、改条款、
   改门禁语义）必须先写 ADR（`DECISIONS.md`），再改文档，最后改代码——
   与本项目的核心规则一致：契约变更先写 ADR → 再改 ARCHITECTURE → 最后改代码。
2. **钩子由安装器默认开启**：`init.sh --enable-hooks` / `init.ps1 -EnableHooks` 会写入 `.claude/settings.json` 开启 PreToolUse（仅 `--no-hooks` 才关闭）。改了 `templates/hooks/` 下的脚本，需保证
   `bash -n` 通过，且在 fail-closed 语义下“命令缺失=拦住”不被破坏。
3. **门禁只做机器可判定**：不要用 LLM 打分当 gate；新增红线要配一个
   “以非零状态退出”的命令。

## 开发环境

```bash
git clone https://github.com/Ynter/vibe-contract.git
cd vibe-contract
bash init.sh            # macOS/Linux；Windows 用 powershell -File init.ps1
make verify-fast        # 预期 fail-closed（exit 2），属正常
```

## 提交前检查

- `bash -n scripts/*.sh templates/hooks/*.sh` 语法通过
- YAML 变更过 `python3 -c "import yaml; yaml.safe_load(open(f))"` 校验
- 新增/修改契约模板时，同步更新 `CHANGELOG.md` 的 `[Unreleased]` 段

## 提交规范

```
<type>(<scope>): <一句话说明>

type: feat / fix / docs / refactor / test / chore
scope: contract / guard / hook / init / docs
```

例：`guard(contract): guard-check 在桩转真校验后断言摘除 continue-on-error`

## 报告问题 / 提建议

用 GitHub Issue。报告门禁“拦不住 X”时，请附：复现步骤、期望被拦的动作、
实际行为、`make verify` 输出。

## 许可证

贡献即表示你同意你的贡献以 MIT 许可证发布。
