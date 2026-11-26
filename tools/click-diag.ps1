<#
  click-diag.ps1 - 快速诊断「一次点击被当成两次」

  前提：bin\shim.ini 里 skip_intro=1（片头 ~3 秒跳过，约 20 秒到标题）。

  流程：启动 → 等标题 → 用窗口消息注入 1 次点击「取回進度」→ 截图
        → 再注入 1 次点击（存档列表第 1 项附近）→ 截图
        → 再注入 1 次点击 → 截图，并打印 shim.log 里的点击注入记录。
#>
[CmdletBinding()]
param(
    [string]$Exe = 'ShuiHu_org.exe',
    [int]   $ReadySec = 22,
    [string]$OutDir = ''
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
public static class CD {
  [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr ctx);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
  [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
  public struct RECT { public int Left, Top, Right, Bottom; }
  public static string Click(IntPtr h, int gx, int gy) {
    SetThreadDpiAwarenessContext((IntPtr)(-4));
    RECT r; GetClientRect(h, out r);
    int x = gx * r.Right / 640, y = gy * r.Bottom / 480;
    IntPtr lp = (IntPtr)((y << 16) | (x & 0xFFFF));
    PostMessageW(h, 0x0200, IntPtr.Zero, lp);
    System.Threading.Thread.Sleep(80);
    PostMessageW(h, 0x0201, (IntPtr)1, lp);
    System.Threading.Thread.Sleep(60);
    PostMessageW(h, 0x0202, IntPtr.Zero, lp);
    return "game(" + gx + "," + gy + ") -> client(" + x + "," + y + ")";
  }
  public static string Grab(IntPtr h, string path) {
    SetThreadDpiAwarenessContext((IntPtr)(-4));
    RECT c; GetClientRect(h, out c);
    int w = c.Right - c.Left, hh = c.Bottom - c.Top;
    using (var bmp = new Bitmap(w, hh, PixelFormat.Format32bppArgb)) {
      using (var g = Graphics.FromImage(bmp)) { IntPtr hdc = g.GetHdc(); bool ok = PrintWindow(h, hdc, 2); g.ReleaseHdc(hdc); if(!ok) return "fail"; }
      bmp.Save(path, ImageFormat.Png);
    }
    return w + "x" + hh;
  }
}
'@
if (-not ('CD' -as [type])) { Add-Type -TypeDefinition $cs -ReferencedAssemblies System.Drawing -Language CSharp }

Get-Process -Name 'ShuiHu*','_inmmserv' -ErrorAction SilentlyContinue | ForEach-Object { try { $_.Kill() } catch { } }
Start-Sleep -Milliseconds 400
if (Test-Path -LiteralPath $log) { Remove-Item -LiteralPath $log -Force }

$exe = Join-Path $game $Exe
$psi = New-Object Diagnostics.ProcessStartInfo
$psi.FileName = $exe; $psi.WorkingDirectory = $game; $psi.UseShellExecute = $false
$p = [Diagnostics.Process]::Start($psi)
Write-Host ("start pid={0}; wait {1}s (skip_intro should give title)" -f $p.Id, $ReadySec)
Start-Sleep -Seconds $ReadySec
$p.Refresh(); $h = $p.MainWindowHandle
if ($h -eq [IntPtr]::Zero) { Write-Host 'no window'; exit 2 }
Write-Host ("window=0x{0:X}" -f [int64]$h)
Write-Host ('t0 shot: ' + [CD]::Grab($h, (Join-Path $OutDir 'cd-0-title.png')))

Write-Host ('#1 点「取回進度」(game 320,263): ' + [CD]::Click($h, 320, 263))
Start-Sleep -Milliseconds 900
Write-Host ('   shot: ' + [CD]::Grab($h, (Join-Path $OutDir 'cd-1-loadwnd.png')))

Write-Host ('#2 存档列表点一下 (game 320,200): ' + [CD]::Click($h, 320, 200))
Start-Sleep -Milliseconds 900
Write-Host ('   shot: ' + [CD]::Grab($h, (Join-Path $OutDir 'cd-2-after1click.png')))

Write-Host ('#3 再点同一点 (game 320,200): ' + [CD]::Click($h, 320, 200))
Start-Sleep -Milliseconds 900
Write-Host ('   shot: ' + [CD]::Grab($h, (Join-Path $OutDir 'cd-3-after2click.png')))

Write-Host '--- shim.log 点击注入 ---'
if (Test-Path -LiteralPath $log) {
    Get-Content -LiteralPath $log -Encoding Default | Select-String -Pattern 'input: click|SetDisplayMode|avi:' | ForEach-Object { Write-Host $_.Line }
}
if (-not $p.HasExited) { try { $p.Kill() } catch { } }
exit 0