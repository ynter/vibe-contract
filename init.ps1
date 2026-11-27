#Requires -Version 5.1
<#
.SYNOPSIS
    Vibe Contract 一键初始化（Windows PowerShell 版）：git init + 安装门禁骨架 + 首次自检。
.DESCRIPTION
    与 init.sh 行为对齐：幂等，重复执行不覆盖你已改过的 contract/ 与 project-verify.sh；
    缺命令/缺契约时门禁 fail-closed（非零退出），绝不静默放行。
.PARAMETER NoSelfCheck
    跳过首次自检（不跑 make verify-fast / vibe-guard）。
.PARAMETER EnableHooks
    一步到位：非交互地把 PreToolUse 钩子写入 .claude\settings.json 并开启（与 init.sh --enable-hooks 对齐）。
.PARAMETER NoHooks
    只装脚本，不写 settings.json（钩子保持 disabled）。与 -EnableHooks 互斥，默认行为为引导询问。
.EXAMPLE
    把 vibe-contract/ 放到项目根目录后，在项目根执行：
        powershell -ExecutionPolicy Bypass -File vibe-contract\init.ps1
        powershell -ExecutionPolicy Bypass -File vibe-contract\init.ps1 -EnableHooks
.NOTES
    若系统无 make，则回退为直接调用 scripts\vibe-guard.sh verify-fast（需 Git Bash / sh 可用）；
    若连 sh 也不可用，自检步骤会提示并跳过，但门禁脚本本身已装好，待 AI 填实测试命令后生效。
#>
[CmdletBinding()]
param(
    [switch]$NoSelfCheck,
    [switch]$EnableHooks,
    [switch]$NoHooks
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
    Write-Host "[1/6] .git 已存在，跳过 git init"
} else {
    Write-Host "[1/6] git init"
    & git -C $ProjectRoot init | Out-Null
    if ($LASTEXITCODE -ne 0) { Write-Warn2 "    git init 失败（git 未安装？），跳过；可稍后手动 git init" }
}

# --- 2. 安装门禁脚本到 scripts/（不覆盖）---
$scriptsDir = Join-Path $ProjectRoot 'scripts'
New-Item -ItemType Directory -Force -Path $scriptsDir | Out-Null
Copy-IfAbsent (Join-Path $ScriptDir 'scripts\vibe-guard.sh') (Join-Path $scriptsDir 'vibe-guard.sh') '[2/6] scripts\vibe-guard.sh'

# --- 3. 安装钩子到 .vibe/hooks/ 与根目录 Makefile（不覆盖）---
$hooksDir = Join-Path $ProjectRoot '.vibe\hooks'
New-Item -ItemType Directory -Force -Path $hooksDir | Out-Null
foreach ($f in @('pre-tool-use.sh', 'lefthook.yml')) {
    $src = $null
    $c1 = Join-Path $ScriptDir ".vibe\hooks\$f"
    $c2 = Join-Path $Tpl "hooks\$f"
    if (Test-Path -LiteralPath $c1) { $src = $c1 }
    elseif (Test-Path -LiteralPath $c2) { $src = $c2 }
    if ($src) { Copy-IfAbsent $src (Join-Path $hooksDir $f) "[3/6] .vibe\hooks\$f" }
}
$makefileTpl = Join-Path $Tpl 'Makefile.vibe'
if (Test-Path -LiteralPath $makefileTpl) {
    $mkDst = Join-Path $ProjectRoot 'Makefile'
    if (Test-Path -LiteralPath $mkDst) {
        Write-Host "[3/6] Makefile 已存在，模板另存为 Makefile.vibe（自行合并）"
        Copy-Item -LiteralPath $makefileTpl -Destination (Join-Path $ProjectRoot 'Makefile.vibe') -Force
    } else {
        Write-Ok "[3/6] 安装 Makefile（来自 Makefile.vibe）"
        Copy-Item -LiteralPath $makefileTpl -Destination $mkDst -Force
    }
}

