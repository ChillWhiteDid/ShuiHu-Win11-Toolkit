<#
.SYNOPSIS
    editor-golden.ps1 —— 编辑器 golden 对拍（P1 验收判据）

.DESCRIPTION
    方案 §8.1：冻结的旧 CLI 是参照实现；新 CLI 对同一输入、同一操作序列必须产出**同一 SHA-256**。
    本脚本把「同一份游戏数据的副本」分别交给旧 CLI 与新 CLI，跑完全相同的操作序列，
    逐步骤比较目标文件 SHA-256、退出码、备份是否生成；只读命令额外比较关键数字。

    严格判据（失败即 FAIL）：
      · 每步操作后目标文件 SHA-256 相等
      · 每步退出码相等
      · 干跑（不加 -y）后文件不变，且两侧都不变
      · 非法操作被拒绝后文件不变，且退出码相等

    宽松判据（只报告，不判失败）：
      · 只读命令（-verify/-list/-m/-goods/-map/-act）输出的关键数字（大小/金钱/锚点/记录数）

.PARAMETER OldCli
    旧 CLI 路径。默认 <repo>\tools\frozen-cli\shuihu-edit-CLI.exe（冻结副本，只读使用；
    未归档检出回退 <repo>\..\shuihu-edit\bin\shuihu-edit-CLI.exe）。

.PARAMETER NewCli
    新 CLI 路径。默认 <repo>\editor\src\ShuiHuEdit.Cli\bin\Release\net48\ShuiHuEdit.Cli.exe。

