#!/usr/bin/env bash
# pre-tool-use.sh —— PreToolUse 硬拦截（Claude Code / Codex / 任意支持 PreToolUse 的 harness）
#
# 定位（关键）：
#   AGENTS.md / CLAUDE.md 是"上下文注入"，不是"强制执行"。官方明确：
#     "CLAUDE.md 与自动记忆并非强制执行的设定。若要阻止某个动作，请改用 PreToolUse hook。"
#   本脚本把 PROJECT.md 第 4 节红线里"危险动作级"的几条，从"劝告"变成"阻断"。
#
# 拦截清单（对应文档条款）：
#   R1  git push --force / --no-verify            <- PROJECT.md 红线 6 / TESTING.md 第 5 节
#   R2  改动受保护路径（src/auth|crypto|security）无 ADR -> PROJECT.md 红线 3
#   R3  跨 DESIGN/TASK-xxx 写入非本会话任务目录       <- SESSION_ROUTINE 第 8 节
#   R4  写入 PITFALLS.md（AI 不得自写）              <- AGENTS.md 硬约束 / PITFALLS.md 说明
#   R5  改动 ARCHITECTURE.md 第 3 节但无 DECISIONS.md  <- DECISIONS.md 强制规则 1
#   R6  新增依赖未登记                               <- PROJECT.md 红线 1 / 2.1
#
# 协议：
#   从 stdin 读 JSON（harness 传入），或由环境变量 VIBE_TOOL_* 传入。
#   退出码 0 = 放行；2 = 阻断（stderr 内容会回灌给 Agent 作为纠偏信号）。
#   任何内部错误一律 fail closed（exit 2）——绝不能因为脚本自己挂了就放行。
#
# 安装（Claude Code 示例，.claude/settings.json）：
#   {
#     "hooks": {
#       "PreToolUse": [{
#         "matcher": "Bash|Write|Edit|MultiEdit",
#         "hooks": [{"type": "command", "command": "\"$CLAUDE_PROJECT_DIR\"/.vibe/hooks/pre-tool-use.sh"}]
#       }]
#     }
#   }
# 注意：init.sh --enable-hooks / init.ps1 -EnableHooks 默认把 PreToolUse 写入 .claude/settings.json 开启；仅 --no-hooks 保持 disabled。

set -euo pipefail

# ---- 受保护路径（与 scripts/vibe-guard.sh 保持一致） ----
PROTECTED_REGEX='(^|/)(src/auth|src/crypto|src/security|src/payment)(/|$)'
CURRENT_TASK_FILE="${VIBE_CURRENT_TASK_FILE:-.vibe/.current-task}"

# ---- 读取工具调用信息 ----
INPUT="${1:-}"
if [[ -z "$INPUT" ]]; then INPUT="$(cat 2>/dev/null || true)"; fi

get_json() { # get_json <jq-expr>
  local expr="$1"
  if command -v jq >/dev/null 2>&1 && [[ -n "$INPUT" ]]; then
    echo "$INPUT" | jq -r "$expr // empty" 2>/dev/null || true
  fi
}

TOOL="$(get_json '.tool_name')"
TOOL="${TOOL:-${VIBE_TOOL_NAME:-}}"
CMD="$(get_json '.tool_input.command')"
CMD="${CMD:-${VIBE_TOOL_COMMAND:-}}"
FILEPATH="$(get_json '.tool_input.file_path')"
FILEPATH="${FILEPATH:-${VIBE_TOOL_FILEPATH:-}}"

# ---- 阻断函数：exit 2 是 PreToolUse 的标准"拒绝"语义 ----
deny() {
  local code="$1"; shift
  echo "[Vibe Contract] $code 阻断：$*" >&2
  echo "  若此操作确有必要，请按流程处理（写 ADR / 更新 DEPENDENCIES / 由人确认），不要绕过。" >&2
  exit 2
}

# ---------------- R1：危险 git 命令 ----------------
if [[ "$TOOL" == "Bash" ]] && [[ -n "$CMD" ]]; then
  if echo "$CMD" | grep -qE 'git[[:space:]]+(push)[[:space:]].*(--force|--no-verify|-f([^[:alnum:]]|$))'; then
    deny "R1" "检测到 git push --force / --no-verify（PROJECT.md 红线 6 / TESTING.md 第 5 节）。请走正常合并流程。"
  fi
  if echo "$CMD" | grep -qE 'git[[:space:]]+commit[[:space:]].*--no-verify'; then
    deny "R1" "检测到 git commit --no-verify。门禁不允许绕过（TESTING.md 第 5 节：任何人不得绕过）。"
  fi
