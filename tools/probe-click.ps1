<#
  probe-click.ps1 - 弄清「合成的左键点击为什么有时不生效」

  在自然片头结束后（约 124s 到标题），依次尝试三种点击方式，各截一张图：
    A) 只 PostMessage（WM_MOUSEMOVE + WM_LBUTTONDOWN/UP）
    B) 先把真实光标 SetCursorPos 到按钮屏幕坐标，再 PostMessage
    C) 真实光标移动 + mouse_event 真实按键

  用法：powershell -NoProfile -ExecutionPolicy Bypass -File tools\probe-click.ps1
#>
[CmdletBinding()]
param(
    [string]$Exe = 'ShuiHu_org.exe',
    [string]$OutDir = '',
    [int]   $TitleWaitSec = 0
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$game = Join-Path $root 'out\game'
$log  = Join-Path $root 'bin\shim.log'
if (-not $OutDir) { $OutDir = Join-Path $root 'out\shots' }

$cs = @'
using System;
using System.Runtime.InteropServices;
using System.Drawing;
using System.Drawing.Imaging;
public static class PB {
    [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr ctx);
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, UIntPtr e);
    public struct RECT { public int Left, Top, Right, Bottom; }
    public struct POINT { public int X, Y; }
    static void Dpi() { SetThreadDpiAwarenessContext((IntPtr)(-4)); }
    public static string ClientPoint(IntPtr h, int gx, int gy) {
        Dpi();
        RECT r; GetClientRect(h, out r);
        int cx = gx * r.Right / 640, cy = gy * r.Bottom / 480;
        POINT p; p.X = cx; p.Y = cy;
        ClientToScreen(h, ref p);
        return p.X + "," + p.Y;
    }
    static IntPtr Lp(IntPtr h, int gx, int gy) {
        RECT r; GetClientRect(h, out r);
        int x = gx * r.Right / 640, y = gy * r.Bottom / 480;
        return (IntPtr)((y << 16) | (x & 0xFFFF));
    }
    public static string PostClick(IntPtr h, int gx, int gy) {
        IntPtr lp = Lp(h, gx, gy);
        PostMessageW(h, 0x0200, IntPtr.Zero, lp); System.Threading.Thread.Sleep(100);
        PostMessageW(h, 0x0201, (IntPtr)1, lp);   System.Threading.Thread.Sleep(80);
        PostMessageW(h, 0x0202, IntPtr.Zero, lp);
        return "post(" + gx + "," + gy + ")";
    }
    public static string MoveRealTo(IntPtr h, int gx, int gy) {
        RECT r; GetClientRect(h, out r);
        int cx = gx * r.Right / 640, cy = gy * r.Bottom / 480;
        POINT p; p.X = cx; p.Y = cy; ClientToScreen(h, ref p);
        SetCursorPos(p.X, p.Y);
        return "setcursor(" + p.X + "," + p.Y + ")";
    }
    public static string RealClick(IntPtr h, int gx, int gy) {
        MoveRealTo(h, gx, gy);
        System.Threading.Thread.Sleep(150);
        mouse_event(0x0002, 0, 0, 0, UIntPtr.Zero);
        System.Threading.Thread.Sleep(80);
        mouse_event(0x0004, 0, 0, 0, UIntPtr.Zero);
        return "realclick(" + gx + "," + gy + ")";
    }
    public static string Grab(IntPtr h, string path) {
        Dpi();
        RECT r; GetClientRect(h, out r);
        int w = r.Right - r.Left, hgt = r.Bottom - r.Top;
        using (var bmp = new Bitmap(w, hgt, PixelFormat.Format32bppArgb)) {
            using (var g = Graphics.FromImage(bmp)) {
                IntPtr hdc = g.GetHdc();
                if (!PrintWindow(h, hdc, 2)) { g.ReleaseHdc(hdc); return "PrintWindow false"; }
                g.ReleaseHdc(hdc);
            }
            bmp.Save(path, ImageFormat.Png);
        }
        return w + "x" + hgt;
    }
}
'@
if (-not ('PB' -as [type])) { Add-Type -TypeDefinition $cs -ReferencedAssemblies System.Drawing -Language CSharp }