.PARAMETER GameDir
    游戏数据目录（提供 Data\GOODS.DAB、Data\HUMAN.HUM、Map\*.MAP/*.ACT）。默认 <repo>\out\game。

.PARAMETER Filter
    只跑名字包含该子串的用例（调试用）。

.PARAMETER KeepWork
    保留 out\tmp\golden 工作区（默认跑完删除）。

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\editor-golden.ps1
#>
[CmdletBinding()]
param(
    [string]$OldCli = '',
    [string]$NewCli = '',
    [string]$GameDir = '',
    [string]$Filter = '',
    [switch]$KeepWork
)

$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------- 路径解析
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$repo = Split-Path -Parent $scriptDir
if ([string]::IsNullOrEmpty($OldCli)) {
    # 旧 CLI 为 shuihu-edit 的冻结产物（2026-11-28 P0）；优先用仓库内 tools\frozen-cli\，
    # 未归档的检出（旧仓库仍在同级目录）回退 ..\shuihu-edit\bin\。
    $frozenCli = Join-Path $repo 'tools\frozen-cli\shuihu-edit-CLI.exe'
    $legacyCli = Join-Path (Split-Path -Parent $repo) 'shuihu-edit\bin\shuihu-edit-CLI.exe'
    $OldCli = if (Test-Path -LiteralPath $frozenCli) { $frozenCli } else { $legacyCli }
}
if ([string]::IsNullOrEmpty($NewCli)) {
    $NewCli = Join-Path $repo 'editor\src\ShuiHuEdit.Cli\bin\Release\net48\ShuiHuEdit.Cli.exe'
}
if ([string]::IsNullOrEmpty($GameDir)) { $GameDir = Join-Path $repo 'out\game' }

$evidenceDir = Join-Path $repo 'doc\reverse\evidence'
$workRoot    = Join-Path $repo 'out\tmp\golden'

function Fail([string]$message) {
    Write-Host "[FAIL] $message" -ForegroundColor Red
    exit 1
}

if (-not (Test-Path -LiteralPath $OldCli)) { Fail "旧 CLI 不存在：$OldCli" }
if (-not (Test-Path -LiteralPath $NewCli)) { Fail "新 CLI 不存在：$NewCli（先跑 build\build-editor.bat）" }
if (-not (Test-Path -LiteralPath (Join-Path $GameDir 'Data\GOODS.DAB'))) { Fail "游戏数据不存在：$GameDir\Data\GOODS.DAB" }

Write-Host "editor-golden"
Write-Host "  old = $OldCli"
Write-Host "  new = $NewCli"
Write-Host "  game= $GameDir"

# ---------------------------------------------------------------- 工具函数
function Get-Sha([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) { return '<missing>' }
    return (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
}

function New-Base([string]$dir) {
    if (Test-Path -LiteralPath $dir) { Remove-Item -LiteralPath $dir -Recurse -Force }
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $dir 'Data') -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $dir 'Map')  -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $dir 'Save') -Force | Out-Null

    Copy-Item -LiteralPath (Join-Path $GameDir 'Data\GOODS.DAB') (Join-Path $dir 'Data\GOODS.DAB') -Force
    Copy-Item -LiteralPath (Join-Path $GameDir 'Data\HUMAN.HUM') (Join-Path $dir 'Data\HUMAN.HUM') -Force

    # 地图样本：优先常用的几张；缺了就跳过（用例内部判断）
    foreach ($m in @('N03', 'N01', 'N-ADD01', 'N-ADD02', 'ACT10-1', 'TRAIN1')) {
        foreach ($ext in @('.MAP', '.ACT')) {
            $src = Join-Path $GameDir ('Map\' + $m + $ext)
            if (Test-Path -LiteralPath $src) {
                Copy-Item -LiteralPath $src (Join-Path $dir ('Map\' + $m + $ext)) -Force
            }
        }
    }
}

function Copy-SaveSamples([string]$dir) {
    foreach ($f in (Get-ChildItem -LiteralPath $evidenceDir -Filter '*.sav' -File)) {
        Copy-Item -LiteralPath $f.FullName (Join-Path $dir ('Save\' + $f.Name)) -Force
    }
}

function Invoke-Cli([string]$exe, [string]$workDir, [string[]]$cliArgs) {
    # 不用 Start-Process -Wait -PassThru：旧 TCC CLI 只跑 2–5 ms，有概率在 cmdlet
    # 取 Process.Handle 之前就退出，抛 "the process (PID) has exited"（竞态，非 CLI 问题）。
    # 改用 .NET Process API：ExitCode 在 WaitForExit 之后一定可取，且无 shell 引号问题。
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $exe
    $psi.Arguments = (@($cliArgs) | ForEach-Object {
        if ($_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ }
    }) -join ' '
    $psi.WorkingDirectory = $workDir
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
    $psi.StandardErrorEncoding = [Text.Encoding]::UTF8

    $proc = [System.Diagnostics.Process]::Start($psi)
    # 先异步读两个流，避免任一流写满管道造成死锁
    $outTask = $proc.StandardOutput.ReadToEndAsync()
    $errTask = $proc.StandardError.ReadToEndAsync()
    if (-not $proc.WaitForExit(60000)) {
        try { $proc.Kill() } catch { }
        throw ("CLI 超时未退出: $exe $($psi.Arguments)")
    }
    $text = $outTask.Result
    $err = $errTask.Result
    return [pscustomobject]@{ ExitCode = $proc.ExitCode; Text = $text; Err = $err }
}

# 从只读输出里抽关键数字（宽松判据）
function Get-KeyNumbers([string]$text) {
    $map = @{}
    foreach ($line in ($text -split "`r?`n")) {
        if ($line -match '大小\s*[:：]\s*(\d+)')      { $map['size']   = [int]$Matches[1] }
        if ($line -match '金钱\s*[:：]\s*(\d+)')      { $map['money']  = [int]$Matches[1] }
        if ($line -match '锚点\s*[:：]\s*(\d+)')      { $map['anchor'] = [int]$Matches[1] }
        if ($line -match '可编辑角色\s*(\d+)\s*个')    { $map['playable'] = [int]$Matches[1] }
        if ($line -match '(\d+)\s*条记录')            { $map['records'] = [int]$Matches[1] }
        if ($line -match '重读后\s*(\d+)\s*件道具')    { $map['goods'] = [int]$Matches[1] }
    }
    $pairs = @()
    foreach ($k in ($map.Keys | Sort-Object)) { $pairs += ($k + '=' + $map[$k]) }
    return ($pairs -join ',')
}

# ---------------------------------------------------------------- 用例执行框架
$script:results = @()

function Add-Result([string]$name, [string]$kind, [bool]$pass, [string]$old, [string]$new) {
    $script:results += [pscustomobject]@{ Name = $name; Kind = $kind; Pass = $pass; Old = $old; New = $new }
}

<#
  跑一个「操作序列」用例。
  两侧各自独立的工作目录，禁止互相影响。
  每步之后记录目标文件 hash + 退出码；最后比较整条轨迹。
#>
function Run-OpCase([string]$name, [scriptblock]$setup, [array]$ops) {
    if ($Filter -and $name -notlike "*$Filter*") { return }

    $sides = @{}
    foreach ($side in @('old', 'new')) {
        $dir = Join-Path $workRoot ($name + '-' + $side)
        New-Base $dir
        & $setup $dir
        $exe = if ($side -eq 'old') { $OldCli } else { $NewCli }
        $trace = @()
        foreach ($op in $ops) {
            $r = Invoke-Cli $exe $dir $op
            $target = Join-Path $dir $script:LastTargetRel
            $trace += [pscustomobject]@{
                Args = ($op -join ' ')
                Exit = $r.ExitCode
                Hash = (Get-Sha $target)
            }
        }
        $sides[$side] = $trace
    }

    $oldT = $sides['old']; $newT = $sides['new']
    $n = [Math]::Min($oldT.Count, $newT.Count)
    $mismatch = $null
    for ($i = 0; $i -lt $n; $i++) {
        if ($oldT[$i].Exit -ne $newT[$i].Exit) {
            $mismatch = "step$($i+1) exit 旧=$($oldT[$i].Exit) 新=$($newT[$i].Exit) [$($oldT[$i].Args)]"
            break
        }
        if ($oldT[$i].Hash -ne $newT[$i].Hash) {
            $mismatch = "step$($i+1) hash 旧=$($oldT[$i].Hash.Substring(0,16)) 新=$($newT[$i].Hash.Substring(0,16)) [$($oldT[$i].Args)]"
            break
        }
    }
    if (-not $mismatch -and $oldT.Count -ne $newT.Count) { $mismatch = "步骤数不同 旧=$($oldT.Count) 新=$($newT.Count)" }

    $finalOld = if ($oldT.Count) { $oldT[-1].Hash } else { '' }
    $finalNew = if ($newT.Count) { $newT[-1].Hash } else { '' }
    $pass = -not $mismatch
    Add-Result $name 'strict' $pass $finalOld $finalNew
    if (-not $pass) { Write-Host "  [FAIL] $name : $mismatch" -ForegroundColor Red }
}

<# 跑一个「只读命令」用例：比较退出码 + 关键数字（宽松）。 #>
function Run-ReadCase([string]$name, [scriptblock]$setup, [string[]]$cliArgs, [string]$targetRel = '') {
    if ($Filter -and $name -notlike "*$Filter*") { return }
    $out = @{}
    foreach ($side in @('old', 'new')) {
        $dir = Join-Path $workRoot ($name + '-' + $side)
        New-Base $dir
        & $setup $dir
        $exe = if ($side -eq 'old') { $OldCli } else { $NewCli }
        $r = Invoke-Cli $exe $dir $cliArgs
        $out[$side] = [pscustomobject]@{
            Exit = $r.ExitCode
            Keys = (Get-KeyNumbers $r.Text)
            Text = $r.Text
        }
    }
    $o = $out['old']; $n = $out['new']
    $pass = ($o.Exit -eq $n.Exit) -and ($o.Keys -eq $n.Keys)
    Add-Result $name 'loose' $pass ("exit=$($o.Exit) $($o.Keys)") ("exit=$($n.Exit) $($n.Keys)")
    if (-not $pass) { Write-Host "  [DIFF] $name : 旧 exit=$($o.Exit) $($o.Keys) / 新 exit=$($n.Exit) $($n.Keys)" -ForegroundColor Yellow }
}

# ---------------------------------------------------------------- 用例定义
if (-not (Test-Path -LiteralPath $workRoot)) { New-Item -ItemType Directory -Path $workRoot -Force | Out-Null }

# ---- 1. 存档只读命令（8 个证据样本：verify / list -m）----
$saves = Get-ChildItem -LiteralPath $evidenceDir -Filter '*.sav' -File | Sort-Object Name
foreach ($s in $saves) {
    $name = $s.Name
    $script:LastTargetRel = "Save\$name"
    $setup = { param($dir) Copy-SaveSamples $dir }.GetNewClosure()
    Run-ReadCase "verify-$name"   $setup @('-verify', "Save\$name")
    Run-ReadCase "list-$name"     $setup @('-list', "Save\$name", '-m')
}

# ---- 2. 存档写操作：13 个字段 + 金钱 + 槽位 + 缓存（逐字段独立用例，便于定位）----
$fieldOps = @(
    @('level',   '9'),
    @('hp',      '99'),
    @('hpmax',   '300'),
    @('mp',      '77'),
    @('mpmax',   '150'),
    @('atk',     '123'),
    @('def',     '88'),
    @('hit',     '140'),
    @('agi',     '99'),
    @('crit',    '60'),
    @('exp',     '55'),
    @('expnext', '100'),
    @('move',    '9')
)
foreach ($fo in $fieldOps) {
    $f = $fo[0]; $v = $fo[1]
    $script:LastTargetRel = 'Save\probe_stats.sav'
    $setup = { param($dir) Copy-SaveSamples $dir }.GetNewClosure()
    Run-OpCase "save-set-$f" $setup @( ,@('-set', 'Save\probe_stats.sav', '1', $f, $v, '-y') )
}

$script:LastTargetRel = 'Save\probe_stats.sav'
$setupSaves = { param($dir) Copy-SaveSamples $dir }.GetNewClosure()
Run-OpCase 'save-money'        $setupSaves @( ,@('-money',   'Save\probe_stats.sav', '7777', '-y') )
Run-OpCase 'save-money-wrap'   $setupSaves @( ,@('-money',   'Save\probe_stats.sav', '-1',   '-y') )
Run-OpCase 'save-slot-set'     $setupSaves @( ,@('-slot',    'Save\probe_stats.sav', '1', '0', '5', '-y') )
Run-OpCase 'save-slot-clear'   $setupSaves @( ,@('-slot',    'Save\probe_stats.sav', '1', '3', '0', '-y') )
Run-OpCase 'save-cache-atk'    $setupSaves @( ,@('-cache',   'Save\probe_stats.sav', '1', '0', 'atk', '12', '-y') )
Run-OpCase 'save-cache-def'    $setupSaves @( ,@('-cache',   'Save\probe_stats.sav', '1', '3', 'def', '7',  '-y') )
Run-OpCase 'save-unlock-hidden' $setupSaves @( ,@('-unlock-hidden', 'Save\probe_stats.sav', '0', '-y') )

# 隐藏技“真解锁”写盘：probe_skill.sav 的武龍隐藏技标志是 111（未解锁）
$setupSkill = {
    param($dir)
    Copy-SaveSamples $dir
    Copy-Item -LiteralPath (Join-Path $evidenceDir 'probe_skill.sav') (Join-Path $dir 'Save\probe_skill.sav') -Force
}.GetNewClosure()
$script:LastTargetRel = 'Save\probe_skill.sav'
Run-OpCase 'save-unlock-hidden-real' $setupSkill @( ,@('-unlock-hidden', 'Save\probe_skill.sav', '0', '-y') )

# ---- 3. 干跑（不加 -y）：文件必须不变，两侧一致 ----
$script:LastTargetRel = 'Save\probe_stats.sav'
Run-OpCase 'save-dryrun' $setupSaves @(
    ,@('-money', 'Save\probe_stats.sav', '1234')
    ,@('-set',   'Save\probe_stats.sav', '1', 'level', '7')
)

# ---- 4. 非法操作：退出码一致且文件不变 ----
$script:LastTargetRel = 'Save\probe_stats.sav'
Run-OpCase 'save-invalid-hp'     $setupSaves @( ,@('-set', 'Save\probe_stats.sav', '1', 'hp', '99999', '-y') )
Run-OpCase 'save-invalid-type'   $setupSaves @( ,@('-set', 'Save\probe_stats.sav', '99', 'level', '7', '-y') )
Run-OpCase 'save-invalid-field'  $setupSaves @( ,@('-set', 'Save\probe_stats.sav', '1', 'nosuch', '7', '-y') )

# ---- 5. 累积序列（一次跑完 6 步）----
$script:LastTargetRel = 'Save\probe_stats.sav'
Run-OpCase 'save-sequence' $setupSaves @(
    ,@('-money', 'Save\probe_stats.sav', '7777', '-y')
    ,@('-set',   'Save\probe_stats.sav', '1', 'level', '9', '-y')
    ,@('-set',   'Save\probe_stats.sav', '1', 'atk', '123', '-y')
    ,@('-slot',  'Save\probe_stats.sav', '1', '3', '17', '-y')
    ,@('-cache', 'Save\probe_stats.sav', '1', '3', 'def', '7', '-y')
    ,@('-set',   'Save\probe_stats.sav', '3', 'level', '12', '-y')
)

# ---- 6. GOODS 写操作 ----
$setupGoods = { param($dir) }.GetNewClosure()
$script:LastTargetRel = 'Data\GOODS.DAB'
Run-OpCase 'goods-atk'  $setupGoods @( ,@('-goods-set', 'Data\GOODS.DAB', '5', 'atk', '99', '-y') )
Run-OpCase 'goods-def'  $setupGoods @( ,@('-goods-set', 'Data\GOODS.DAB', '103', 'def', '200', '-y') )
Run-OpCase 'goods-move' $setupGoods @( ,@('-goods-set', 'Data\GOODS.DAB', '7', 'move', '-1', '-y') )
Run-OpCase 'goods-seq'  $setupGoods @(
    ,@('-goods-set', 'Data\GOODS.DAB', '1', 'atk', '10', '-y')
    ,@('-goods-set', 'Data\GOODS.DAB', '2', 'crit', '30', '-y')
    ,@('-goods-set', 'Data\GOODS.DAB', '3', 'hpmax', '55', '-y')
)

# ---- 7. MAP / ACT 写操作 ----
$setupN03 = { param($dir) }.GetNewClosure()
$script:LastTargetRel = 'Map\N03.MAP'
Run-OpCase 'map-set-tile' $setupN03 @( ,@('-map-set', 'Map\N03.MAP', '1', '1', '5', '-y') )
Run-OpCase 'map-set-zero' $setupN03 @( ,@('-map-set', 'Map\N03.MAP', '0', '0', '0', '-y') )

$script:LastTargetRel = 'Map\N03.ACT'
Run-OpCase 'act-level' $setupN03 @( ,@('-act-set', 'Map\N03.ACT', '0', 'level', '5', '-y') )
Run-OpCase 'act-team'  $setupN03 @( ,@('-act-set', 'Map\N03.ACT', '3', 'team', '1', '-y') )
Run-OpCase 'act-x'     $setupN03 @( ,@('-act-set', 'Map\N03.ACT', '2', 'x', '10', '-y') )

# ---- 8. 只读游戏本体命令（宽松）----
$setupNone = { param($dir) }.GetNewClosure()
Run-ReadCase 'goods-list' $setupNone @('-goods', 'Data\GOODS.DAB')
Run-ReadCase 'map-list'   $setupNone @('-map',   'Map\N03.MAP')
Run-ReadCase 'act-list'   $setupNone @('-act',   'Map\N03.ACT')

# ---- 9. 用法错误 ----
$script:LastTargetRel = 'Save\probe_stats.sav'
Run-OpCase 'usage-badcmd' $setupSaves @( ,@('-nosuchcommand') )

# ---------------------------------------------------------------- 汇总
Write-Host ''
Write-Host ('=' * 78)
Write-Host 'golden 结果'
Write-Host ('-' * 78)
$failStrict = 0; $diffLoose = 0; $passCount = 0
foreach ($r in $script:results) {
    if ($r.Kind -eq 'strict') {
        if ($r.Pass) { $passCount++; Write-Host ("  PASS  {0,-28} {1}" -f $r.Name, $r.Old.Substring(0, [Math]::Min(16, $r.Old.Length))) -ForegroundColor Green }
        else { $failStrict++;  Write-Host ("  FAIL  {0,-28} 旧={1} 新={2}" -f $r.Name, $r.Old.Substring(0,[Math]::Min(16,$r.Old.Length)), $r.New.Substring(0,[Math]::Min(16,$r.New.Length))) -ForegroundColor Red }
    } else {
        if ($r.Pass) { $passCount++ } else { $diffLoose++ }
    }
}
Write-Host ('-' * 78)
Write-Host ("严格用例通过 {0} / 失败 {1}；宽松用例差异 {2}；共 {3} 条" -f ($passCount - $diffLoose), $failStrict, $diffLoose, $script:results.Count)

if (-not $KeepWork) {
    try { Remove-Item -LiteralPath $workRoot -Recurse -Force -ErrorAction SilentlyContinue } catch { }
} else {
    Write-Host "  工作区保留：$workRoot"
}

if ($failStrict -gt 0) {
    Write-Host 'editor-golden: FAIL' -ForegroundColor Red
    exit 1
}
if ($diffLoose -gt 0) {
    Write-Host 'editor-golden: PASS（严格用例全绿；只读命令有差异，见上 DIFF）' -ForegroundColor Yellow
    exit 0
}
Write-Host 'editor-golden: PASS' -ForegroundColor Green
exit 0