# ShuiHu-Win11-Layer

《水浒传之梁山好汉》（1999，Win9x）的 **Win11 中间层**：让原版 `ShuiHu.exe` 在 Windows 11 上直接跑起来，
不改 EXE、不装驱动、不重写引擎。

> 状态：**V1 达成** —— 原版冷启动 → 片头（FLC + 93 秒 AVI）→ **标题画面**（水滸傳 / 新遊戲 / 取回進度 / 退出遊戲），
> 全程不崩、DirectDraw 全由中间层接管；顺带定位并修复了游戏自身的 **GRP/ATT 装载器堆越界**（见下）。
> **V2**：整数 2× 放大（`scale=2` → 1280×960 最近邻）+ DPI 感知已实测通过（`out\shots\v2-scale2-window.png`）。
> **窗口**：默认是**普通可拖动/可缩放的 Windows 窗口**（`border=1`，标题栏+边框+任务栏，缩放时自动整数倍居中）；想要无边框全屏画面可设 `border=0`。
>
> **片头 AVI**：默认 `avi_fill=1` 放大铺满窗口（拦 `MSVFW32!DrawDibDraw` 改目标矩形）；`avi_fill=0` 回原样。
>
> **鼠标/右键**：`mouse_inject=0`、`rclick_inject=0`（默认）—— 左右键都完全交给游戏自己处理，中间层只同步光标坐标；**一次点击 = 一次操作**（旧版额外注入会让一次点击/右键变成两次：菜单连点、存档选不中、动作菜单关不掉）。
>
> **片头**：正常播放（约 113 s）。`bin\shim.ini` 的 `skip_intro=1` 可自动跳过片头（约 3 s），但**打断片头后鼠标输入会失效**，只适合截图/冒烟，不要用于正常游玩。
>
> **音乐（BGM）已实现（2026-11-26）**：原版游戏是**拿 CD 音轨当 BGM**（MCI 打开 CD-Audio）。中间层现在**接管 CD-Audio MCI 自己播**，音源优先级：
> ① `out\game\Music\` 里的 **CD 镜像（`*.cue` + cue 指向的 `*.bin`）** → 按 cue 轨表直接读 CD-DA PCM 播放（最忠实，推荐）；
> ② 没有 CD 镜像时用 **`Music\TrackNN.mp3`**（系统 MCI 解码播放）；
> ③ 两者都没有 → **静音**（返回 262，与原版无光盘行为一致，不卡游戏）。
> 音乐文件需**用户自备**放进 `out\game\Music\`（第三方版权，**不入代码仓库**）。开关：`bin\shim.ini` 的 `bgm=1`（默认）。
> 验收证据：`out\bgm-playback-evidence.md`（三场景实测峰值 100% / 84.6% / 0%）。>
> **F11 跳关已恢复（2026-11-26）**：原版 F11 跳关在中间层里失效，根因是键盘设备走 DirectInput、在本层里拿不到数据；现在改为窗口消息路径直接注入游戏事件码 `0x145`（= F11 在游戏键盘映射表里的值）。已实测：第 1 关按 F11 → script level 1→3，画面切换（`out\shots\ff-before.png` / `ff-after.png`，差异 89.87%）。详细取证见 `out\f11-evidence.md`。**其它键盘键仍无效**（同一 DirectInput 链路未打通），本次只修 F11。

## 一句话结论

原版在 Win11 上不是「分辨率不对」而是「**8bpp 位深设不了**」：
`IDirectDraw2::SetDisplayMode(640,480,8)` 返回 `0x80004001 DDERR_UNSUPPORTED` →
游戏回退分支不建主表面（`DAT_0044A7CC = NULL`）→ 约 3–4 秒后首帧绘制空指针崩溃
（`0xC0000005 @ VA 0x4243EB`）。

中间层就做一件事：**COM 层接管 `CoCreateInstance(CLSID_DirectDraw, IID_IDirectDraw2)`，
假装 8bpp 模式设置成功，把 640×480 索引缓冲 + 调色板自己转成 32bpp 画到窗口上。**

## 快速开始

```powershell
cd ShuiHu-Win11-Layer

build\build-shim.bat                                                # 编译 bin\ShuiHuDDraw.dll
powershell -NoProfile -ExecutionPolicy Bypass -File tools\install.ps1      # HKCU 注册（免管理员）
tools\start-game.ps1                                              # 启动（自动选 exe＋BGM 前置检查；-NoStart 只看结果）
# 音乐：把原版 CD 镜像（CD1.cue+CD1.bin）或 TrackNN.mp3 放进 out\game\Music\（bgm=1 自动生效）