# --- 4. 安装 CI（不覆盖）---
$ciTpl = Join-Path $Tpl 'ci\ci.yml'
if (Test-Path -LiteralPath $ciTpl) {
    $wfDir = Join-Path $ProjectRoot '.github\workflows'
    New-Item -ItemType Directory -Force -Path $wfDir | Out-Null
    Copy-IfAbsent $ciTpl (Join-Path $wfDir 'ci.yml') '[4/6] .github\workflows\ci.yml'
}

# --- 5. 写入 PreToolUse 钩子到 .claude\settings.json（默认引导 / -EnableHooks 强制 / -NoHooks 跳过）---
function Enable-VibeHooks {
    $settings = Join-Path $ProjectRoot '.claude\settings.json'
    $tplFile  = Join-Path $Tpl 'settings.claude.json'
    New-Item -ItemType Directory -Force -Path (Join-Path $ProjectRoot '.claude') | Out-Null
    if (-not (Test-Path -LiteralPath $settings)) {
        Copy-Item -LiteralPath $tplFile -Destination $settings -Force
        Write-Ok "[5/6] 已写入 .claude\settings.json（PreToolUse 已开启）"
        return
    }
    # 已存在：只增补 hooks.PreToolUse，保留其它配置
    try {
        $a = Get-Content -LiteralPath $settings -Raw -Encoding UTF8 | ConvertFrom-Json
        $b = Get-Content -LiteralPath $tplFile -Raw -Encoding UTF8 | ConvertFrom-Json
        if (-not $a.hooks) { $a | Add-Member -NotePropertyName hooks -NotePropertyValue ([pscustomobject]@{}) }
        if (-not $a.hooks.PreToolUse) { $a.hooks | Add-Member -NotePropertyName PreToolUse -NotePropertyValue @() }
        $existing = @($a.hooks.PreToolUse | ForEach-Object { ($_ | ConvertTo-Json -Compress -Depth 10) })
        foreach ($h in $b.hooks.PreToolUse) {
            $key = $h | ConvertTo-Json -Compress -Depth 10
            if ($existing -notcontains $key) { $a.hooks.PreToolUse += $h }
        }
        $a | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $settings -Encoding UTF8
        Write-Ok "[5/6] 已合并 PreToolUse 进既有 .claude\settings.json（保留原有配置）"
    } catch {
        Write-Warn2 "[5/6] !!! 合并 settings.json 失败：$($_.Exception.Message)"
        Write-Warn2 "     请手动把 templates\settings.claude.json 的 hooks.PreToolUse 段并入你的 settings.json"
    }
}

$hookChoice = 'ask'
if ($EnableHooks) { $hookChoice = 'yes' } elseif ($NoHooks) { $hookChoice = 'no' }
switch ($hookChoice) {
    'yes' { Enable-VibeHooks }
    'no'  { Write-Host "[5/6] 按 -NoHooks 跳过：钩子保持 disabled（可稍后 make hooks-install 开启）" }
    'ask' {
        if ([Environment]::UserInteractive) {
            $ans = Read-Host "[5/6] 是否现在写入 .claude\settings.json 开启 PreToolUse 硬门禁？[Y/n]"
            if ($ans -match '^[Nn]') {
                Write-Host "       跳过。稍后可: make hooks-install 或 init.ps1 -EnableHooks"
            } else { Enable-VibeHooks }
        } else {
            Write-Host "[5/6] 非交互环境：默认写入 settings.json 开启钩子（不想开启用 -NoHooks）"
            Enable-VibeHooks
        }
    }
}

# --- 6. 首次自检（预期 fail-closed）---
Write-Host "[6/6] 完成文件安装"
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
$settingsFile = Join-Path $ProjectRoot '.claude\settings.json'
if ((Test-Path -LiteralPath $settingsFile) -and (Select-String -LiteralPath $settingsFile -Pattern 'PreToolUse' -Quiet)) {
    Write-Host "    3) ✅ PreToolUse 钩子已开启（.claude\settings.json）——重开 Claude Code 会话后生效" -ForegroundColor Green
} else {
    Write-Host "    3) 钩子未开启：稍后执行 make hooks-install 或 init.ps1 -EnableHooks"
}
