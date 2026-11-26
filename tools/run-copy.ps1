<#
  run-copy.ps1 - 在副本上启动原版 ShuiHu.exe，抓取它弹出的第一个对话框文本。

  为什么要有这个脚本：
    * 原版基准（ShuiHu_ORI，CD 原盘）不允许被运行污染（game.ini / Save\ 会被写）。
    * 所有运行只在 out\game\ 副本里进行，工作目录也设为副本。
    * 本脚本只读窗口文本（WM_GETTEXT），不做屏幕截图（截图在 DWM 下可能挂死，见项目记忆）。

  用法：
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\run-copy.ps1
    powershell ... -File tools\run-copy.ps1 -WaitSec 15 -OutFile out\tmp\run-copy.txt

  退出码：0 = 已抓到窗口并归档；2 = 进程没起来；3 = 起来了但没有任何窗口；4 = 脚本内部异常
#>
[CmdletBinding()]
param(
    [string]$Exe     = 'ShuiHu.exe',
    [int]   $WaitSec = 12,
    [string]$OutFile = ''
)

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$game = Join-Path $root 'out\game'
$exe  = Join-Path $game $Exe
if ([string]::IsNullOrEmpty($OutFile)) { $OutFile = Join-Path $root 'out\tmp\run-copy.txt' }
$null = New-Item -ItemType Directory -Force -Path (Split-Path -Parent $OutFile)

if (-not (Test-Path -LiteralPath $exe)) { Write-Host "MISSING: $exe"; exit 2 }

$cs = @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public static class WinProbe
{
    public delegate bool EnumProc(IntPtr h, IntPtr l);

    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr p, EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassNameW(IntPtr h, StringBuilder sb, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, StringBuilder sb, int n);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern int GetSystemMetrics(int i);

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }

    public static string Cls(IntPtr h) { var sb = new StringBuilder(256); GetClassNameW(h, sb, 256); return sb.ToString(); }
    public static string Txt(IntPtr h) { var sb = new StringBuilder(2048); GetWindowTextW(h, sb, 2048); return sb.ToString(); }
    public static string Screen() { return GetSystemMetrics(0).ToString() + "x" + GetSystemMetrics(1).ToString(); }

    public static string[] Dump(uint pid)
    {
        var list = new List<string>();
        EnumWindows(delegate(IntPtr h, IntPtr l)
        {
            uint p; GetWindowThreadProcessId(h, out p);
            if (p != pid) return true;
            RECT r; GetWindowRect(h, out r);
            list.Add(string.Format("TOP   hwnd=0x{0:X8} class='{1}' vis={2} rect=({3},{4})-({5},{6}) text='{7}'",
                h.ToInt64(), Cls(h), IsWindowVisible(h), r.Left, r.Top, r.Right, r.Bottom, Txt(h)));
            EnumChildWindows(h, delegate(IntPtr c, IntPtr l2)
            {
                list.Add(string.Format("  CHILD hwnd=0x{0:X8} class='{1}' vis={2} text='{3}'",
                    c.ToInt64(), Cls(c), IsWindowVisible(c), Txt(c)));
                return true;
            }, IntPtr.Zero);
            return true;
        }, IntPtr.Zero);
        return list.ToArray();
    }

    public static bool HasDialog(uint pid)
    {
        bool found = false;
        EnumWindows(delegate(IntPtr h, IntPtr l)
        {
            uint p; GetWindowThreadProcessId(h, out p);
            if (p == pid && IsWindowVisible(h) && Cls(h) == "#32770") { found = true; return false; }
            return true;
        }, IntPtr.Zero);
        return found;
    }

    public static int CloseAll(uint pid)
    {
        int n = 0;
        EnumWindows(delegate(IntPtr h, IntPtr l)
        {
            uint p; GetWindowThreadProcessId(h, out p);
            if (p == pid) { PostMessageW(h, 0x0010, IntPtr.Zero, IntPtr.Zero); n++; }
            return true;
        }, IntPtr.Zero);
        return n;
    }
}
'@

if (-not ('WinProbe' -as [type])) { Add-Type -TypeDefinition $cs -Language CSharp }

$iniPath = Join-Path $game 'game.ini'
$iniHashBefore = if (Test-Path -LiteralPath $iniPath) { (Get-FileHash -LiteralPath $iniPath -Algorithm SHA256).Hash } else { '(none)' }
$screenBefore = [WinProbe]::Screen()

Write-Host ("start   : {0}" -f $exe)
Write-Host ("workdir : {0}" -f $game)
Write-Host ("screen  : {0}" -f $screenBefore)

$p = Start-Process -FilePath $exe -WorkingDirectory $game -PassThru
if (-not $p) { Write-Host 'FAILED to start'; exit 2 }
$pid_ = $p.Id
Write-Host ("pid     : {0}" -f $pid_)

$deadline = (Get-Date).AddSeconds($WaitSec)
$lines = @()
$sawDialog = $false
while ((Get-Date) -lt $deadline) {
    Start-Sleep -Milliseconds 400
    if ($p.HasExited) { break }
    $lines = [WinProbe]::Dump([uint32]$pid_)
    if ([WinProbe]::HasDialog([uint32]$pid_)) { $sawDialog = $true; Start-Sleep -Milliseconds 600; $lines = [WinProbe]::Dump([uint32]$pid_); break }
    if ($lines.Count -gt 0) {
        # 有窗口但没有 #32770：再等一轮抓文本
        Start-Sleep -Milliseconds 400
        $lines = [WinProbe]::Dump([uint32]$pid_)
        if ($lines.Count -gt 0) { break }
    }
}

$exited = $p.HasExited
$exitCode = if ($exited) { $p.ExitCode } else { $null }
$screenAfter = [WinProbe]::Screen()
$iniHashAfter = if (Test-Path -LiteralPath $iniPath) { (Get-FileHash -LiteralPath $iniPath -Algorithm SHA256).Hash } else { '(none)' }

$closed = 0
if (-not $exited) {
    $closed = [WinProbe]::CloseAll([uint32]$pid_)
    if (-not $p.WaitForExit(3000)) { try { $p.Kill() } catch { } ; Start-Sleep -Milliseconds 500 }
}

$report = New-Object System.Collections.Generic.List[string]
$report.Add('# run-copy.txt - run-copy.ps1 抓取记录')
$report.Add(('exe            : {0}' -f $exe))
$report.Add(('workdir        : {0}' -f $game))
$report.Add(('pid            : {0}' -f $pid_))
$report.Add(('screen before  : {0}' -f $screenBefore))
$report.Add(('screen after   : {0}' -f $screenAfter))
$report.Add(('game.ini before: {0}' -f $iniHashBefore))
$report.Add(('game.ini after : {0}' -f $iniHashAfter))
$report.Add(('saw #32770     : {0}' -f $sawDialog))
$report.Add(('exited         : {0}  exitcode={1}' -f $exited, $exitCode))
$report.Add(('WM_CLOSE sent  : {0}' -f $closed))
$report.Add('')
$report.Add('## windows')
if ($lines.Count -eq 0) { $report.Add('(no window found)') } else { foreach ($l in $lines) { $report.Add($l) } }

[IO.File]::WriteAllLines($OutFile, $report, (New-Object System.Text.UTF8Encoding $true))
$lines | ForEach-Object { Write-Host $_ }
Write-Host ''
Write-Host ("saved -> {0}" -f $OutFile)

if ($lines.Count -eq 0) { exit 3 }
exit 0