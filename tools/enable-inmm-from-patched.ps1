<#
  enable-inmm-from-patched.ps1 - 给干净的 out\game 临时补上 InMM 音乐层（从 ShuiHu_Patched 复制）

  【已过时】2026-11-26 起中间层自带 BGM（`bin\shim.ini` 的 `bgm=1`，优先 CD 镜像、其次 MP3），本脚本仅作旧方案保留。
  背景：`out\game` 现在是 **ShuiHu_ORI（CD 原盘副本，530 文件）**，里面没有 mp3、没有 InMM 文件。
  原版 exe 的 BGM 走 MCI CD 音轨（Win11 无光盘 → 静音）；要让"补丁包那套 InMM + mp3"在干净副本上
  也能出声，用本脚本从 `..\ShuiHu_Patched` 把 InMM 文件和 Music\*.mp3 复制过来，并修剪 mp3 前导 0 字节
  （InMM 的 DirectShow 播放器要求，否则会「无法渲染」并卡住）。

  这只是**测试用旁路**；长期方案是中间层自己做 CD-Audio MCI 模拟（直接读 CD1.bin 的音轨，不需要 mp3/InMM）。

  用法：
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\enable-inmm-from-patched.ps1 -WhatIf
    powershell ... -File tools\enable-inmm-from-patched.ps1            # 复制 + 修剪 + 设 inmm=1
    powershell ... -File tools\enable-inmm-from-patched.ps1 -Remove    # 还原：删掉复制进来的文件、inmm=0
#>
[CmdletBinding()]
param(
    [string]$PatchedDir = '',
    [string]$GameDir = '',
    [switch]$Remove,
    [switch]$WhatIf
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
if (-not $PatchedDir) { $PatchedDir = Join-Path (Split-Path -Parent $root) 'ShuiHu_Patched' }
if (-not $GameDir)    { $GameDir    = Join-Path $root 'out\game' }
$ini = Join-Path $root 'bin\shim.ini'

if (-not (Test-Path -LiteralPath $GameDir)) { Write-Host ('[FAIL] 游戏副本不存在: ' + $GameDir); exit 2 }
if (-not $Remove -and -not (Test-Path -LiteralPath $PatchedDir)) { Write-Host ('[FAIL] 补丁包不存在: ' + $PatchedDir); exit 2 }

$inmmFiles = @('_inmm.dll', '_inmm.ini', '_inmmserv.exe', '_inmmcnf.exe', '_inmmcnf.ini', '音乐环境注册.reg')
$mp3Src = Join-Path $PatchedDir 'Music'
$mp3Dst = Join-Path $GameDir 'Music'

if ($Remove) {
    Write-Host '=== 还原：删除 InMM 文件与 Music 目录，并设 inmm=0 ==='
    foreach ($f in $inmmFiles) {
        $p = Join-Path $GameDir $f
        if (Test-Path -LiteralPath $p) { if (-not $WhatIf) { Remove-Item -LiteralPath $p -Force }; Write-Host ('  - ' + $f) }
    }
    if (Test-Path -LiteralPath $mp3Dst) { if (-not $WhatIf) { Remove-Item -LiteralPath $mp3Dst -Recurse -Force }; Write-Host '  - Music\' }
    $txt = [IO.File]::ReadAllText($ini, [Text.Encoding]::Unicode)
    $txt = [regex]::Replace($txt, '(?m)^inmm=\d', 'inmm=0')
    if (-not $WhatIf) { [IO.File]::WriteAllText($ini, $txt, (New-Object Text.UnicodeEncoding $false, $true)) }
    Write-Host ('  shim.ini: inmm=0（' + $(if ($WhatIf) { 'WhatIf 未写' } else { '已写' }) + '）')
    Write-Host ('剩余 Music 文件: ' + (@(Get-ChildItem -LiteralPath $GameDir -Recurse -Filter '*.mp3' -ErrorAction SilentlyContinue).Count))
    exit 0
}

Write-Host ('补丁包: ' + $PatchedDir)
Write-Host ('目标  : ' + $GameDir)
Write-Host '=== 1) 复制 InMM 文件 ==='
foreach ($f in $inmmFiles) {
    $src = Join-Path $PatchedDir $f
    if (-not (Test-Path -LiteralPath $src)) { Write-Host ('  [跳过] 补丁包里没有 ' + $f); continue }
    Write-Host ('  + ' + $f)
    if (-not $WhatIf) { Copy-Item -LiteralPath $src -Destination (Join-Path $GameDir $f) -Force }
}
Write-Host '=== 2) 复制 Music\*.mp3 ==='
if (-not (Test-Path -LiteralPath $mp3Src)) { Write-Host '  [跳过] 补丁包没有 Music 目录' }
else {
    if (-not $WhatIf -and -not (Test-Path -LiteralPath $mp3Dst)) { New-Item -ItemType Directory -Path $mp3Dst -Force | Out-Null }
    $mp3s = Get-ChildItem -LiteralPath $mp3Src -Filter '*.mp3'
    foreach ($m in $mp3s) { if (-not $WhatIf) { Copy-Item -LiteralPath $m.FullName -Destination (Join-Path $mp3Dst $m.Name) -Force } }
    Write-Host ('  复制 {0} 个 mp3 -> Music\' -f $mp3s.Count)
}
Write-Host '=== 3) 修剪 mp3 前导 0 字节（InMM DirectShow 要求）==='
if (-not $WhatIf) {
    & (Join-Path $PSScriptRoot 'fix-music-prefix.ps1') -MusicDir $mp3Dst -Apply | Out-Host
} else { Write-Host '  (WhatIf 跳过)' }
Write-Host '=== 4) shim.ini: inmm=1 ==='
$txt = [IO.File]::ReadAllText($ini, [Text.Encoding]::Unicode)
$txt = [regex]::Replace($txt, '(?m)^inmm=\d', 'inmm=1')
if (-not $WhatIf) { [IO.File]::WriteAllText($ini, $txt, (New-Object Text.UnicodeEncoding $false, $true)) }
Write-Host ('  inmm=1（' + $(if ($WhatIf) { 'WhatIf 未写' } else { '已写' }) + '）')
Write-Host ''
Write-Host '完成。启动（原版 exe + inmm=1，有 BGM）：tools\start-game.ps1'
Write-Host '注意：HKCU\Software\irori 需已导入（tools\install.ps1 会导 音乐环境注册.reg）。'
Write-Host '还原：tools\enable-inmm-from-patched.ps1 -Remove'