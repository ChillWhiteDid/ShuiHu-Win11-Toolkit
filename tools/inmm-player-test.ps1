<#
  inmm-player-test.ps1 - 批量试 InMM 的 Player%d 后端，找出能在 Win11 上渲染 MP3 的那一档

  背景：_inmm.log 里每局都报「ERROR 无法渲染 ...Music\Track02.mp3」，
        InMM 的 Player1（对应 *.mp3）当前 = 6，渲染失败。
        脚本逐个改 HKCU\Software\irori\_inmm.dll\Player\Player1 = 0..N，
        每档快速跑一次游戏（skip_intro=1，约 20s 内就会触发 BGM 请求），
        读 _inmm.log 判断是否还报「无法渲染」。

  前置：bin\shim.ini 里 inmm=1、skip_intro=1；注册表 ErrDispLevel=0（避免模态错误框卡住）。

  用法：powershell -NoProfile -ExecutionPolicy Bypass -File tools\inmm-player-test.ps1 [-Ids 0,1,2,3,4,5,7,8] [-Sec 20]
#>
[CmdletBinding()]
param(
    [string]$IdList = "0,1,2,3,4,5,7,8",
    [int]$Sec = 20,
    [string]$Exe = 'ShuiHu_org.exe'
)
$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$game = Join-Path $root 'out\game'
$inmmLog = Join-Path $game '_inmm.log'
$shimLog = Join-Path $root 'bin\shim.log'
$regKey = 'HKCU\Software\irori\_inmm.dll\Player'

function Read-SharedText($path) {
    if (-not (Test-Path -LiteralPath $path)) { return '' }
    try {
        $fs = [IO.File]::Open($path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
        $sr = New-Object IO.StreamReader($fs, [Text.Encoding]::GetEncoding(936))
        $t = $sr.ReadToEnd(); $sr.Close(); $fs.Close(); return $t
    } catch { return "[read-error] $($_.Exception.Message)" }
}

$ids = $IdList.Split(",") | ForEach-Object { [int]$_.Trim() }
$results = @()
foreach ($id in $ids) {
    reg add $regKey /v Player1 /t REG_DWORD /d $id /f 2>&1 | Out-Null
    Get-Process -Name 'ShuiHu*','_inmmserv' -ErrorAction SilentlyContinue | ForEach-Object { try { $_.Kill() } catch { } }
    Start-Sleep -Milliseconds 500
    if (Test-Path -LiteralPath $inmmLog) { Remove-Item -LiteralPath $inmmLog -Force -ErrorAction SilentlyContinue }
    if (Test-Path -LiteralPath $shimLog) { Remove-Item -LiteralPath $shimLog -Force -ErrorAction SilentlyContinue }

    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = (Join-Path $game $Exe); $psi.WorkingDirectory = $game; $psi.UseShellExecute = $false
    $p = [Diagnostics.Process]::Start($psi)
    Start-Sleep -Seconds $Sec
    $servCpu = 0.0; $servAlive = $false
    $svc = Get-Process -Name '_inmmserv' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($svc) { $servAlive = $true; try { $servCpu = [math]::Round($svc.TotalProcessorTime.TotalSeconds, 2) } catch { } }
    $alive = -not $p.HasExited
    if (-not $p.HasExited) { try { $p.Kill() } catch { } }
    Start-Sleep -Milliseconds 600

    $logText = Read-SharedText $inmmLog
    try { [IO.File]::WriteAllText((Join-Path $root ("out\tmp\inmm-player-{0}.log" -f $id)), $logText, (New-Object Text.UTF8Encoding $false)) } catch { }
    $errCount = ([regex]::Matches($logText, 'ERROR')).Count
    $renderErr = $logText -match '无法渲染'
    $patched = ''
    if (Test-Path -LiteralPath $shimLog) {
        $sl = Get-Content -LiteralPath $shimLog -Encoding Default -Raw
        $m = [regex]::Match($sl, 'inmm: patched (\d+) WINMM imports')
        if ($m.Success) { $patched = $m.Groups[1].Value }
    }
    $results += [pscustomobject]@{
        Player1   = $id
        alive     = $alive
        servAlive = $servAlive
        servCpu   = $servCpu
        renderErr = $renderErr
        errCount  = $errCount
        patched   = $patched
        logBytes  = $logText.Length
        tail      = (($logText -split "`r?`n" | Where-Object { $_ -match 'ERROR' } | Select-Object -Last 1))
    }
    Write-Host ("Player1={0,-2} alive={1,-5} serv={2,-5} cpu={3,-5} renderErr={4,-5} patched={5} logBytes={6}" -f $id, $alive, $servAlive, $servCpu, $renderErr, $patched, $logText.Length)
}

Write-Host ''
Write-Host '=== 汇总 ==='
$results | Format-Table -AutoSize
Write-Host ''
Write-Host '=== 候选（无「无法渲染」的档位）==='
$ok = $results | Where-Object { -not $_.renderErr }
if ($ok) { $ok | Format-Table -AutoSize } else { Write-Host '（全部仍报无法渲染）' }