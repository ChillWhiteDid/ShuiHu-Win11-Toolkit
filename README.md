# 本代码仓库说明

《水浒传之梁山好汉》（1999，Win9x）的 **Win11 中间层**：让原版 `ShuiHu.exe` 在 Windows 11 上直接跑起来——不改 EXE、不装驱动、不重写游戏引擎。

**原理**：游戏在 Win11 上跑不起来的根因不是分辨率，而是 **8bpp 位深设不了**（`IDirectDraw2::SetDisplayMode(640,480,8)` 返回 `0x80004001 DDERR_UNSUPPORTED`，游戏回退分支不建主表面，约 3–4 秒后首帧绘制空指针崩溃）。中间层在 COM 层接管 `CoCreateInstance(CLSID_DirectDraw, IID_IDirectDraw2)`，假装 8bpp 设置成功，把 640×480 索引缓冲 + 调色板自己转成 32bpp 画到窗口上。

**直接使用（推荐，无需编译）**：到 [Releases](https://github.com/ChillWhiteDid/ShuiHu-Win11-Toolkit/releases) 下载 `ShuiHu-Win11-Layer-vX.Y.zip` 便携包（含预编译 DLL）：解压 → 把原版游戏放进 `game\` → 双击 **`start-game.bat`**（会自动临时注册中间层，游戏退出后自动清理）。详见 [`doc/使用说明.md`](doc/使用说明.md)。

**仓库不含**（由 `.gitignore` 忽略，需自备）：原版游戏本体、音乐/CD 镜像、编译产物、运行日志、帧导出、临时目录、发布产物。

**详细文档**：

- [`doc/使用说明.md`](doc/使用说明.md)——面向使用者：安装 / 操作 / 配置 / 常见问题 / 卸载
- [`doc/中间层说明.md`](doc/中间层说明.md)——运行、实现原理、输入链路、BGM、已知限制、排障等全部细节
- [`doc/BGM与F11验收证据.md`](doc/BGM与F11验收证据.md)——BGM / F11 的完整取证记录
- [`doc/发布流程.md`](doc/发布流程.md)——打 tag / 打包 / 发 Release 的操作手册（附录含**发版记录**表）
- 各版本变更说明见 **[GitHub Releases](https://github.com/ChillWhiteDid/ShuiHu-Win11-Toolkit/releases)**（仓库内归档于 `dist/RELEASE_NOTES_vX.Y.md`）

# 快速开始：哪里存放原版游戏，哪里放音乐文件或者原版镜像，怎么运行游戏

## 0. 前置条件

- Windows 11 64 位 + Windows PowerShell 5.1
- 原版游戏文件（原版光盘/镜像安装出来的目录，共 **530 个文件**）

**两种使用方式，任选其一**：

| 方式 | 需要 gcc？ | 做法 |
|---|---|---|
| **A. 便携包（推荐给玩家）** | ❌ 不需要 | 下载 Release 的 `ShuiHu-Win11-Layer-vX.Y.zip`，解压即用（见 [`doc/使用说明.md`](doc/使用说明.md)） |
| **B. 从源码构建（给开发者）** | ✅ 需要 MinGW-w64 **i686** gcc | 按 §0.1 装 gcc，再按 §3 编译 + 注册 |

下面 §0.1 只对**方式 B** 需要（方式 A 用包里已编译好的 DLL）。

### MinGW-w64 i686 gcc 安装与配置

中间层是 **32 位 DLL**，必须用 **i686（32 位目标）的 gcc**；用 64 位 mingw64 编出来的是 64 位 DLL，游戏是 32 位进程，加载不了。**安装方式二选一**，装好后再做下面「让构建脚本找到 gcc」。

**安装方式 A：MSYS2（推荐，包管理、升级方便）**

1. 下载并安装 MSYS2：<https://www.msys2.org/>
2. 打开 MSYS2 终端，更新包数据库（提示关闭终端就按提示重开再执行，直到完成）：
   ```bash
   pacman -Syu
   ```
3. 安装 32 位工具链：
   ```bash
   pacman -S mingw-w64-i686-gcc
   ```
4. gcc 默认在 `C:\msys64\mingw32\bin\gcc.exe`（按你的实际安装目录）。

**安装方式 B：winlibs 免安装压缩包（不想装 MSYS2 时）**

1. 打开 <https://winlibs.com/>（发布页：<https://github.com/brechtsanders/winlibs_mingw/releases>）。
2. 在下载区选 **32-bit / i686** 的 `winlibs-i686-*.zip`（POSIX 线程；`.zip` 用系统自带解压，`.7z` 需要 7-Zip）。
3. 解压到任意目录（如 `C:\mingw32`），确认存在 `C:\mingw32\bin\gcc.exe`。

**让构建脚本找到 gcc（二选一）**

- 方式 1：把 gcc 的 `bin` 目录加入 `PATH`（如 `C:\msys64\mingw32\bin` 或 `C:\mingw32\bin`），新开一个终端后验证：
  ```powershell
  gcc -dumpmachine        # 必须包含 i686，例如 i686-w64-mingw32
  ```
- 方式 2：设环境变量 `SHU_GCC` 指向 `gcc.exe` 的绝对路径：
  ```powershell
  $env:SHU_GCC = 'C:\msys64\mingw32\bin\gcc.exe'                                          # 当前会话
  [Environment]::SetEnvironmentVariable('SHU_GCC','C:\msys64\mingw32\bin\gcc.exe','User')  # 永久（新终端生效）
  ```

`build\build-shim.bat` / `build\build-probe.bat` 的查找顺序：`%SHU_GCC%` → `PATH` 中的 `gcc.exe` → 仓库同级的 `..\..\tools\mingw\mingw32\bin\gcc.exe`（本机开发盒的遗留路径）→ 都找不到就报错退出。
（编译时脚本会把 `TMP`/`TEMP` 指到仓库内的 `out\tmp\`，不影响系统临时目录。）
## 1. 原版游戏放哪里

把原版游戏目录**整体复制**到仓库的 `out\game\`，最终结构：

```
out\game\
├─ ShuiHu.exe            ← 原版主程序（未打补丁）
├─ Data\                 ← .GRP / .LIB / .HUM / .DAB / 字体等
├─ Map\                  ← 关卡地图 / ACT / PAB
├─ Sound\                ← 音效
├─ Music\                ← 音乐（下一节，可后放）
├─ Save\                 ← 存档
└─ Title\                ← 片头 FLC / AVI
```

- `out\game\` 已被 `.gitignore` 忽略（不入库、不推送）。
- 来源：原版光盘/镜像的安装目录（原盘副本）。
- 完整性核对：`out\baseline-sha256.txt` 是这 530 个文件的 SHA-256 基线。
- 可执行文件选择顺序：`ShuiHu_org.exe`（原版，优先）→ `ShuiHu.org`（会自动复制成 `ShuiHu_org.exe`）→ `ShuiHu.exe`；`tools\start-game.ps1` 与测试脚本都按这个顺序。

## 2. 音乐文件 / 原版镜像放哪里

放到 `out\game\Music\`。中间层接管 CD-Audio MCI 自己播，优先级：

1. **CD 镜像（推荐）**：`Music\*.cue` + cue 指向的 `*.bin`，例如 `CD1.cue` + `CD1.bin`——按 cue 轨表直接读 CD-DA PCM 播放；
2. **MP3**：`Music\Track02.mp3` … `Track24.mp3`（系统 MCI 解码）；
3. 两者都没有 → **静音**（与原版无光盘行为一致，不卡游戏）。

- 音乐文件有第三方版权，需自备，不入库。
- 开关：`bin\shim.ini` 的 `bgm=1`（默认开）。

## 3. 编译 + 注册

> 方式 A（便携包）**跳过编译**：双击 `start-game.bat` 即可（自动临时注册 / 退出后清理）；
> 想直接双击游戏 exe 的人才需要 `install.bat` 常驻注册。

```powershell
cd ShuiHu-Win11-Layer

build\build-shim.bat                                                       # 编译 bin\ShuiHuDDraw.dll
powershell -NoProfile -ExecutionPolicy Bypass -File tools\start-game.ps1   # 启动（默认临时注册，退出后自动删除）
# 可选：常驻注册（之后可直接双击游戏 exe；uninstall.ps1 还原）
powershell -NoProfile -ExecutionPolicy Bypass -File tools\install.ps1
```

**接管机制**（编译参数、只写 32 位视图的原因、临时/常驻两种模式、白名单/转发规则）见 [`doc/中间层说明.md`](doc/中间层说明.md) §二。

## 4. 运行游戏

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\start-game.ps1
```

`start-game.ps1` 会按上面的顺序选 exe、检查 BGM 音源、**临时注册**中间层并启动游戏；
游戏退出后由隐藏的清理进程删除注册表（上次异常退出的残留会在下次启动时自动清理）。

- 启动流程：logo FLC → redants FLC → 片头 AVI（约 113 秒）→ 标题画面（新遊戲 / 取回進度 / 退出遊戲）；**播放中点击鼠标左键可跳过片头**。
- 进关卡后按 **F11** 跳关；其它键盘键暂无效（鼠标/右键正常）。
- 窗口默认 2×（1280×960），可拖动、可缩放；开关都在 `bin\shim.ini`（`scale` / `border` / `avi_fill` / `bgm` / `patch_grp` 等）。
- 直接双击 `out\game\ShuiHu.exe` 只在**常驻模式**（跑过 `install.ps1`）下可用。

## 5. 验收 / 卸载

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\smoke-v1.ps1 -ExpectDump            # 冒烟：默认跳片头，~45s，14/14
powershell -NoProfile -ExecutionPolicy Bypass -File tools\smoke-v1.ps1 -FullIntro -ExpectDump # 自然片头，~172s，15/15（含 AVI 铺满）
powershell -NoProfile -ExecutionPolicy Bypass -File tools\uninstall.ps1                        # 卸载（还原系统 ddraw）
```

> 测试脚本默认用**真实右键跳过片头**（`tools\intro-skip.ps1`，~20s 到标题、输入正常）；加 `-FullIntro` 回到自然片头。
> `tools\autoplay-test.ps1` **已知失效**（PostMessage 点击链路自 `mouse_inject=0` 起不生效，待重写）；第一关证据以 `out\shots\level1-loaded.png` 为准。

验收证据：`doc\BGM与F11验收证据.md`（BGM / F11 的实测记录）与 `out\shots\`（15 张关键截图）。

# 目录结构说明

```
ShuiHu-Win11-Layer\
├─ README.md                       本文件
├─ LICENSE                         MIT
├─ doc\                            文档
│  ├─ 使用说明.md                  面向使用者：安装 / 操作 / 配置 / 常见问题 / 卸载
│  ├─ 中间层说明.md               运行 / 实现原理 / 输入链路 / BGM / 已知限制 / 排障
│  ├─ BGM与F11验收证据.md         BGM 与 F11 的完整取证记录
│  └─ 发布流程.md                  打 tag / 打包 / 发 Release 操作手册
├─ dist\                           打包与发布（产物被 .gitignore 忽略）
│  ├─ make-release.ps1             生成便携包 zip + SHA256SUMS
│  ├─ RELEASE_NOTES_v1.0.md        Release 说明
│  ├─ RELEASE_NOTES_TEMPLATE.md    Release 说明模板
│  └─ wrap\                        便携包用的双击入口（install.bat / uninstall.bat / start-game.bat）
├─ src\shim.c                      中间层源码（COM 替身 + 8bpp→32bpp + 窗口子类化 + 输入 + BGM）
├─ bin\
│  ├─ shim.ini                     配置：exe 白名单 / 窗口 / 缩放 / BGM / 补丁 / 诊断（入库）
│  ├─ ShuiHuDDraw.dll              编译产物（不入库，build\build-shim.bat 生成）
│  ├─ shim.log                     运行日志（不入库）
│  └─ dump\                        帧导出（不入库，shim.ini 的 dump=1 时生成）
├─ build\
│  ├─ build-shim.bat               构建中间层（MinGW i686）
│  └─ build-probe.bat              构建 DirectDraw 探针
├─ tools\                          安装 / 运行 / 验收脚本
│  ├─ install.ps1 / uninstall.ps1  HKCU 注册 / 卸载
│  ├─ start-game.ps1               启动（自动选 exe + BGM 检查）
│  ├─ intro-skip.ps1               测试公用：真实右键跳过片头 + 取窗口非黑占比 + 真实鼠标点击
│  ├─ smoke-v1.ps1                 冒烟验收（默认跳片头；-FullIntro 测自然片头）
│  ├─ autoplay-test.ps1            全自动流程验收（⚠ 点击链路失效，待重写）
│  ├─ observe-copy.ps1             副本运行时间线 + 事件日志（默认跳片头）
│  ├─ audio-peak.ps1               音频峰值采样（验证 BGM）
│  └─ capture-copy.ps1 / window-test.ps1
│                                  按时刻截图 / 窗口拖动缩放验证（默认跳片头）
├─ probe\
│  └─ probe.c                      DirectDraw 探针源码（证明 Win11 设不了 8bpp）
└─ out\                            运行目录（证据文档见 doc\；大文件均被 .gitignore 忽略）
   ├─ baseline-sha256.txt          CD 原版基线（530 文件 SHA-256）
   ├─ shots\                       关键截图（15 张）
   ├─ game\                        ★ 原版游戏副本 + Music（自备，不入库）
   ├─ tmp\                         构建/调试临时目录（不入库）
   └─ backup\                      注册表备份（不入库）
```

**图例**：★ = 运行游戏必需（自备，不入库）；标注「不入库」的均由 `.gitignore` 忽略。