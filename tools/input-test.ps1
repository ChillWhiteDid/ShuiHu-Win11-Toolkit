<#
  input-test.ps1 - 在标题画面尝试送输入（键盘/鼠标），看游戏是否响应（开始新游戏）

  背景：游戏的消息映射表里没有鼠标消息（分析报告 §4.86），输入走队列 DAT_00448900；
        生产者未定，所以这里同时试两条路：
          1) PostMessage(WM_KEYDOWN/WM_CHAR) —— 走窗口消息（PreTranslateMessage → 0x412A10）
          2) SendInput 绝对坐标鼠标点击 —— 走系统输入（若有 WH_MOUSE 钩子/轮询 GetCursorPos）

  用法：
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\input-test.ps1 -ReadySec 110
    powershell ... -File tools\input-test.ps1 -Exe ShuiHu.exe -ReadySec 30
#>
[CmdletBinding()]
param(
    [string]$Exe = 'ShuiHu_org.exe',
    [int]   $ReadySec = 110,
    [switch]$KeepRunning
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$game = Join-Path $root 'out\game'
$log  = Join-Path $root 'bin\shim.log'
$dumpDir = Join-Path $root 'bin\dump'

$cs = @'
using System;
using System.Runtime.InteropServices;

public static class Inp
{
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h, uint msg, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint dx, uint dy, uint data, UIntPtr extra);
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }

    public const uint WM_KEYDOWN = 0x0100, WM_KEYUP = 0x0101, WM_CHAR = 0x0102;
    public const uint LEFTDOWN = 0x0002, LEFTUP = 0x0004;

    public static void Key(IntPtr h, int vk, char ch)
    {
        PostMessageW(h, WM_KEYDOWN, (IntPtr)vk, (IntPtr)1);
        PostMessageW(h, WM_KEYUP, (IntPtr)vk, unchecked((IntPtr)0xC0000001));
        PostMessageW(h, WM_CHAR, (IntPtr)ch, (IntPtr)1);
    }

    // 在客户区坐标点击
    public static void Click(IntPtr h, int cx, int cy)
    {
        POINT p = new POINT(); p.X = cx; p.Y = cy;
        ClientToScreen(h, ref p);
        SetCursorPos(p.X, p.Y);
        System.Threading.Thread.Sleep(120);
        mouse_event(LEFTDOWN, 0, 0, 0, UIntPtr.Zero);
        System.Threading.Thread.Sleep(60);
        mouse_event(LEFTUP, 0, 0, 0, UIntPtr.Zero);
    }
}
'@
if (-not ('Inp' -as [type])) { Add-Type -TypeDefinition $cs -Language CSharp }

Get-Process -Name 'ShuiHu*','_inmmserv' -ErrorAction SilentlyContinue | ForEach-Object { try{$_.Kill()}catch{} }
Start-Sleep -Milliseconds 400
if (Test-Path -LiteralPath $log) { Remove-Item -LiteralPath $log -Force }
if (Test-Path -LiteralPath $dumpDir) { Remove-Item -LiteralPath $dumpDir -Recurse -Force }

$exe = Join-Path $game $Exe
$psi = New-Object Diagnostics.ProcessStartInfo
$psi.FileName = $exe; $psi.WorkingDirectory = $game; $psi.UseShellExecute = $false
$t0 = Get-Date
$p = [Diagnostics.Process]::Start($psi)
Write-Host ("start {0} pid={1}" -f $Exe, $p.Id)

$hwnd = [IntPtr]::Zero
$dl = $t0.AddSeconds(15)
while ((Get-Date) -lt $dl -and $hwnd -eq [IntPtr]::Zero) {
    Start-Sleep -Milliseconds 200
    if ($p.HasExited) { break }
    $q = Get-Process -Id $p.Id -ErrorAction SilentlyContinue
    if ($q) { $q.Refresh(); if ($q.MainWindowHandle -ne 0) { $hwnd = $q.MainWindowHandle } }
}
if ($hwnd -eq [IntPtr]::Zero) { Write-Host 'no window'; exit 2 }
Write-Host ("window=0x{0:X}; waiting {1}s for intro ..." -f [int64]$hwnd, $ReadySec)

while (((Get-Date) - $t0).TotalSeconds -lt $ReadySec -and -not $p.HasExited) { Start-Sleep -Milliseconds 200 }
if ($p.HasExited) { Write-Host 'exited before input'; exit 3 }

$frames0 = 0
if (Test-Path -LiteralPath $log) {
    $m = Select-String -LiteralPath $log -Pattern 'present: frame=(\d+)' | Select-Object -Last 1
    if ($m) { $frames0 = [int]$m.Matches[0].Groups[1].Value }
}
$dumps0 = @(Get-ChildItem -LiteralPath $dumpDir -Filter '*.bmp' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)
Write-Host ("before input: lastLoggedFrame={0} dumps={1}" -f $frames0, $dumps0.Count)

# 1) 键盘：回车 / 空格
Write-Host 'send: Enter, Space (PostMessage)'
[Inp]::SetForegroundWindow($hwnd) | Out-Null
[Inp]::Key($hwnd, 0x0D, "`r")
Start-Sleep -Milliseconds 400
[Inp]::Key($hwnd, 0x20, " ")
Start-Sleep -Milliseconds 1500

# 2) 鼠标：按 640x480 客户区坐标点标题菜单（新遊戲在 (320,199) 附近）
foreach ($pt in @(@(320,199), @(320,199), @(320,154), @(320,244))) {
    Write-Host ("send: click client ({0},{1})" -f $pt[0], $pt[1])
    [Inp]::Click($hwnd, $pt[0], $pt[1])
    Start-Sleep -Milliseconds 800
}

Start-Sleep -Seconds 6
$frames1 = 0
if (Test-Path -LiteralPath $log) {
    $m = Select-String -LiteralPath $log -Pattern 'present: frame=(\d+)' | Select-Object -Last 1
    if ($m) { $frames1 = [int]$m.Matches[0].Groups[1].Value }
}
$dumps1 = @(Get-ChildItem -LiteralPath $dumpDir -Filter '*.bmp' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)
$new = @($dumps1 | Where-Object { $dumps0 -notcontains $_ })
Write-Host ("after input : lastLoggedFrame={0} dumps={1} new={2}" -f $frames1, $dumps1.Count, ($new -join ','))
Write-Host ("alive={0} cpu={1}s" -f (-not $p.HasExited), [int]$p.TotalProcessorTime.TotalSeconds)

if (-not $KeepRunning -and -not $p.HasExited) { try { $p.Kill() } catch { } }
exit 0