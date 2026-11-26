<#
  click-test.ps1 - 用真实鼠标点击走「中间层输入注入」进标题菜单

  流程：启动游戏 → 等片头结束到标题 → 窗口置前 → 按游戏逻辑坐标点击
        → 截窗口图（PrintWindow）→ 输出日志里 input 相关行

  游戏逻辑坐标 (gx,gy) → 客户区像素 = (gx*scale, gy*scale)。
  标题「新遊戲」按钮中心约 (320,199)。

  用法：
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\click-test.ps1
    powershell ... -File tools\click-test.ps1 -ReadySec 120 -GX 320 -GY 199 -Shot out\shots\click-result.png
#>
[CmdletBinding()]
param(
    [string]$Exe = 'ShuiHu_org.exe',
    [int]   $ReadySec = 118,
    [int]   $GX = 320,
    [int]   $GY = 199,
    [string]$Shot = '',
    [switch]$KeepRunning
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$game = Join-Path $root 'out\game'
$log  = Join-Path $root 'bin\shim.log'
$ini  = Join-Path $root 'bin\shim.ini'
$dumpDir = Join-Path $root 'bin\dump'
if (-not $Shot) { $Shot = Join-Path $root 'out\shots\click-result.png' }

# 读 scale
$scale = 1
if (Test-Path -LiteralPath $ini) {
    $m = Select-String -LiteralPath $ini -Pattern '^\s*scale\s*=\s*(\d+)'
    if ($m) { $scale = [int]$m.Matches[0].Groups[1].Value }
}

$cs = @'
using System;
using System.Runtime.InteropServices;
using System.Drawing;
using System.Drawing.Imaging;
public static class CT {
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
    [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, UIntPtr e);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
    public struct POINT { public int X, Y; }
    public struct RECT { public int Left, Top, Right, Bottom; }

    public static string ClickClient(IntPtr h, int cx, int cy, int scale) {
        ShowWindow(h, 5); BringWindowToTop(h); SetForegroundWindow(h);
        POINT p = new POINT(); p.X = cx * scale; p.Y = cy * scale;
        ClientToScreen(h, ref p);
        SetCursorPos(p.X, p.Y);
        System.Threading.Thread.Sleep(200);
        mouse_event(0x0002, 0, 0, 0, UIntPtr.Zero);
        System.Threading.Thread.Sleep(120);
        mouse_event(0x0004, 0, 0, 0, UIntPtr.Zero);
        return "screen=(" + p.X + "," + p.Y + ")";
    }

    public static string Grab(IntPtr h, string path) {
        RECT r; GetClientRect(h, out r);
        int w = r.Right - r.Left, hgt = r.Bottom - r.Top;
        if (w <= 0 || hgt <= 0) return "bad rect";
        using (var bmp = new Bitmap(w, hgt, PixelFormat.Format32bppArgb)) {
            using (var g = Graphics.FromImage(bmp)) {
                IntPtr hdc = g.GetHdc();
                bool ok = PrintWindow(h, hdc, 2);
                g.ReleaseHdc(hdc);
                if (!ok) return "PrintWindow false";
            }
            bmp.Save(path, ImageFormat.Png);
            return w + "x" + hgt;
        }
    }
}
'@
if (-not ('CT' -as [type])) { Add-Type -TypeDefinition $cs -ReferencedAssemblies System.Drawing -Language CSharp }

Get-Process -Name 'ShuiHu*','_inmmserv' -ErrorAction SilentlyContinue | ForEach-Object { try { $_.Kill() } catch { } }
Start-Sleep -Milliseconds 400
if (Test-Path -LiteralPath $log) { Remove-Item -LiteralPath $log -Force }
if (Test-Path -LiteralPath $dumpDir) { Remove-Item -LiteralPath $dumpDir -Recurse -Force }

$exe = Join-Path $game $Exe
$psi = New-Object Diagnostics.ProcessStartInfo
$psi.FileName = $exe; $psi.WorkingDirectory = $game; $psi.UseShellExecute = $false
$t0 = Get-Date
$p = [Diagnostics.Process]::Start($psi)
Write-Host ("start {0} pid={1} scale={2}; wait {3}s ..." -f $Exe, $p.Id, $scale, $ReadySec)

$deadline = (Get-Date).AddSeconds($ReadySec + 30)
$hwnd = [IntPtr]::Zero
while ((Get-Date) -lt $deadline -and $hwnd -eq [IntPtr]::Zero) {
    Start-Sleep -Milliseconds 250
    if ($p.HasExited) { break }
    $q = Get-Process -Id $p.Id -ErrorAction SilentlyContinue
    if ($q) { $q.Refresh(); if ($q.MainWindowHandle -ne 0) { $hwnd = $q.MainWindowHandle } }
}
if ($hwnd -eq [IntPtr]::Zero) { Write-Host 'no window'; exit 2 }

while (((Get-Date) - $t0).TotalSeconds -lt $ReadySec -and -not $p.HasExited) { Start-Sleep -Milliseconds 200 }
if ($p.HasExited) { Write-Host 'exited before click'; exit 3 }

Write-Host ("window=0x{0:X}; click game({1},{2})" -f [int64]$hwnd, $GX, $GY)
$where = [CT]::ClickClient($hwnd, $GX, $GY, $scale)
Write-Host ("clicked at {0}" -f $where)
Start-Sleep -Seconds 3

$shot = [CT]::Grab($hwnd, $Shot)
Write-Host ("shot: {0} -> {1}" -f $Shot, $shot)

Write-Host '--- shim.log input lines ---'
if (Test-Path -LiteralPath $log) {
    Get-Content -LiteralPath $log -Encoding Default | Select-String -Pattern 'input:' | ForEach-Object { Write-Host $_.Line }
}
Write-Host ("alive={0}" -f (-not $p.HasExited))
if (-not $KeepRunning -and -not $p.HasExited) { try { $p.Kill() } catch { } }
exit 0