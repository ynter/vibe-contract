#!/usr/bin/env bash
# Vibe Contract 一键初始化：git init + 安装门禁骨架 + chmod + 首次自检
# 用法：把 vibe-contract/ 放到项目根目录后，在项目根执行：
#   bash vibe-contract/init.sh
# 幂等：重复执行不会覆盖你已改过的 contract/ 与 project-verify.sh。
set -euo pipefail

# --- 定位目录 ---
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"   # .../vibe-contract
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"                 # 项目根
TPL="$SCRIPT_DIR/templates"

echo "==> Vibe Contract 初始化"
echo "    模板目录 : $SCRIPT_DIR"
echo "    项目根   : $PROJECT_ROOT"

# --- 1. git init（幂等）---
if [ -d "$PROJECT_ROOT/.git" ]; then
  echo "[1/5] .git 已存在，跳过 git init"
else
  echo "[1/5] git init"
  git -C "$PROJECT_ROOT" init >/dev/null
fi

# --- 2. 安装门禁脚本到 scripts/（不覆盖已存在）---
mkdir -p "$PROJECT_ROOT/scripts"
if [ -f "$PROJECT_ROOT/scripts/vibe-guard.sh" ]; then
  echo "[2/5] scripts/vibe-guard.sh 已存在，保留你的版本"
else
  echo "[2/5] 安装 scripts/vibe-guard.sh"
  cp "$SCRIPT_DIR/scripts/vibe-guard.sh" "$PROJECT_ROOT/scripts/vibe-guard.sh"
fi

# --- 3. 安装钩子到 .vibe/hooks/ 与根目录 Makefile（不覆盖）---
mkdir -p "$PROJECT_ROOT/.vibe/hooks"
for f in pre-tool-use.sh lefthook.yml; do
  src=""
  [ -f "$SCRIPT_DIR/.vibe/hooks/$f" ] && src="$SCRIPT_DIR/.vibe/hooks/$f"
  [ -z "$src" ] && [ -f "$TPL/hooks/$f" ] && src="$TPL/hooks/$f"
  if [ -n "$src" ]; then
    if [ -e "$PROJECT_ROOT/.vibe/hooks/$f" ]; then
      echo "[3/5] .vibe/hooks/$f 已存在，保留"
    else
      echo "[3/5] 安装 .vibe/hooks/$f"
      cp "$src" "$PROJECT_ROOT/.vibe/hooks/$f"
    fi
  fi
done
if [ -f "$TPL/Makefile.vibe" ]; then
  if [ -e "$PROJECT_ROOT/Makefile" ]; then
    echo "[3/5] Makefile 已存在，模板另存为 Makefile.vibe（自行合并）"
    cp "$TPL/Makefile.vibe" "$PROJECT_ROOT/Makefile.vibe"
  else
    echo "[3/5] 安装 Makefile（来自 Makefile.vibe）"
    cp "$TPL/Makefile.vibe" "$PROJECT_ROOT/Makefile"
  fi
fi

# --- 4. 安装 CI（不覆盖）---
if [ -f "$TPL/ci/ci.yml" ]; then
  mkdir -p "$PROJECT_ROOT/.github/workflows"
  if [ -e "$PROJECT_ROOT/.github/workflows/ci.yml" ]; then
    echo "[4/5] ci.yml 已存在，保留"
  else
    echo "[4/5] 安装 .github/workflows/ci.yml"
    cp "$TPL/ci/ci.yml" "$PROJECT_ROOT/.github/workflows/ci.yml"
  fi
fi

# --- 5. chmod + 首次自检（预期 fail-closed）---
echo "[5/5] chmod +x 脚本"
chmod +x "$PROJECT_ROOT/scripts/vibe-guard.sh" 2>/dev/null || true
[ -f "$PROJECT_ROOT/.vibe/hooks/pre-tool-use.sh" ] && chmod +x "$PROJECT_ROOT/.vibe/hooks/pre-tool-use.sh"

echo
echo "==> 首次自检：make verify-fast（此时应 fail-closed，exit 2，属正常）"
if command -v make >/dev/null 2>&1 && [ -f "$PROJECT_ROOT/Makefile" ]; then
  ( cd "$PROJECT_ROOT" && make verify-fast ) || echo "    -> 已按预期被门禁拦下（fail-closed）。填好 TESTING 命令后即转为真校验。"
else
  ( cd "$PROJECT_ROOT" && bash scripts/vibe-guard.sh verify-fast ) || echo "    -> 已按预期被门禁拦下（fail-closed）。"
fi

echo
echo "==> 完成。下一步："
echo "    1) 复制 vibe-contract/00-INIT_PROMPT.md 的「提示词正文」发给 AI"
echo "    2) AI 会在 contract/ 生成契约初稿并把真实测试命令填进 scripts/project-verify.sh"
echo "    3) 装钩子：make hooks-install（或按 README 配 .claude/settings.json 的 PreToolUse）"
