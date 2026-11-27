#!/usr/bin/env bash
# Vibe Contract 一键初始化：git init + 安装门禁骨架 + 开启钩子 + chmod + 首次自检
#
# 用法：把 vibe-contract/ 放到项目根目录后，在项目根执行：
#   bash vibe-contract/init.sh                 # 默认：安装后「引导」是否写入 PreToolUse 钩子
#   bash vibe-contract/init.sh --enable-hooks  # 一步到位：非交互地写入 .claude/settings.json 开启钩子
#   bash vibe-contract/init.sh --no-hooks      # 只装脚本，不碰 settings.json（钩子保持 disabled）
#
# 幂等：重复执行不会覆盖你已改过的 contract/ 与 project-verify.sh；
#       合并 settings.json 时只增补 hooks.PreToolUse，保留你已有的其它配置。
set -euo pipefail

# --- 参数解析 ---
ENABLE_HOOKS="ask"   # ask | yes | no
for arg in "$@"; do
  case "$arg" in
    --enable-hooks) ENABLE_HOOKS="yes" ;;
    --no-hooks)     ENABLE_HOOKS="no"  ;;
    -h|--help)
      grep -E '^#( |$)' "${BASH_SOURCE[0]}" | sed -E 's/^# ?//'
      exit 0 ;;
    *) echo "未知参数: $arg（可用：--enable-hooks / --no-hooks / -h）" >&2; exit 2 ;;
  esac
done

# --- 定位目录 ---
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"   # .../vibe-contract
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"                 # 项目根
TPL="$SCRIPT_DIR/templates"

echo "==> Vibe Contract 初始化"
echo "    模板目录 : $SCRIPT_DIR"
echo "    项目根   : $PROJECT_ROOT"
echo "    钩子策略 : $ENABLE_HOOKS"

# --- 1. git init（幂等）---
if [ -d "$PROJECT_ROOT/.git" ]; then
  echo "[1/6] .git 已存在，跳过 git init"
else
  echo "[1/6] git init"
  git -C "$PROJECT_ROOT" init >/dev/null
fi

# --- 2. 安装门禁脚本到 scripts/（不覆盖已存在）---
mkdir -p "$PROJECT_ROOT/scripts"
if [ -f "$PROJECT_ROOT/scripts/vibe-guard.sh" ]; then
  echo "[2/6] scripts/vibe-guard.sh 已存在，保留你的版本"
else
  echo "[2/6] 安装 scripts/vibe-guard.sh"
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
      echo "[3/6] .vibe/hooks/$f 已存在，保留"
    else
      echo "[3/6] 安装 .vibe/hooks/$f"
      cp "$src" "$PROJECT_ROOT/.vibe/hooks/$f"
    fi
  fi
done
if [ -f "$TPL/Makefile.vibe" ]; then
  if [ -e "$PROJECT_ROOT/Makefile" ]; then
    echo "[3/6] Makefile 已存在，模板另存为 Makefile.vibe（自行合并）"
    cp "$TPL/Makefile.vibe" "$PROJECT_ROOT/Makefile.vibe"
  else
    echo "[3/6] 安装 Makefile（来自 Makefile.vibe）"
    cp "$TPL/Makefile.vibe" "$PROJECT_ROOT/Makefile"
  fi
fi

# --- 4. 安装 CI（不覆盖）---
if [ -f "$TPL/ci/ci.yml" ]; then
  mkdir -p "$PROJECT_ROOT/.github/workflows"
  if [ -e "$PROJECT_ROOT/.github/workflows/ci.yml" ]; then
    echo "[4/6] ci.yml 已存在，保留"
  else
    echo "[4/6] 安装 .github/workflows/ci.yml"
    cp "$TPL/ci/ci.yml" "$PROJECT_ROOT/.github/workflows/ci.yml"
  fi
fi

# --- 5. 写入 PreToolUse 钩子到 .claude/settings.json（默认引导 / --enable-hooks 强制 / --no-hooks 跳过）---
enable_hooks() {
  local settings="$PROJECT_ROOT/.claude/settings.json"
  local tpl="$TPL/settings.claude.json"
  mkdir -p "$PROJECT_ROOT/.claude"
  if [ ! -f "$settings" ]; then
    cp "$tpl" "$settings"
    echo "[5/6] 已写入 .claude/settings.json（PreToolUse 已开启）"
    return 0
  fi
  # 已存在：只增补 hooks.PreToolUse，保留其它配置。优先 jq，回退 python3。
  if command -v jq >/dev/null 2>&1; then
    local merged
    merged="$(jq -s '.[0] * {hooks: ((.[0].hooks // {}) * (.[1].hooks))}' "$settings" "$tpl")" && \
    printf '%s\n' "$merged" > "$settings" && \
    echo "[5/6] 已合并 PreToolUse 进既有 .claude/settings.json（保留原有配置）" && return 0
  fi
  if command -v python3 >/dev/null 2>&1; then
    python3 - "$settings" "$tpl" <<'PY' && return 0
import json,sys
dst,tpl=sys.argv[1],sys.argv[2]
a=json.load(open(dst,encoding='utf-8')); b=json.load(open(tpl,encoding='utf-8'))
a.setdefault('hooks',{}).setdefault('PreToolUse',[])
have={json.dumps(h,sort_keys=True) for h in a['hooks']['PreToolUse']}
for h in b.get('hooks',{}).get('PreToolUse',[]):
    if json.dumps(h,sort_keys=True) not in have:
        a['hooks']['PreToolUse'].append(h)
json.dump(a,open(dst,'w',encoding='utf-8'),ensure_ascii=False,indent=2)
print("[5/6] 已合并 PreToolUse 进既有 .claude/settings.json（保留原有配置）")
PY
  fi
  echo "[5/6] !!! .claude/settings.json 已存在且无 jq/python3，未能自动合并" >&2
  echo "     请手动把 $tpl 里的 hooks.PreToolUse 段并入你的 settings.json" >&2
  return 1
}

case "$ENABLE_HOOKS" in
  yes)
    enable_hooks || true
    ;;
  no)
    echo "[5/6] 按 --no-hooks 跳过：钩子保持 disabled（可稍后 make hooks-install 开启）"
    ;;
  ask)
    if [ -t 0 ]; then
      printf '[5/6] 是否现在写入 .claude/settings.json 开启 PreToolUse 硬门禁？[Y/n] '
      read -r ans || ans="Y"
      case "$ans" in
        [Nn]*) echo "       跳过。钩子保持 disabled，稍后可: make hooks-install 或 bash init.sh --enable-hooks" ;;
        *)     enable_hooks || true ;;
      esac
    else
      echo "[5/6] 非交互环境：默认写入 settings.json 开启钩子（不想开启用 --no-hooks）"
      enable_hooks || true
    fi
    ;;
esac

# --- 6. chmod + 首次自检（预期 fail-closed）---
echo "[6/6] chmod +x 脚本"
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
if [ -f "$PROJECT_ROOT/.claude/settings.json" ] && grep -q "PreToolUse" "$PROJECT_ROOT/.claude/settings.json" 2>/dev/null; then
  echo "    3) ✅ PreToolUse 钩子已开启（.claude/settings.json）——重启 Claude Code 会话后生效"
else
  echo "    3) 钩子未开启：稍后执行 make hooks-install 或 bash vibe-contract/init.sh --enable-hooks"
fi
