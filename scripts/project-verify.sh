#!/usr/bin/env bash
# project-verify.sh —— 项目真实测试+覆盖率命令（由使用者在第二阶段填实）
#
# 这是一个 fail-closed 桩：在填实之前，它一律以非零退出，绝不放行。
# 标记 VIBE_STUB_FAIL_CLOSED 供 vibe-guard.sh guard-check 识别"当前是桩还是真校验"：
#   - 只要本文件还含这行标记，CI 的 continue-on-error 容错就允许保留；
#   - 一旦你把下面替换成真实测试命令并删掉本标记，guard-check 会要求你同步摘掉 CI 容错。
#
# 填实示例（Node）：
#   npm test -- --coverage --coverageThreshold='{"global":{"lines":'"$1"'}}'
# 填实示例（Python）：
#   pytest --cov=src --cov-fail-under="$1"
set -euo pipefail
echo "[GATE FAIL] project-verify.sh 仍是 fail-closed 桩（VIBE_STUB_FAIL_CLOSED）。" >&2
echo "            请在 TESTING.md 第 4 节填实真实测试+覆盖率命令后删除本标记。" >&2
exit 2
