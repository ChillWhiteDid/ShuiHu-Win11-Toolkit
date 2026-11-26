<#
  menu-click-test.ps1 - 标题「取回進度」+ 存档选单点击观察（诊断"一次点击触发两次"）

  流程：启动 → 等片头到标题 → 点「取回進度」→ 截图 → 点一个存档位 → 截图 → 打印 input 日志

  用法：powershell -NoProfile -ExecutionPolicy Bypass -File tools\menu-click-test.ps1
#>
[CmdletBinding()]
param(
    [string]$Exe = 'ShuiHu_org.exe',
    [int]   $ReadySec = 120,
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
public static class MC {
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
    System.Threading.Thread.Sleep(90);
    PostMessageW(h, 0x0201, (IntPtr)1, lp);
    System.Threading.Thread.Sleep(70);
    PostMessageW(h, 0x0202, IntPtr.Zero, lp);
    return "game(" + gx + "," + gy + ") -> client(" + x + "," + y + ")";
  }
  public static string Grab(IntPtr h, string path) {
    SetThreadDpiAwarenessContext((IntPtr)(-4));
    RECT c; GetClientRect(h, out c);
    int w = c.Right - c.Left, hh = c.Bottom - c.Top;
    using (var bmp = new Bitmap(w, hh, PixelFormat.Format32bppArgb)) {
      using (var g = Graphics.FromImage(bmp)) { IntPtr hdc = g.GetHdc(); bool ok = PrintWindow(h, hdc, 2); g.ReleaseHdc(hdc); if(!ok) return "PrintWindow false"; }
      bmp.Save(path, ImageFormat.Png);
    }
    return w + "x" + hh;
  }
}
'@
if (-not ('MC' -as [type])) { Add-Type -TypeDefinition $cs -ReferencedAssemblies System.Drawing -Language CSharp }

Get-Process -Name 'ShuiHu*','_inmmserv' -ErrorAction SilentlyContinue | ForEach-Object { try { $_.Kill() } catch { } }
Start-Sleep -Milliseconds 400
if (Test-Path -LiteralPath $log) { Remove-Item -LiteralPath $log -Force }

$exe = Join-Path $game $Exe
$psi = New-Object Diagnostics.ProcessStartInfo
$psi.FileName = $exe; $psi.WorkingDirectory = $game; $psi.UseShellExecute = $false
$p = [Diagnostics.Process]::Start($psi)
Write-Host ("start pid={0}; wait {1}s" -f $p.Id, $ReadySec)
Start-Sleep -Seconds $ReadySec
$p.Refresh(); $h = $p.MainWindowHandle
if ($h -eq [IntPtr]::Zero) { Write-Host 'no window'; exit 2 }
Write-Host ("window=0x{0:X} alive={1}" -f [int64]$h, (-not $p.HasExited))

Write-Host ('A) 点「取回進度」: ' + [MC]::Click($h, 320, 263))
Start-Sleep -Milliseconds 1500
Write-Host ('   shot A: ' + [MC]::Grab($h, (Join-Path $OutDir 'menu-load-A.png')))

Write-Host ('B) 点第一个存档位 (320,240): ' + [MC]::Click($h, 320, 240))
Start-Sleep -Milliseconds 1500
Write-Host ('   shot B: ' + [MC]::Grab($h, (Join-Path $OutDir 'menu-load-B.png')))

Write-Host '--- input 日志 ---'
if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log -Encoding Default | Select-String -Pattern 'input: click|inmm:' | ForEach-Object { Write-Host $_.Line } }
if (-not $p.HasExited) { try { $p.Kill() } catch { } }
exit 0