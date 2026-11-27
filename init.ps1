#Requires -Version 5.1
<#
.SYNOPSIS
    Vibe Contract 一键初始化（Windows PowerShell 版）：git init + 安装门禁骨架 + 首次自检。
.DESCRIPTION
    与 init.sh 行为对齐：幂等，重复执行不覆盖你已改过的 contract/ 与 project-verify.sh；
    缺命令/缺契约时门禁 fail-closed（非零退出），绝不静默放行。
.PARAMETER NoSelfCheck
    跳过首次自检（不跑 make verify-fast / vibe-guard）。
.EXAMPLE
    把 vibe-contract/ 放到项目根目录后，在项目根执行：
        powershell -ExecutionPolicy Bypass -File vibe-contract\init.ps1
.NOTES
    若系统无 make，则回退为直接调用 scripts\vibe-guard.sh verify-fast（需 Git Bash / sh 可用）；
    若连 sh 也不可用，自检步骤会提示并跳过，但门禁脚本本身已装好，待 AI 填实测试命令后生效。
#>
[CmdletBinding()]
param(
    [switch]$NoSelfCheck
)

$ErrorActionPreference = 'Stop'

# --- 定位目录 ---
$ScriptDir = $PSScriptRoot                       # ...\vibe-contract
$ProjectRoot = (Resolve-Path (Join-Path $ScriptDir '..')).Path   # 项目根
$Tpl = Join-Path $ScriptDir 'templates'

function Write-Step($msg) { Write-Host $msg -ForegroundColor Cyan }
function Write-Ok($msg)   { Write-Host $msg -ForegroundColor Green }
function Write-Warn2($msg){ Write-Host $msg -ForegroundColor Yellow }

Write-Step "==> Vibe Contract 初始化 (PowerShell)"
Write-Host "    模板目录 : $ScriptDir"
Write-Host "    项目根   : $ProjectRoot"

# 幂等拷贝助手：目标已存在则保留，不覆盖
function Copy-IfAbsent($src, $dst, $label) {
    if (Test-Path -LiteralPath $dst) {
        Write-Host "$label 已存在，保留（不覆盖）"
        return
    }
    Copy-Item -LiteralPath $src -Destination $dst -Force
    Write-Ok "$label 已安装"
}

# --- 1. git init（幂等）---
if (Test-Path (Join-Path $ProjectRoot '.git')) {
    Write-Host "[1/5] .git 已存在，跳过 git init"
} else {
    Write-Host "[1/5] git init"
    & git -C $ProjectRoot init | Out-Null
    if ($LASTEXITCODE -ne 0) { Write-Warn2 "    git init 失败（git 未安装？），跳过；可稍后手动 git init" }
}

# --- 2. 安装门禁脚本到 scripts/（不覆盖）---
$scriptsDir = Join-Path $ProjectRoot 'scripts'
New-Item -ItemType Directory -Force -Path $scriptsDir | Out-Null
Copy-IfAbsent (Join-Path $ScriptDir 'scripts\vibe-guard.sh') (Join-Path $scriptsDir 'vibe-guard.sh') '[2/5] scripts\vibe-guard.sh'

# --- 3. 安装钩子到 .vibe/hooks/ 与根目录 Makefile（不覆盖）---
$hooksDir = Join-Path $ProjectRoot '.vibe\hooks'
New-Item -ItemType Directory -Force -Path $hooksDir | Out-Null
foreach ($f in @('pre-tool-use.sh', 'lefthook.yml')) {
    $src = $null
    $c1 = Join-Path $ScriptDir ".vibe\hooks\$f"
    $c2 = Join-Path $Tpl "hooks\$f"
    if (Test-Path -LiteralPath $c1) { $src = $c1 }
    elseif (Test-Path -LiteralPath $c2) { $src = $c2 }
    if ($src) { Copy-IfAbsent $src (Join-Path $hooksDir $f) "[3/5] .vibe\hooks\$f" }
}
$makefileTpl = Join-Path $Tpl 'Makefile.vibe'
if (Test-Path -LiteralPath $makefileTpl) {
    $mkDst = Join-Path $ProjectRoot 'Makefile'
    if (Test-Path -LiteralPath $mkDst) {
        Write-Host "[3/5] Makefile 已存在，模板另存为 Makefile.vibe（自行合并）"
        Copy-Item -LiteralPath $makefileTpl -Destination (Join-Path $ProjectRoot 'Makefile.vibe') -Force
    } else {
        Write-Ok "[3/5] 安装 Makefile（来自 Makefile.vibe）"
        Copy-Item -LiteralPath $makefileTpl -Destination $mkDst -Force
    }
}

# --- 4. 安装 CI（不覆盖）---
$ciTpl = Join-Path $Tpl 'ci\ci.yml'
if (Test-Path -LiteralPath $ciTpl) {
    $wfDir = Join-Path $ProjectRoot '.github\workflows'
    New-Item -ItemType Directory -Force -Path $wfDir | Out-Null
    Copy-IfAbsent $ciTpl (Join-Path $wfDir 'ci.yml') '[4/5] .github\workflows\ci.yml'
}

# --- 5. 首次自检（预期 fail-closed）---
Write-Host "[5/5] 完成文件安装"
if ($NoSelfCheck) {
    Write-Warn2 "    -NoSelfCheck 已指定，跳过首次自检"
} else {
    Write-Host ""
    Write-Step "==> 首次自检：verify-fast（此时应 fail-closed，非零退出，属正常）"
    $makeOk = $false
    try { & make --version 2>$null | Out-Null; $makeOk = ($LASTEXITCODE -eq 0) } catch { $makeOk = $false }
    $guard = Join-Path $scriptsDir 'vibe-guard.sh'
    $failedAsExpected = $false
    try {
        if ($makeOk -and (Test-Path (Join-Path $ProjectRoot 'Makefile'))) {
            & make -C $ProjectRoot verify-fast
        } elseif (Get-Command sh -ErrorAction SilentlyContinue) {
            & sh $guard verify-fast
        } else {
            Write-Warn2 "    未找到 make / sh，跳过自检；门禁脚本已装好，待 AI 填实 scripts\project-verify.sh 后生效"
            $failedAsExpected = $true
        }
        if ($LASTEXITCODE -ne 0) { $failedAsExpected = $true }
    } catch {
        # 门禁以非零退出被捕获，属预期
        $failedAsExpected = $true
    }
    if ($failedAsExpected) {
        Write-Warn2 "    -> 已按预期被门禁拦下（fail-closed）。填好 TESTING 命令后即转为真校验。"
    }
}

Write-Host ""
Write-Step "==> 完成。下一步："
Write-Host "    1) 复制 vibe-contract\00-INIT_PROMPT.md 的「提示词正文」发给 AI"
Write-Host "    2) AI 会在 contract\ 生成契约初稿并把真实测试命令填进 scripts\project-verify.ps1 / .sh"
Write-Host "    3) 装钩子：make hooks-install（或按 README 配 .claude\settings.json 的 PreToolUse）"
