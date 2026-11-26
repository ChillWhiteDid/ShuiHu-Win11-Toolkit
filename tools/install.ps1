<#
  install.ps1 - 把中间层 DLL 注册成当前用户的 CLSID_DirectDraw 处理器。

  原理：COM 查类时 HKCR 是 HKLM\Software\Classes 与 HKCU\Software\Classes 的合并视图，
        当前用户优先。所以只写 HKCU 就能覆盖系统的 ddraw.dll，且不需要管理员。
        DLL 内部按进程名白名单生效，其它程序自动转发回 system32\ddraw.dll。

  用法：
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\install.ps1
    powershell ... -File tools\install.ps1 -Show
#>
[CmdletBinding()]
param([switch]$Show)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$dll  = Join-Path $root 'bin\ShuiHuDDraw.dll'
$CLSID = '{D7B70EE0-4340-11CF-B063-0020AFC2CD35}'
$keyPath = "HKCU\Software\Classes\CLSID\$CLSID\InprocServer32"
$keyRoot = "HKCU\Software\Classes\CLSID\$CLSID"
# 32 位进程（游戏本体）查的是 32 位注册表视图，必须同时写 Wow6432Node；
# 只写 64 位视图时 reg query /reg:32 报 "unable to find"，游戏会走系统 ddraw.dll。
$keyPath32 = "HKCU\Software\Classes\Wow6432Node\CLSID\$CLSID\InprocServer32"
$keyRoot32 = "HKCU\Software\Classes\Wow6432Node\CLSID\$CLSID"
$backupDir = Join-Path $root 'out\backup'

# 统一用 cmd /c 调 reg：避免 PowerShell 把 reg.exe 的 stderr 变成异常
function RegQuery([string]$k) {
    $lines = & cmd /c "reg query `"$k`" 2>nul"
    return @{ Code = $LASTEXITCODE; Lines = @($lines) }
}

function Show-State {
    Write-Host "CLSID : $CLSID"
    Write-Host "DLL   : $dll  (exists=$(Test-Path -LiteralPath $dll))"
    $r = RegQuery $keyPath
    if ($r.Code -eq 0) {
        Write-Host "HKCU  : 已注册（64 位视图）"
        $r.Lines | Where-Object { $_ -match 'REG_' } | ForEach-Object { Write-Host ("        " + $_.Trim()) }
    } else {
        Write-Host "HKCU  : 64 位视图未注册"
    }
    $r32 = RegQuery $keyPath32
    if ($r32.Code -eq 0) {
        Write-Host "HKCU  : 已注册（Wow6432Node / 32 位视图，游戏实际读这个）"
        $r32.Lines | Where-Object { $_ -match 'REG_' } | ForEach-Object { Write-Host ("        " + $_.Trim()) }
    } else {
        Write-Host "HKCU  : Wow6432Node 未注册（游戏不会走中间层！）"
    }
}

if ($Show) { Show-State; exit 0 }

if (-not (Test-Path -LiteralPath $dll)) { Write-Host "MISSING: $dll"; exit 2 }

# InMM 音乐层环境：_inmm.dll 需要 HKCU\Software\irori\_inmm.dll 才肯工作（否则游戏里没 BGM）
# 游戏目录自带 音乐环境注册.reg，缺就导入（只写 HKCU，可回退）
$regFile = Join-Path (Join-Path $root 'out\game') '音乐环境注册.reg'
if ((Test-Path -LiteralPath $regFile) -and -not (Test-Path 'HKCU:\Software\irori')) {
    & cmd /c "reg import `"$regFile`" >nul 2>nul"
    if ($LASTEXITCODE -eq 0) { Write-Host "inmm: 已导入 HKCU\Software\irori（音乐环境）" }
    else { Write-Host "inmm: 导入音乐环境注册.reg 失败（不影响画面，只有 BGM 会静音）" }
} else {
    Write-Host "inmm: HKCU\Software\irori 已存在（或缺少 reg 文件），跳过"
}
if (-not (Test-Path -LiteralPath $backupDir)) { New-Item -ItemType Directory -Path $backupDir -Force | Out-Null }
$bak = Join-Path $backupDir 'hkcu-clsid-directdraw-before.reg'
if ((RegQuery $keyRoot).Code -eq 0) {
    & cmd /c "reg export `"$keyRoot`" `"$bak`" /y >nul 2>nul"
    if (Test-Path -LiteralPath $bak) { Write-Host "backup: $bak" }
}
$bak32 = Join-Path $backupDir 'hkcu-clsid-directdraw-before-wow6432.reg'
if ((RegQuery $keyRoot32).Code -eq 0) {
    & cmd /c "reg export `"$keyRoot32`" `"$bak32`" /y >nul 2>nul"
    if (Test-Path -LiteralPath $bak32) { Write-Host "backup: $bak32" }
}

foreach ($kp in @(@{ p = $keyPath; root = $keyRoot }, @{ p = $keyPath32; root = $keyRoot32 })) {
    & cmd /c "reg add `"$($kp.p)`" /ve /t REG_SZ /d `"$dll`" /f >nul 2>nul"
    if ($LASTEXITCODE -ne 0) { Write-Host ("FAILED: reg add (default) " + $kp.p); exit 3 }
    & cmd /c "reg add `"$($kp.p)`" /v ThreadingModel /t REG_SZ /d Both /f >nul 2>nul"
    if ($LASTEXITCODE -ne 0) { Write-Host ("FAILED: reg add ThreadingModel " + $kp.p); exit 3 }
}

Write-Host "installed."
Show-State
exit 0