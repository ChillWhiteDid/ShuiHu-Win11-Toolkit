# P0 证据索引（2026-11-25）

> 本文件只做「原始证据 → 结论」的索引；分析见 `doc\中间层可行性报告.md`。
> 所有运行都在副本 `out\game\` 上，原目录未改动。

## 1. 原目录未改动凭据

| 项 | 值 |
|---|---|
| 基线文件 | `out\baseline-sha256.txt`（609 行，格式 `sha256  字节数  相对路径`） |
| 副本 | `out\game\`（609 文件 / 314.2 MB，robocopy `/E /COPY:DAT`） |
| 副本新增 | `ShuiHu_org.exe`（= `ShuiHu.org` 改名副本，SHA-256 `F892318B…B1787`，仅为便于 CreateProcess） |

## 2. 弹窗：先卡在 InMM，不在 DirectDraw

- 未导入注册表时运行 `ShuiHu.exe`：`#32770` 对话框，标题 `_inmm.dll`，正文
  「注册表信息无效. 请退出程序并运行 _inmmcnf.exe.」，只有一个「确定」按钮。
- 原始抓取：`out\p0-windows.txt`
- 处置：`reg import ..\ShuiHu_Patched\音乐环境注册.reg` → 写 `HKCU\Software\irori\_inmm.dll`（仅当前用户，卸载=删该键）。
- 导入后再运行：正常出窗口，**不再有弹窗**。

## 3. DirectDraw 探针（不启动游戏）

- 源码/产物：`probe\probe.c`、`probe\probe.exe`、`build\build-probe.bat`
- 输出：`probe\out\probe-result.txt`
- 关键行：

| 调用 | HRESULT |
|---|---|
| `CoCreateInstance(CLSID_DirectDraw, IID_IDirectDraw2)` | `0x00000000` |
| `Initialize(NULL)` | `0x00000000` |
| `SetCooperativeLevel(hwnd, 0x11)` | `0x00000000` |
| `EnumDisplayModes` | 8bpp=30 / 16bpp=30 / 24bpp=0 / 32bpp=30 |
| **`SetDisplayMode(640,480,8)`** | **`0x80004001 DDERR_UNSUPPORTED`** |
| `GetDisplayMode` | 3538×1920×32 |
| `CreateSurface(PRIMARY)` | `0x00000000` |
| `Lock` | `pitch=14152  bpp=32` |
| `SetDisplayMode(320,240,24)` | `0x80004001` |
| `RestoreDisplayMode` | `0x80004001` |

## 4. 游戏崩溃实测

| 文件 | 内容 |
|---|---|
| `out\p0-observe-ShuiHu_org.txt` | 窗口 1.1 s 出现（2830×1536），4.3 s 退出 `-1073741819`；事件日志 `0xc0000005` / `0x000243eb` |
| `out\p0-observe-ShuiHu.txt` | InMM 版同偏移同结果 |
| `out\p0-windows-org.txt` | 首次运行的窗口/进程快照 |

偏移换算：`0x243EB`（文件偏移 = RVA）+ `0x400000` = **VA `0x4243EB`**，落在 `FUN_004243E0`，
指令 `MOV ECX,dword ptr [EAX]`（`8B 08`），`EAX = DAT_0044A7CC = NULL`。

## 5. 反证：兼容性标记无效

- 对 `ShuiHu_org.exe` 设 `HKCU\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers` = `~ 640X480`
- 结果：2.8 s 崩溃，偏移**仍是 `0x243EB`**（分辨率不是问题，位深才是）
- 测试后已删除该键（读回为空）

## 6. 接口清单来源

- `out\ddraw-funcs\`：REA `decompile_all` 反编译 0x423900–0x424700 的 **28 个函数**（`decompile-index.json` 有索引）
- 统计方式：在这 28 个函数里检索全部 `(**(code **)(*obj + 0xNN))()` 间接调用 → 3 接口 15 方法（见报告 §2.1）

## 7. 复现命令

见 `doc\中间层可行性报告.md` §8。