powershell ... -File tools\smoke-v1.ps1 -Sec 30 -ExpectDump        # 冒烟验收
powershell ... -File tools\uninstall.ps1                           # 一键卸载
```

## 目录

```
ShuiHu-Win11-Layer\
├─ doc\
│  ├─ 中间层可行性报告.md      ★结论 / 证据 / 接口清单 / 设计 / 工期 / 风险
│  └─ V1-运行说明.md           ★安装 / 运行 / 验证 / 已知限制 / 排障
├─ src\shim.c                  ★中间层本体（COM 替身 + 8bpp→32bpp 呈现 + 窗口子类化）
├─ bin\
│  ├─ ShuiHuDDraw.dll          产物
│  ├─ shim.ini                 白名单 / windowed / dump 配置
│  ├─ shim.log                 运行日志（每次启动重写）
│  └─ dump\                    帧导出（dump=1 时）
├─ build\
│  ├─ build-shim.bat           构建中间层（MinGW i686）
│  └─ build-probe.bat          构建 DD 探针
├─ tools\
│  ├─ install.ps1 / uninstall.ps1   HKCU 注册 / 卸载
│  ├─ smoke-v1.ps1             V1 冒烟验收（6 条判据）
│  ├─ observe-copy.ps1         副本运行时间线 + 事件日志
│  ├─ run-copy.ps1             抓第一个对话框文本
│  └─ capture-copy.ps1         跨进程 PrintWindow 抓图（注意可能阻塞，优先用 dump）
├─ probe\                      DirectDraw 探针（证明 8bpp 设不了）
└─ out\
   ├─ baseline-sha256.txt      CD 原版基线（ShuiHu_ORI 530 文件）
   ├─ baseline-sha256.host609.txt  旧宿主基线（609 文件，历史对照）
   ├─ p0-evidence.md           P0 证据索引
   ├─ game\                    游戏副本（530 文件 / 270 MB = ShuiHu_ORI 原盘副本，与基线逐字节一致）——只在这里运行
   ├─ shots\                   从 dump 转出的 PNG 预览（已见原版 logo）
   └─ ddraw-funcs\             REA 反编译的 28 个图形函数
```

## 关键实现事实（踩过的坑）

| 项 | 结论 |
|---|---|
| **注入** | 必须写 `HKCU\Software\Classes\**Wow6432Node**\CLSID\{D7B70EE0-…}\InprocServer32` —— 32 位进程走 32 位注册表视图；只写 64 位视图不生效，写 64 位视图还会连累 64 位进程（32 位 DLL 加载失败） |
| **调用面** | 只有 3 个接口 15 个方法（`IDirectDraw2` 6 / `IDirectDrawSurface` 6 / `IDirectDrawPalette` 3），无 Blt/Flip/GetDC |
| **palette ABI** | `GetEntries`/`SetEntries` 是 **`(self, flags, start, count, entries)`**（5 个参数）；最初按 4 参数实现，stdcall 栈不平衡 → 崩溃偏移立刻从 `0x243eb` 变成 `0x240b9` |
| **GRP 堆越界补丁** | 游戏 `FUN_0041F590` 从 `表+0x1F` 起写 `count` 个 16 字节表项 → 越表尾 16 字节；Win9x 堆无害、NT 堆破坏元数据 → 载入 `data\ground` 时死在分配器。中间层在内存里把 `0x41F6B9` 的 `0x0F` 改成 `0xFF`（`patch_grp=1`），不改文件 |
| **Lock 语义** | 游戏用 `DAT_0044A7D0`（宽度）当 stride，所以 `lPitch` 必须等于宽度（640/320） |
| **呈现** | 每帧 `Unlock` 时 8bpp→32bpp（256 项 LUT）+ `SetDIBitsToDevice` 到窗口 DC；窗口子类化处理 `WM_PAINT`/`WM_PRINTCLIENT` |
| **窗口** | 改成 640×480 无边框放在 (0,0)：屏幕坐标与客户区坐标同原点，鼠标仍是 0..639 |
| **退出** | `WM_CLOSE` 走 `PostThreadMessage(WM_QUIT)`（直接转发给 MFC 原过程在本机会崩在 ntdll） |

## 约定

- **只在 `out\game\` 副本上运行**；原版基准 `..\ShuiHu_ORI\` 只读（= CD 原盘 530 文件，`ShuiHu.EXE` 为未打补丁原版），哈希基线 `out\baseline-sha256.txt`；旧的宿主 609 文件基线保留为 `out\baseline-sha256.host609.txt`。
- **exe 选择（中间层按原版开发）**：优先 `out\game\ShuiHu_org.exe`（原版）→ 没有则把 `ShuiHu.org` 复制成 `ShuiHu_org.exe` → 再没有用 `ShuiHu.exe`。干净副本 `out\game` 里只有 `ShuiHu.exe`（= CD 原版，未打补丁），自动选择会落到它；`tools\start-game.ps1` 与全部测试脚本都按这个顺序自动选。
- 补丁版与原始版游戏代码完全相同（只差导入表 22 字节）；中间层的 DirectDraw/窗口/补丁/输入/BGM 对两者一致。**BGM 由中间层自己播**：优先 `Music\*.cue+*.bin`（CD 音轨），其次 `Music\TrackNN.mp3`，都没有则静音（详见 `doc\V1-运行说明.md` §9.2 与 `out\bgm-playback-evidence.md`）。
- `.bat` 纯 ASCII；`.ps1` UTF-8 **带 BOM**（PowerShell 5.1）；`.c/.h` UTF-8。
- 系统级改动只写 `HKCU`（InMM 注册表、CLSID 覆盖），卸载脚本一键还原。

## 待办

| 阶段 | 内容 | 状态 |
|---|---|---|
| P0–P2 | 复现 / 探针 / 接口清单 / 可行性报告 | ✅ |
| P3 | **V1：跑通到标题画面** | ✅ 冷启动→片头→标题（`out\shots\frame-00240.png`）；冒烟 11/11 PASS |
| P3-余 | 输入 + 可玩闭环 | ✅ 标题→建角→**第一关**（`shim` 的 `input=1`；`tools\autoplay-test.ps1` 全自动验收）|
| P4 | V2：2× 整数放大 + DPI 感知 | ✅ `scale=2`/`dpi: per-monitor v2`；鼠标映射待输入打通 |
| P5 | 收尾：报告更新 + 回归脚本 | ⏳ |
