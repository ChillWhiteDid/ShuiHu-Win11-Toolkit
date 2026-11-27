# 变更记录

本文件记录各版本的变化。版本号与 git tag、GitHub Release 标题保持一致。

## v1.0（2026-11-27）首个可玩版本

首个对外发布版本：原版《水浒传之梁山好汉》（1999，Win9x）在 Windows 11 上**不改 EXE、不装驱动**直接可玩。

### 新增

- **中间层 DLL**（`bin\ShuiHuDDraw.dll`，随 Release 便携包提供预编译版本，无需编译）：
  COM 层替身接管 `CLSID_DirectDraw`，假装 8bpp 显示模式设置成功，把游戏的 640×480 8bpp 索引缓冲 + 调色板转成 32bpp 画到窗口上。
- **窗口**：普通可拖动 Windows 窗口、2× 整数放大、DPI 感知；片头 AVI 放大铺满窗口。
- **输入**：
  - 鼠标左右键、光标映射；修复右键「一次点击产生两次事件」。
  - **F11 跳关**：在关卡内按 F11 切换到下一关（标题/片头忽略），等价原版行为。
  - 建角界面可输入名字。
- **BGM 播放**（接管 CD-Audio MCI）：音源优先级 **CD 镜像（`*.cue`+`*.bin`）> MP3（`TrackNN.mp3`）> 静音**；CD 镜像字节序自动检测（小端直读 / 大端交换）。
- **兼容性补丁**：游戏自身堆越界 bug（`data\*.att` 装载）内存补丁，避免 NT 堆上崩溃。
- **安装 / 接管（默认临时）**：
  - **临时模式（默认）**：`start-game.bat` / `start-game.ps1` 在启动前写注册表，游戏退出后由隐藏的清理进程自动删除并恢复原状——接管只在游戏运行期间存在；异常退出的残留会在下次启动时自动清理。
  - **常驻模式（可选）**：`install.bat` / `install.ps1` 装一次，之后可直接双击游戏 exe；`uninstall.bat` / `uninstall.ps1` 还原。
  - **只写 32 位注册表视图**（`HKCU\Software\Classes\Wow6432Node\CLSID\…`）：32 位 DLL 写进 64 位视图会让 64 位程序加载失败，因此不写。
  - 日志只对白名单进程开启，避免其它 32 位程序加载本 DLL 时截断游戏日志。
  - 只写 `HKCU`，免管理员；备份原注册值，可完整还原系统 `ddraw.dll`。
- **便携包**：解压即用，含使用说明与双击入口（`start-game.bat` / `install.bat` / `uninstall.bat`）；`install.ps1` 支持 `-Dll` / `-GameDir`，`start-game.ps1` 支持 `-GameDir` / `-Persist` / `-Wait`。

### 已知限制

- 除 F11 外的其它键盘键（ESC / 方向键 / 空格）在中间层里仍无效：游戏键盘走 DirectInput，设备在 Win11 下始终 `NOTACQUIRED`（详见 `doc\中间层说明.md` §八）。
- 存档 / 商店 / 战斗等游戏内系统为原版行为，中间层不做修改。
- 原版游戏本体与音乐为第三方版权，**不随包分发**，需自备合法副本。
- 仅支持 Windows 11 64 位 + Windows PowerShell 5.1；32 位 Windows 未验证。

### 升级 / 卸载

- 升级：用新包覆盖旧包目录即可（临时模式无需重装；常驻模式需重跑 `install.bat`，注册表路径以新目录为准）。
- 卸载：临时模式 **无需操作**（游戏退出即自动清理）；常驻模式运行 `uninstall.bat`，或手动删除
  `HKCU\Software\Classes\Wow6432Node\CLSID\{D7B70EE0-4340-11CF-B063-0020AFC2CD35}`
  （旧版本可能另有 64 位视图 `HKCU\Software\Classes\CLSID\{…}`，`uninstall.bat` 会一并删除）。

### 证据与细节

- 实现原理 / 输入链路 / BGM / 排障：`doc\中间层说明.md`
- BGM 与 F11 的完整取证：`doc\BGM与F11验收证据.md`
- 与原版逐字节基线：`out\baseline-sha256.txt`（530 文件 SHA-256）