Get-Process -Name 'ShuiHu*','_inmmserv' -ErrorAction SilentlyContinue | ForEach-Object { try { $_.Kill() } catch { } }
Start-Sleep -Milliseconds 400
if (Test-Path -LiteralPath $log) { Remove-Item -LiteralPath $log -Force }

$exe = Join-Path $game $Exe
$psi = New-Object Diagnostics.ProcessStartInfo
$psi.FileName = $exe; $psi.WorkingDirectory = $game; $psi.UseShellExecute = $false
$p = [Diagnostics.Process]::Start($psi)
Write-Host ("start pid={0}" -f $p.Id)

$hwnd = [IntPtr]::Zero
for ($i = 0; $i -lt 60 -and $hwnd -eq [IntPtr]::Zero; $i++) {
    Start-Sleep -Milliseconds 250
    if ($p.HasExited) { break }
    $q = Get-Process -Id $p.Id -ErrorAction SilentlyContinue
    if ($q) { $q.Refresh(); if ($q.MainWindowHandle -ne 0) { $hwnd = $q.MainWindowHandle } }
}
if ($hwnd -eq [IntPtr]::Zero) { Write-Host 'no window'; exit 2 }

# 等 AVI 自然结束（avi_active 1→0）
$sw = [Diagnostics.Stopwatch]::StartNew()
while ($sw.Elapsed.TotalSeconds -lt 200) {
    if ($p.HasExited) { Write-Host 'exited during intro'; exit 3 }
    if (Test-Path -LiteralPath $log) {
        $lg = Get-Content -LiteralPath $log -Encoding Default -Raw
        $iA = $lg.IndexOf('avi_active=1'); $iB = -1
        if ($iA -ge 0) { $iB = $lg.IndexOf('avi_active=0', $iA) }
        if ($iA -ge 0 -and $iB -gt $iA) { break }
    }
    Start-Sleep -Milliseconds 300
}
Write-Host ("AVI 结束，用时 {0:N1}s；等资源加载 13s" -f $sw.Elapsed.TotalSeconds)
Start-Sleep -Seconds 13
Write-Host ("A) 标题基线: " + [PB]::Grab($hwnd, (Join-Path $OutDir 'pc-0-title.png')))

Write-Host "新遊戲按钮屏幕坐标: " + [PB]::ClientPoint($hwnd, 320, 220)
Write-Host ('B) 只 PostMessage: ' + [PB]::PostClick($hwnd, 320, 220))
Start-Sleep -Milliseconds 1200
Write-Host ("   -> " + [PB]::Grab($hwnd, (Join-Path $OutDir 'pc-1-post.png')))

Write-Host ('C) 真实光标+PostMessage: ' + [PB]::MoveRealTo($hwnd, 320, 220))
Start-Sleep -Milliseconds 400
[void][PB]::PostClick($hwnd, 320, 220)
Start-Sleep -Milliseconds 1200
Write-Host ("   -> " + [PB]::Grab($hwnd, (Join-Path $OutDir 'pc-2-realpos-post.png')))

Write-Host ('D) 真实 mouse_event: ' + [PB]::RealClick($hwnd, 320, 220))
Start-Sleep -Milliseconds 1500
Write-Host ("   -> " + [PB]::Grab($hwnd, (Join-Path $OutDir 'pc-3-realclick.png')))

Write-Host '--- shim.log ---'
if (Test-Path -LiteralPath $log) {
    Get-Content -LiteralPath $log -Encoding Default | Select-String -Pattern 'rclick|input: click|avi_active|window: border window ready' | ForEach-Object { Write-Host $_.Line }
}
Write-Host ("alive={0}" -f (-not $p.HasExited))
if (-not $p.HasExited) { try { $p.Kill() } catch { } }
exit 0