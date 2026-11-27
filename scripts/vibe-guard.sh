#!/usr/bin/env bash
# vibe-guard.sh —— Vibe Contract 的机械门禁入口（本地预检与 CI 共用同一条命令）
#
# 设计原则（对应 AGENTS.md / PROJECT.md 第 4 节红线）：
#   "规则文件只负责让 Agent 知道；真正不能破的规矩，得靠 CI / hook / 权限去卡。"
#   每一条 MUST 级红线，都必须有一个以非零状态退出的命令。本脚本就是那个命令。
#
# 用法：
#   vibe-guard.sh verify        完整门禁（lint + typecheck + test + coverage + 契约一致性）
#   vibe-guard.sh verify-fast   仅本地低成本检查（commit 前跑）
#   vibe-guard.sh contract      只跑契约一致性检查（不跑测试）
#   vibe-guard.sh deps          只检查依赖登记
#   vibe-guard.sh scope <dir>   只检查改动是否越出 <dir>（多会话并行用）
#   vibe-guard.sh hook <name>   被 PreToolUse / pre-commit 调用的子命令
#
# 退出码：
#   0  通过
#   1  门禁失败（有违规）
#   2  环境/配置错误（不是违规，是脚本自己跑不起来）—— 必须 fail closed，见下
#
# fail closed 原则：门禁脚本自身缺失、配置缺失、命令不存在，一律按"不通过"处理。
# 绝不允许"command not found (127) 被读成 allow"。

set -euo pipefail

# ---------------- 配置区（按项目实际填） ----------------
COVERAGE_THRESHOLD="${VIBE_COVERAGE_THRESHOLD:-80}"   # 行覆盖率门禁，%
PROTECTED_PATHS="${VIBE_PROTECTED_PATHS:-src/auth/ src/crypto/ src/security/}"  # 需人工 review 的路径
REGISTRY_FILE="${VIBE_REGISTRY_FILE:-PROJECT.md}"     # 依赖登记表所在文件
# -------------------------------------------------------

RED='\033[0;31m'; YEL='\033[0;33m'; GRN='\033[0;32m'; NC='\033[0m'
FAILURES=0

fail()  { echo -e "${RED}[GATE FAIL]${NC} $1"; FAILURES=$((FAILURES + 1)); }
ok()    { echo -e "${GRN}[  OK  ]${NC} $1"; }
warn()  { echo -e "${YEL}[ WARN ]${NC} $1"; }

need_cmd() {
  command -v "$1" >/dev/null 2>&1 || {
    echo -e "${RED}[GATE FAIL]${NC} 必需命令不存在: $1（安装它，或本门禁视为不通过）"
    exit 2   # fail closed
  }
}

# ---------- 检查 1：依赖登记（PROJECT.md 第 4 节红线 1） ----------
check_deps() {
  need_cmd git
  [[ -f "$REGISTRY_FILE" ]] || { fail "找不到依赖登记表 $REGISTRY_FILE"; return; }

  local added
  added="$(git diff --cached --diff-filter=A --name-only 2>/dev/null | grep -E '(^|/)package\.json$|requirements.*\.txt$|^go\.mod$|^Cargo\.toml$' || true)"
  [[ -z "$added" ]] && { ok "无依赖清单变更"; return; }

  for f in $added; do
    # 提取新增的依赖名（极简实现：按项目包管理器替换成真实解析）
    local newpkgs
    newpkgs="$(git diff --cached -- "$f" | grep -E '^\+' | grep -vE '^\+\+\+' || true)"
    while IFS= read -r line; do
      local name
      name="$(echo "$line" | sed -E 's/^\+//' | awk -F'"' '{print $2}' | head -c 60)"
      [[ -z "$name" ]] && continue
      if ! grep -qF "$name" "$REGISTRY_FILE"; then
        fail "依赖未登记：$name（在 $REGISTRY_FILE 的 2.1 依赖登记表补一行，并关联 ADR）"
      fi
    done <<< "$newpkgs"
  done
  [[ $FAILURES -eq 0 ]] && ok "依赖登记检查通过"
}

