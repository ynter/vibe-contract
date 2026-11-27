# 安全策略

## 支持版本

| 版本 | 是否支持 |
|---|---|
| >= 0.1.0 | ✅ 安全更新 |

## 报告漏洞

**请勿**用公开 Issue 报告安全漏洞。

请通过 GitHub 私有漏洞报告（Private Vulnerability Reporting）提交：

**https://github.com/Ynter/vibe-contract/security/advisories/new**

进入仓库 **Security** → **Advisories** → 点击 **Report a vulnerability** 即可私密提交；安全研究人员也可通过 REST API 提交。

收到报告后我们会：48 小时内确认 → 评估影响 → 发布修复与公告。请在此期间**不要公开披露**该漏洞。

## 安全边界说明（重要）

Vibe Contract 的 PreToolUse 钩子与 `vibe-guard.sh` 是**快速护栏，不是安全边界**：

- 它们降低 AI 误操作概率，但可被绕过（例如直接改脚本、关闭钩子、在钩子
  未覆盖的路径操作）。
- 真正不能破的约束，必须在 **CI / 服务端权限 / 沙箱** 层面复核，不能只靠本地钩子。
- 安装器 `init --enable-hooks`（PS：`-EnableHooks`）默认把 PreToolUse 写入 `.claude/settings.json` 开启；仅 `--no-hooks` / `-NoHooks` 保持 disabled，此时**不提供任何拦截**，且需重开会话后才生效。

## 已知不覆盖

- 不校验密钥泄露（请配合 secret scanning）。
- 不做依赖漏洞扫描（请配合 Dependabot / OSV）。
- 受保护路径默认清单有限，需按项目扩展。