fi

# ---------------- R4：AI 不得自写 PITFALLS.md ----------------
if [[ "$TOOL" =~ ^(Write|Edit|MultiEdit)$ ]] && [[ -n "$FILEPATH" ]]; then
  if echo "$FILEPATH" | grep -qE '(^|/)PITFALLS\.md$'; then
    deny "R4" "AI 不得自行修改 PITFALLS.md（AGENTS.md 硬约束）。请改为在会话中提议「本次发现陷阱：XXX，是否写入？」，由人审核措辞后写入。"
  fi
fi

# ---------------- R2：受保护路径需 ADR ----------------
if [[ "$TOOL" =~ ^(Write|Edit|MultiEdit)$ ]] && [[ -n "$FILEPATH" ]]; then
  if echo "$FILEPATH" | grep -qE "$PROTECTED_REGEX"; then
    if ! { ls DECISIONS.md >/dev/null 2>&1 && grep -qE 'ADR-[0-9]{3}.*已采纳' DECISIONS.md; }; then
      deny "R2" "改动受保护路径 $FILEPATH（PROJECT.md 红线 3）。请先在 DECISIONS.md 新增并采纳一条 ADR，再回来改代码（顺序不可颠倒）。"
    fi
    if [[ -z "${VIBE_ADR_REVIEWED:-}" ]]; then
      deny "R2" "改动受保护路径 $FILEPATH 但本会话未设置 VIBE_ADR_REVIEWED=1。请由人 review 后置该环境变量，或改用人工提交。"
    fi
  fi
fi

# ---------------- R3：跨 TASK 目录写入 ----------------
if [[ "$TOOL" =~ ^(Write|Edit|MultiEdit)$ ]] && [[ -n "$FILEPATH" ]]; then
  if echo "$FILEPATH" | grep -qE '(^|/)DESIGN/TASK-[0-9]{3}-[^/]+/'; then
    MYTASK="$(echo "$FILEPATH" | grep -oE 'DESIGN/TASK-[0-9]{3}-[^/]+' | head -1)"
    if [[ -f "$CURRENT_TASK_FILE" ]]; then
      DECLARED="$(cat "$CURRENT_TASK_FILE")"
      if [[ "$MYTASK" != "$DECLARED" ]]; then
        deny "R3" "跨任务写入：$FILEPATH 属于 $MYTASK，本会话声明任务为 $DECLARED（SESSION_ROUTINE 第 8 节：一个 TASK 目录同一时间只有一个会话在写）。"
      fi
    else
      deny "R3" "未声明当前任务（缺 $CURRENT_TASK_FILE）。请先用 'make task-start TASK=xxx' 声明本会话任务范围。"
    fi
  fi
fi

# ---------------- R5：改 ARCHITECTURE 需同步 DECISIONS ----------------
if [[ "$TOOL" =~ ^(Write|Edit|MultiEdit)$ ]] && [[ -n "$FILEPATH" ]]; then
  if echo "$FILEPATH" | grep -qE '(^|/)ARCHITECTURE\.md$'; then
    if [[ -z "${VIBE_ADR_REVIEWED:-}" ]]; then
      deny "R5" "改动 ARCHITECTURE.md 但本会话未设置 VIBE_ADR_REVIEWED=1（DECISIONS.md 强制规则 1：先写 ADR → 再改契约 → 最后改代码）。"
    fi
  fi
fi

# ---------------- R6：新增依赖需登记 ----------------
if [[ "$TOOL" == "Bash" ]] && [[ -n "$CMD" ]]; then
  if echo "$CMD" | grep -qE '\b(npm|pnpm|yarn)[[:space:]]+add[[:space:]]+[^[:space:]]' \
     || echo "$CMD" | grep -qE '\bpip[[:space:]]+install[[:space:]]+[^[:space:]]' \
     || echo "$CMD" | grep -qE '\bgo[[:space:]]+get[[:space:]]+[^[:space:]]' \
     || echo "$CMD" | grep -qE '\bcargo[[:space:]]+add[[:space:]]+[^[:space:]]'; then
    if ! grep -qiE 'VIBE_ADR_REVIEWED=1' <<< "${CMD}"; then
      deny "R6" "新增依赖须先登记到 PROJECT.md 2.1 依赖登记表（重大依赖另需 ADR）。在命令前加 'VIBE_ADR_REVIEWED=1'，或先完成登记。"
    fi
  fi
fi

# 全部通过
exit 0