# ---------- 检查 2：受保护路径改动需 ADR（PROJECT.md 红线 3、DECISIONS.md 规则） ----------
check_protected() {
  need_cmd git
  local staged
  staged="$(git diff --cached --name-only 2>/dev/null || true)"
  [[ -z "$staged" ]] && { ok "无 staged 变更"; return; }

  local hit=0
  for p in $PROTECTED_PATHS; do
    if echo "$staged" | grep -qE "^${p}"; then hit=1; break; fi
  done
  [[ $hit -eq 0 ]] && { ok "未触及受保护路径"; return; }

  # 受保护路径被改动：本次提交必须关联 ADR（提交信息里出现 ADR- 编号，或 DECISIONS.md 有本轮新增）
  local msg_file=".git/COMMIT_EDITMSG"
  local adr_ok=0
  { [[ -f "$msg_file" ]] && grep -qE 'ADR-[0-9]{3}' "$msg_file"; } && adr_ok=1
  git diff --cached --name-only | grep -q '^DECISIONS\.md$' && adr_ok=1

  if [[ $adr_ok -eq 1 ]]; then
    ok "受保护路径改动已关联 ADR"
  else
    fail "改动触及受保护路径（$PROTECTED_PATHS），必须：① 先在 DECISIONS.md 写 ADR ② 提交信息引用 ADR-xxx"
  fi
}

# ---------- 检查 3：契约一致性（ARCHITECTURE.md 与 DESIGN 引用不冲突） ----------
check_contract() {
  [[ -f "ARCHITECTURE.md" ]] || { warn "无 ARCHITECTURE.md，跳过契约一致性检查"; return; }
  [[ -f "SPEC.md" ]] || { warn "无 SPEC.md，跳过"; return; }

  # 3a. SPEC 必须有版本号
  grep -qE '^\s*spec_version\s*:' SPEC.md \
    || fail "SPEC.md 缺少 spec_version 字段（DESIGN 引用会漂移）"

  # 3b. 每个进行中的 TASK 的 DESIGN 必须引用 SPEC 版本号
  if [[ -d "DESIGN" ]]; then
    while IFS= read -r d; do
      local df="$d/DESIGN.md"
      [[ -f "$df" ]] || continue
      grep -qE 'SPEC\.md.*@?\s*v[0-9]+\.[0-9]+\.[0-9]+' "$df" \
        || fail "$(basename "$d")/DESIGN.md 未引用 SPEC 版本号（AGENTS.md 铁律 8）"
    done < <(find DESIGN -mindepth 1 -maxdepth 1 -type d ! -name '_*' ! -name '_archive' 2>/dev/null || true)
  fi

  # 3c. ARCHITECTURE 第 3 节接口若被改动，DECISIONS.md 必须有对应 ADR（顺序不可颠倒）
  need_cmd git
  if git diff --cached --name-only 2>/dev/null | grep -q '^ARCHITECTURE\.md$'; then
    if ! git diff --cached --name-only | grep -q '^DECISIONS\.md$'; then
      fail "ARCHITECTURE.md 变更未伴随 DECISIONS.md 的 ADR（DECISIONS.md 强制规则 1：先 ADR 再改契约）"
    fi
  fi

  [[ $FAILURES -eq 0 ]] && ok "契约一致性检查通过"
}

# ---------- 检查 4：里程碑文档齐备（PROJECT.md 红线 8、SESSION_ROUTINE 收尾清单） ----------
check_milestone_docs() {
  need_cmd git
  local staged
  staged="$(git diff --cached --name-only 2>/dev/null || true)"
  local taskdir
  taskdir="$(echo "$staged" | grep -oE 'DESIGN/TASK-[0-9]{3}-[^/]+' | head -1 || true)"
  [[ -z "$taskdir" ]] && { ok "本次不涉及 TASK 目录"; return; }
  [[ -d "$taskdir" ]] || return

  local m
  m="$(basename "$taskdir")"
  # 若本次提交涉及任务收口
  if echo "$staged" | grep -q "${taskdir}/CLOSEOUT\.md"; then
    grep -qE '对照 SPEC 版本|v[0-9]+\.[0-9]+\.[0-9]+' "$taskdir/CLOSEOUT.md" \
      || fail "$m/CLOSEOUT.md 未对照 SPEC 版本（模板第 1 节必填）"
  fi
  # 若涉及某个 M 的收口，须有 REPORT + CLOSEOUT 成对
  for mc in "$taskdir"/M*-CLOSEOUT.md; do
    [[ -f "$mc" ]] || continue
    local bn; bn="$(basename "$mc" -CLOSEOUT.md)"
    [[ -f "$taskdir/${bn}-REPORT.md" ]] \
      || fail "$m/$bn 有 CLOSEOUT 但缺 REPORT（M-REPORT 必填四节是证据来源）"
  done
  [[ $FAILURES -eq 0 ]] && ok "里程碑文档齐备"
}

