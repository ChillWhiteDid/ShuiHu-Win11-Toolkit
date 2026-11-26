# BGM 取证记录（2026-11-26）

> 本文件是「原版为什么没声音 / InMM 为什么卡住 / 怎么修好」的原始证据索引。
> 结论分级：`[观察]` = 本轮实测；`[推断]` = 由观察推得；`[未知]` = 未验证。

## 1. 结论

**[观察] 原版游戏不是播 MP3，而是播 CD 音轨。**
中间层新增 `mci_log=1`（钩住 exe 的 `WINMM!mciSendCommandA`）后，原版 `ShuiHu_org.exe` 在片头结束、进标题时发出：

```
mci: OPEN flags=0x00003000 devtypeRaw=0x00000204   ; MCI_OPEN_TYPE|MCI_OPEN_TYPE_ID, devtype=0x204 = MCI_DEVTYPE_CD_AUDIO
mci:   -> rc=0 (0x0)                               ; 打开 CD-Audio 设备“成功”
mci: cmd=0x080D id=1 p1=0x00000400                 ; MCI_SET（时间格式）-> rc=0
mci: cmd=0x0806 id=1 p1=0x0000000D                 ; MCI_PLAY（from/to/notify）
mci:   -> rc=262 (0x106)                           ; 262 = MCIERR_HARDWARE：机器上没有音频 CD
```

⇒ 「原版无声」的真因是**没有音频 CD**，**不是**「Win11 播不了 MP3」（旧说法作废）。

**[观察] 23 首 `Music\Track*.mp3` 每首开头都有 417 个 `0x00` 字节。**

- `Track02.mp3` … `Track24.mp3` 共 23 首，逐字节检查：前导零字节数**全部正好 417**，首个非零字节 = `0xFF`
  （MPEG 帧从偏移 417 才开始；417 也正好是 128 kbps @44.1 kHz 的一帧长度）。
- 系统 MCI（`type mpegvideo`）能容忍这段垃圾：`open` rc=0、`length`=115044 ms、`play` 后 `position` 递增
  （32 位/64 位 PowerShell 都试过，均 OK）。
- 但 InMM 的 DirectShow 播放器渲染失败：`out\game\_inmm.log` 每局一条
  `ERROR 无法渲染 C:\...\out\game\.\Music\Track02.mp3.`

**[观察] 这就是「InMM 卡住」的真因。**
修剪 MP3 前导 0 字节前后对照（同一 `ShuiHu.exe`、同一自然片头）：

| 状态 | `_inmm.log` | 设备音频峰值 | 到标题 |
|---|---|---|---|
| 修剪前（前导 417 个 0） | `ERROR 无法渲染 ...Track02.mp3` | 0.00% | 200 s 内到不了（卡在片头后） |
| 修剪后 | **无任何错误**（文件都不生成） | **65.85%** | 自然片头 111.9 s → 约 125 s 到标题 |

两条启动路径都实测有 BGM：

| 路径 | 结果 |
|---|---|
| `out\game\ShuiHu.exe`（InMM 版 exe，`inmm=0`） | 峰值 **65.85%**，标题截图 `out\shots\inmm-bgm-title.png` |
| `out\game\ShuiHu_org.exe` + `bin\shim.ini` 的 `inmm=1`（运行时给 WINMM 导入打补丁） | 峰值 **56.77%**，`_inmm.log` 无错误 |

**[推断] 机制**：游戏用 MCI Open 打开 CD-Audio 设备 → InMM 拦截这些调用，把「CD 第 N 轨」映射成
`_inmm.ini` 第 N 行的文件（`.\Music\Track02.mp3` = 第 1 轨…）；InMM 的播放器走 DirectShow，
而 DirectShow 的文件源/MPEG 分离器无法接受「开头 417 字节全 0」的流，渲染失败后阻塞了游戏的音频调用，
表现为片头播完后卡死。切掉前导零字节后 DirectShow 正常建图，BGM 输出。

**[未知]**：为什么这 23 个文件被加了 417 字节零前缀（疑似抓轨/转码工具留下的空帧头），游戏本体是否另有用途 —— 目前无证据。

## 2. 修复方式（可复现）

```powershell
# 在仓库根执行（out\game 副本；原目录 ..\ShuiHu 不动）
powershell -NoProfile -ExecutionPolicy Bypass -File tools\fix-music-prefix.ps1            # 先看要不要修
powershell -NoProfile -ExecutionPolicy Bypass -File tools\fix-music-prefix.ps1 -Apply     # 执行，自动备份
# 然后启动（二选一）
out\game\ShuiHu.exe                                    # InMM 版：有 BGM
# 或：bin\shim.ini 里 inmm=1 后 :: 启动 ShuiHu_org.exe  # 运行时改 IAT：也有 BGM
```

- 脚本：`tools\fix-music-prefix.ps1`（默认目录 `out\game\Music`，dry-run 不写）
- 备份：`out\tmp\music-orig\`（23 首原始文件，未入库）
- InMM 注册表：`HKCU\Software\irori`（`tools\install.ps1` 会从 `out\game\音乐环境注册.reg` 导入）
- 实测 InMM 的 `Player%d` 映射（顺带取到的）：`1=MCI`、`2=Winamp`、`3=SCMPX`、`4=Digital CD Player`、`5=Lilith`、
  `6=DirectShow（默认，*.mp3/*.wav 用它）`；`7/8` = 无效档（报「注册表信息无效」）；`0` = 不报错但不出声。
  所以**不要去改 `Player1`**，默认 6 是对的。

## 3. 相关工具（本轮新增）

| 工具 | 作用 |
|---|---|
| `bin\shim.ini` 的 `mci_log=1` | 钩 `mciSendCommandA/mciSendStringA`，打印命令/参数/返回码 |
| `bin\shim.ini` 的 `watchdog=1` | 每 2 s 采样主线程 EIP（模块+偏移）与进程窗口标题，用于定位卡死 |
| `tools\audio-peak.ps1` | 枚举默认输出设备的音频会话并采样峰值（判断「是否真的在出声」） |
| `tools\inmm-player-test.ps1` | 批量改 `Player1` 后端并跑游戏，读 `_inmm.log` 判断能否渲染 |
| `tools\fix-music-prefix.ps1` | 去掉 `Music\*.mp3` 前导 0 字节（带备份） |