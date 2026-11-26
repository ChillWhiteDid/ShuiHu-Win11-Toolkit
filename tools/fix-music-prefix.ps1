<#
  fix-music-prefix.ps1 - 去掉 Music\*.mp3 开头的 0 字节前缀（BGM 修复）

  背景（2026-11-26 实测）：随盘的 23 首 BGM（Music\Track02.mp3 ... Track24.mp3）
  每首开头都有 **417 个 0x00 字节**，MPEG 帧从偏移 417 才开始。
  - 系统 MCI（mpegvideo）能容忍这段垃圾，所以直接播没问题；
  - 但 InMM 的 DirectShow 播放器（Player=6，`_inmm.log` 报「无法渲染 xxx.mp3」）会渲染失败
    → 游戏卡在片头之后。把这 417 字节切掉，InMM 就能正常播放（实测设备峰值 64%，`_inmm.log` 无错误）。

  用法：
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\fix-music-prefix.ps1              # 只检查（dry-run）
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\fix-music-prefix.ps1 -Apply       # 执行（先备份）
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\fix-music-prefix.ps1 -Apply -MusicDir D:\SomeGame\Music
#>
[CmdletBinding()]
param(
    [string]$MusicDir = '',
    [string]$BackupDir = '',
    [switch]$Apply
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
if (-not $MusicDir)  { $MusicDir  = Join-Path $root 'out\game\Music' }
if (-not $BackupDir) { $BackupDir = Join-Path $root 'out\tmp\music-orig' }
if (-not (Test-Path -LiteralPath $MusicDir)) { Write-Host ("[FAIL] 音乐目录不存在: " + $MusicDir); exit 2 }

$files = Get-ChildItem -LiteralPath $MusicDir -Filter '*.mp3' | Sort-Object Name
Write-Host ("目录: " + $MusicDir)
Write-Host ("找到 {0} 个 mp3；模式 = {1}" -f $files.Count, ($(if ($Apply) { 'APPLY（会改写，先备份）' } else { 'dry-run' })))
if ($files.Count -eq 0) { Write-Host '[FAIL] 没有 mp3'; exit 2 }

if ($Apply -and -not (Test-Path -LiteralPath $BackupDir)) { New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null }

$totalTrim = 0; $changed = 0; $errors = 0
foreach ($f in $files) {
    $b = [IO.File]::ReadAllBytes($f.FullName)
    # 统计前导 0 字节数
    $z = 0
    while ($z -lt $b.Length -and $b[$z] -eq 0) { $z++ }
    $need = ($z -gt 0 -and $z -lt $b.Length)
    $status = if ($need) { "前导0={0} 字节 → 需修剪" -f $z } else { "无需处理" }
    Write-Host ("  {0,-14} size={1,9:N0}  {2}" -f $f.Name, $b.Length, $status)
    if (-not $need) { continue }
    if (-not $Apply) { $totalTrim += $z; $changed++; continue }
    try {
        $bak = Join-Path $BackupDir $f.Name
        if (-not (Test-Path -LiteralPath $bak)) { [IO.File]::WriteAllBytes($bak, $b) }
        $out = New-Object byte[] ($b.Length - $z)
        [Array]::Copy($b, $z, $out, 0, $out.Length)
        [IO.File]::WriteAllBytes($f.FullName, $out)
        $totalTrim += $z; $changed++
    } catch {
        Write-Host ("    [ERROR] " + $_.Exception.Message); $errors++
    }
}

Write-Host ''
if ($Apply) {
    Write-Host ("修剪完成：{0} 个文件，共去掉 {1:N0} 字节；备份在 {2}" -f $changed, $totalTrim, $BackupDir)
} else {
    Write-Host ("dry-run：{0} 个文件需要修剪，共 {1:N0} 字节；加 -Apply 执行" -f $changed, $totalTrim)
}
if ($errors -gt 0) { Write-Host ("[FAIL] {0} 个文件出错" -f $errors); exit 1 }
exit 0