# ---------- 检查 5：改动范围（多会话并行，SESSION_ROUTINE 第 8 节） ----------
check_scope() {
  local allow="${1:-}"
  need_cmd git
  [[ -z "$allow" ]] && { warn "未指定允许目录，跳过 scope 检查"; return; }
  local staged
  staged="$(git diff --cached --name-only 2>/dev/null || true)"
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    case "$f" in
      "$allow"/*) : ;;
      DESIGN/_TEMPLATE/*|*.md) : ;;   # 契约文档与模板允许跨目录
      *) fail "越界改动：$f 不在本会话允许范围 $allow/（SESSION_ROUTINE 第 8 节：一个 TASK 目录同一时间只有一个会话在写）" ;;
    esac
  done <<< "$staged"
  [[ $FAILURES -eq 0 ]] && ok "改动范围检查通过"
}

# ---------- 检查 6：测试与覆盖率（TESTING.md 第 2、5 节） ----------
check_coverage() {
  if [[ "${VIBE_SKIP_COVERAGE:-0}" == "1" ]]; then warn "VIBE_SKIP_COVERAGE=1，跳过覆盖率"; return; fi
  if [[ ! -x ./scripts/project-verify.sh ]]; then
    fail "缺少 ./scripts/project-verify.sh（请按 TESTING.md 第 4 节实现：跑测试并输出覆盖率）"; return
  fi
  ./scripts/project-verify.sh "$COVERAGE_THRESHOLD" \
    || fail "测试或覆盖率未过（阈值 ${COVERAGE_THRESHOLD}%，见 TESTING.md 第 2 节）"
  ok "测试与覆盖率通过"
}

# ---------- 检查 7：桩→真校验的一致性（把"记得摘容错"从劝告变成机器断言） ----------
# 背景：仓库自身 CI（self-test.yml）里"首次自检"那步带 continue-on-error，是为了容忍
#       project-verify.sh 仍是 fail-closed 桩（预期非零退出）。一旦桩被填成真校验，
#       这层容错必须摘掉，否则"门禁失效 CI 也不红"。本检查把这个耦合钉死：
#         - 桩标记 = scripts/project-verify.sh 内含 "VIBE_STUB_FAIL_CLOSED"
#         - 若桩已移除（真校验）但 CI 仍带 continue-on-error → 失败，逼人/AI 去摘容错
# 这样 AI 靠不靠得住都不影响：忘了摘，CI 会红。
check_stub_promise() {
  local verify="./scripts/project-verify.sh"
  local ci=".github/workflows/self-test.yml"
  local is_stub=1
  if [[ -f "$verify" ]] && grep -q 'VIBE_STUB_FAIL_CLOSED' "$verify"; then
    is_stub=1
  elif [[ -f "$verify" ]] && grep -qE 'VIBE_STUB_FAIL_CLOSED' "$verify"; then
    is_stub=1
  else
    # 文件存在且不含桩标记 → 视为真校验；文件不存在 → 仍是"未接"（也算桩态，不逼摘）
    if [[ -f "$verify" ]]; then is_stub=0; else is_stub=1; fi
  fi

  if [[ $is_stub -eq 1 ]]; then
    ok "project-verify.sh 仍是 fail-closed 桩（或尚未接入），容错可保留"
    return
  fi

  # 真校验已就位：CI 里不允许再对自检/verify 步骤保留 continue-on-error
  if [[ -f "$ci" ]] && grep -qE 'continue-on-error[[:space:]]*:[[:space:]]*true' "$ci"; then
    fail "project-verify.sh 已填成真校验，但 $ci 仍带 continue-on-error:true —— 请摘除该容错（否则门禁失效 CI 也不会红）。见 TESTING.md 第 5 节"
  else
    ok "真校验已就位且 CI 无遗留容错"
  fi
}

usage() { grep -E '^#( |$)' "$0" | sed -E 's/^# ?//'; exit 0; }

case "${1:-verify}" in
  verify)
    check_deps; check_protected; check_contract; check_milestone_docs; check_coverage; check_stub_promise
    ;;
  verify-fast)
    check_deps; check_protected; check_contract; check_stub_promise
    ;;
  contract)  check_contract ;;
  guard-check) check_stub_promise ;;
  deps)      check_deps ;;
  scope)     check_scope "${2:-}" ;;
  hook)
    case "${2:-}" in
      pre-commit) check_deps; check_protected; check_contract; check_milestone_docs ;;
      pre-push)   check_coverage; check_contract ;;
      *) echo "未知 hook: $2" >&2; exit 2 ;;
    esac
    ;;
  -h|--help|help) usage ;;
  *) echo "未知子命令: $1" >&2; exit 2 ;;
esac

if [[ $FAILURES -gt 0 ]]; then
  echo -e "\n${RED}门禁未通过：$FAILURES 项违规。${NC}修复后重试；如确需豁免，按 TESTING.md 第 5 节写 ADR，不得口头豁免。"
  exit 1
fi
echo -e "\n${GRN}全部门禁通过。${NC}"
exit 0
