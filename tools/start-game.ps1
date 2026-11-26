<#
  start-game.ps1 - 启动游戏（自动选 exe）+ BGM 前置检查

  exe 选择优先级（用户要求）：
    1) out\game\ShuiHu_org.exe      —— 原版（未打 InMM 音频补丁），中间层的主要开发/运行目标
    2) 若没有 ShuiHu_org.exe 但有 ShuiHu.org → 复制成 ShuiHu_org.exe 再用（白名单按 exe 名生效）
    3) 否则用 out\game\ShuiHu.exe   —— 某些下载包里它就是原版；也可能是已打补丁的 InMM 版

  BGM：中间层已接管 CD-Audio MCI 自己播（bin\shim.ini 的 bgm=1，默认开）：
  - 优先 Music\*.cue + cue 指向的 *.bin（原版 CD 镜像，按轨表读 CD-DA PCM）
  - 其次 Music\TrackNN.mp3（系统 MCI mpegvideo 解码）
  - 都没有 → 静音（返回 262，不阻塞游戏）
  - bgm=1 时 InMM 的 IAT 补丁会被跳过；音乐文件需用户自备放 out\game\Music\（不入代码仓库）

  用法：
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\start-game.ps1
    powershell ... -File tools\start-game.ps1 -NoStart        # 只看选择与检查结果，不启动
    powershell ... -File tools\start-game.ps1 -Exe ShuiHu.exe -Wait
#>
[CmdletBinding()]
param(
    [string]$Exe = '',
    [switch]$NoStart,
    [switch]$Wait
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$game = Join-Path $root 'out\game'
$ini  = Join-Path $root 'bin\shim.ini'

if (-not (Test-Path -LiteralPath $game)) { Write-Host ("[FAIL] 游戏副本不存在: " + $game); exit 2 }

# ---- 1) 选 exe ----
if (-not $Exe) {
    $org   = Join-Path $game 'ShuiHu_org.exe'
    $orig  = Join-Path $game 'ShuiHu.org'
    $plain = Join-Path $game 'ShuiHu.exe'
    if (Test-Path -LiteralPath $org) {
        $Exe = 'ShuiHu_org.exe'
    } elseif (Test-Path -LiteralPath $orig) {
        Copy-Item -LiteralPath $orig -Destination $org -Force
        $Exe = 'ShuiHu_org.exe'
        Write-Host '  (没有 ShuiHu_org.exe，已从 ShuiHu.org 复制一份)'
    } elseif (Test-Path -LiteralPath $plain) {
        $Exe = 'ShuiHu.exe'
    } else {
        Write-Host ('[FAIL] 目录里没有 ShuiHu_org.exe / ShuiHu.org / ShuiHu.exe: ' + $game); exit 2
    }
}
$exePath = Join-Path $game $Exe
if (-not (Test-Path -LiteralPath $exePath)) { Write-Host ('[FAIL] 找不到: ' + $exePath); exit 2 }

# ---- 2) 判断这个 exe 是不是 InMM 补丁版（看导入表里有没有 _INMM.dll）----
function Test-ImportsInmm([string]$path) {
    try {
        $b = [IO.File]::ReadAllBytes($path)
        $ascii = [Text.Encoding]::ASCII.GetString($b)
        return ($ascii.IndexOf('_INMM.dll', [StringComparison]::OrdinalIgnoreCase) -ge 0)
    } catch { return $false }
}
$isPatched = Test-ImportsInmm $exePath

# ---- 3) BGM 检查（中间层自播：优先 CD 镜像，其次 MP3）----
$inmmDll  = Test-Path -LiteralPath (Join-Path $game '_inmm.dll')
$inmmServ = Test-Path -LiteralPath (Join-Path $game '_inmmserv.exe')
$inmmIni  = Test-Path -LiteralPath (Join-Path $game '_inmm.ini')
$regOk    = $false
try { $null = Get-ItemProperty -Path 'HKCU:\Software\irori\_inmm.dll' -ErrorAction Stop; $regOk = $true } catch { $regOk = $false }
$inmmOn = $false
$bgmOn  = $true
if (Test-Path -LiteralPath $ini) {
    $txt = [IO.File]::ReadAllText($ini, [Text.Encoding]::Unicode)
    $m = [regex]::Match($txt, '(?m)^inmm=(\d)'); if ($m.Success) { $inmmOn = ($m.Groups[1].Value -ne '0') }
    $m = [regex]::Match($txt, '(?m)^bgm=(\d)');  if ($m.Success) { $bgmOn  = ($m.Groups[1].Value -ne '0') }
}
$musicDir = Join-Path $game 'Music'
$mp3s = @(Get-ChildItem -LiteralPath $musicDir -Filter '*.mp3' -ErrorAction SilentlyContinue)
$cdBin = $null; $cdCue = $null
foreach ($c in @(Get-ChildItem -LiteralPath $musicDir -Filter '*.cue' -ErrorAction SilentlyContinue)) {
    $ct = [IO.File]::ReadAllText($c.FullName, [Text.Encoding]::Default)
    $m = [regex]::Match($ct, '(?i)FILE\s+"([^"]+)"')
    if ($m.Success) {
        $cand = Join-Path $musicDir $m.Groups[1].Value
        if (Test-Path -LiteralPath $cand) { $cdCue = $c.Name; $cdBin = (Split-Path $cand -Leaf); break }
    }
}

Write-Host ''
Write-Host ('exe          : ' + $exePath)
Write-Host ('类型         : ' + $(if ($isPatched) { 'InMM 补丁版（导入 _INMM.dll）' } else { '原版（导入 WINMM.dll）' }))
Write-Host ('shim.ini     : bgm=' + [int]$bgmOn + '  inmm=' + [int]$inmmOn + $(if ($bgmOn) { '（bgm=1 时由中间层播，InMM 补丁会被跳过）' } else { '' }))
Write-Host ('BGM 音源     : ' + $(if ($cdBin) { 'CD 镜像 ' + $cdBin + ' + ' + $cdCue } else { '无（Music\ 里没有 *.cue + 对应 *.bin）' }))
Write-Host ('Music\*.mp3  : {0} 首' -f $mp3s.Count)
$bgm = '无'
if (-not $bgmOn) { $bgm = '无（shim.ini bgm=0）' }
elseif ($cdBin) { $bgm = '有：从 CD 镜像播 CD 音轨（优先）' }
elseif ($mp3s.Count -gt 0) { $bgm = '有：播 Music\TrackNN.mp3' }
else { $bgm = '无：Music\ 里既没有 CD 镜像（*.cue+*.bin）也没有 TrackNN.mp3，自行放入即可' }
Write-Host ('预计 BGM     : ' + $bgm)
Write-Host ''
Write-Host ''

if ($NoStart) { Write-Host '（-NoStart：不启动）'; exit 0 }

Get-Process -Name 'ShuiHu*','_inmmserv' -ErrorAction SilentlyContinue | ForEach-Object { try { $_.Kill() } catch { } }
Start-Sleep -Milliseconds 300
$psi = New-Object Diagnostics.ProcessStartInfo
$psi.FileName = $exePath
$psi.WorkingDirectory = $game
$psi.UseShellExecute = $false
$p = [Diagnostics.Process]::Start($psi)
Write-Host ('已启动 pid=' + $p.Id)
if ($Wait) { $p.WaitForExit(); Write-Host ('退出码=' + $p.ExitCode) }
exit 0
