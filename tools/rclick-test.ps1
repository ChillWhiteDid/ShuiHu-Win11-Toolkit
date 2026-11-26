<#
  rclick-test.ps1 - 验证「右键单击一次 = 一次动作」

  背景：游戏内部自己处理右键（转成 0xF10D）。若中间层再注入一条，
        动作菜单「开→关」会变成「开→关→开」，表现为关不掉。
        本脚本在 rclick_inject=0（默认）下进入关卡，右键 1/2/3 次并各截一张图。

  要求：bin\shim.ini 里 skip_intro=1（片头约 3s 跳完，约 20s 到标题）、mouse_inject=0、rclick_inject=0。

  用法：powershell -NoProfile -ExecutionPolicy Bypass -File tools\rclick-test.ps1
#>
[CmdletBinding()]
param(
    [string]$Exe = 'ShuiHu_org.exe',
    [string]$OutDir = '',
    [int]   $AdvanceClicks = 10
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
public static class RC {
    [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr ctx);
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
    public struct RECT { public int Left, Top, Right, Bottom; }
    static void Dpi() { SetThreadDpiAwarenessContext((IntPtr)(-4)); }
    static IntPtr LP(IntPtr h, int gx, int gy) {
        RECT r; GetClientRect(h, out r);
        int x = gx * r.Right / 640, y = gy * r.Bottom / 480;
        return (IntPtr)((y << 16) | (x & 0xFFFF));
    }
    public static string Click(IntPtr h, int gx, int gy) {
        Dpi();
        IntPtr lp = LP(h, gx, gy);
        PostMessageW(h, 0x0200, IntPtr.Zero, lp); System.Threading.Thread.Sleep(80);
        PostMessageW(h, 0x0201, (IntPtr)1, lp);   System.Threading.Thread.Sleep(60);
        PostMessageW(h, 0x0202, IntPtr.Zero, lp);
        return "L(" + gx + "," + gy + ")";
    }
    public static string Click2(IntPtr h, int gx, int gy) {
        Click(h, gx, gy); System.Threading.Thread.Sleep(350); Click(h, gx, gy);
        return "L2(" + gx + "," + gy + ")";
    }
    public static string RClick(IntPtr h, int gx, int gy) {
        Dpi();
        IntPtr lp = LP(h, gx, gy);
        PostMessageW(h, 0x0200, IntPtr.Zero, lp); System.Threading.Thread.Sleep(70);
        PostMessageW(h, 0x0204, (IntPtr)2, lp);   System.Threading.Thread.Sleep(50);
        PostMessageW(h, 0x0205, IntPtr.Zero, lp);
        return "R(" + gx + "," + gy + ")";
    }
    public static void Type(IntPtr h, string s) {
        foreach (char c in s) { PostMessageW(h, 0x0102, (IntPtr)c, (IntPtr)1); System.Threading.Thread.Sleep(60); }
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
if (-not ('RC' -as [type])) { Add-Type -TypeDefinition $cs -ReferencedAssemblies System.Drawing -Language CSharp }

Get-Process -Name 'ShuiHu*','_inmmserv' -ErrorAction SilentlyContinue | ForEach-Object { try { $_.Kill() } catch { } }
Start-Sleep -Milliseconds 400
if (Test-Path -LiteralPath $log) { Remove-Item -LiteralPath $log -Force }

$exe = Join-Path $game $Exe
$psi = New-Object Diagnostics.ProcessStartInfo
$psi.FileName = $exe; $psi.WorkingDirectory = $game; $psi.UseShellExecute = $false
$p = [Diagnostics.Process]::Start($psi)
Write-Host ("start pid={0}" -f $p.Id)

# 1) 等窗口
$hwnd = [IntPtr]::Zero
for ($i = 0; $i -lt 60 -and $hwnd -eq [IntPtr]::Zero; $i++) {
    Start-Sleep -Milliseconds 250
    if ($p.HasExited) { break }
    $q = Get-Process -Id $p.Id -ErrorAction SilentlyContinue
    if ($q) { $q.Refresh(); if ($q.MainWindowHandle -ne 0) { $hwnd = $q.MainWindowHandle } }
}
if ($hwnd -eq [IntPtr]::Zero) { Write-Host 'no window'; exit 2 }

# 2) 等片头结束 + 资源加载（skip_intro=1 时 AVI 很快被打断）
$sw = [Diagnostics.Stopwatch]::StartNew()
$aviDone = $false
while ($sw.Elapsed.TotalSeconds -lt 200) {
    if ($p.HasExited) { Write-Host 'exited during intro'; exit 3 }
    if (Test-Path -LiteralPath $log) {
        $lg = Get-Content -LiteralPath $log -Encoding Default -Raw
        $iA = $lg.IndexOf('avi_active=1'); $iB = -1
        if ($iA -ge 0) { $iB = $lg.IndexOf('avi_active=0', $iA) }
        if ($iA -ge 0 -and $iB -gt $iA) { $aviDone = $true; break }
    }
    Start-Sleep -Milliseconds 300
}
if (-not $aviDone) { Write-Host 'avi end not detected'; }
Start-Sleep -Seconds 13   # 11 个资源加载
Write-Host ("title shot: " + [RC]::Grab($hwnd, (Join-Path $OutDir 'rc-0-title.png')))

# 3) 进游戏：新遊戲 → 输名 → 確定
Write-Host ('新遊戲: ' + [RC]::Click2($hwnd, 320, 220)); Start-Sleep -Milliseconds 1200
[RC]::Type($hwnd, 'AB'); Start-Sleep -Milliseconds 600
Write-Host ('確定: ' + [RC]::Click2($hwnd, 382, 473)); Start-Sleep -Seconds 4

# 4) 连点推进旁白/对白
for ($k = 1; $k -le $AdvanceClicks; $k++) {
    [void][RC]::Click($hwnd, 320, 240)
    Start-Sleep -Milliseconds 900
    if ($k % 4 -eq 0) { Write-Host ("  advance {0}: {1}" -f $k, [RC]::Grab($hwnd, (Join-Path $OutDir ("rc-1-adv{0}.png" -f $k)))) }
}
Start-Sleep -Milliseconds 600
Write-Host ("战斗前: " + [RC]::Grab($hwnd, (Join-Path $OutDir 'rc-2-before.png')))

# 5) 右键 1/2/3 次，各截一张
Write-Host ('右键#1: ' + [RC]::RClick($hwnd, 320, 240)); Start-Sleep -Milliseconds 900
Write-Host ("  -> " + [RC]::Grab($hwnd, (Join-Path $OutDir 'rc-3-rmb1.png')))
Write-Host ('右键#2: ' + [RC]::RClick($hwnd, 320, 240)); Start-Sleep -Milliseconds 900
Write-Host ("  -> " + [RC]::Grab($hwnd, (Join-Path $OutDir 'rc-4-rmb2.png')))
Write-Host ('右键#3: ' + [RC]::RClick($hwnd, 320, 240)); Start-Sleep -Milliseconds 900
Write-Host ("  -> " + [RC]::Grab($hwnd, (Join-Path $OutDir 'rc-5-rmb3.png')))

Write-Host '--- shim.log（右键与注入）---'
if (Test-Path -LiteralPath $log) {
    Get-Content -LiteralPath $log -Encoding Default | Select-String -Pattern 'rclick|input: click|avi_active|SetDisplayMode' | ForEach-Object { Write-Host $_.Line }
}
Write-Host ("alive={0}" -f (-not $p.HasExited))
if (-not $p.HasExited) { try { $p.Kill() } catch { } }
exit 0