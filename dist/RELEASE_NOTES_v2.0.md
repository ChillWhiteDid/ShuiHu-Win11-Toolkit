# v2.0 — 新增「改游戏」：存档 / 数据编辑器

> 发布日期：2026-11-27
> 上一版：v1.0（2026-11-27，首个可玩版本）
> 便携包：`ShuiHu-Win11-Layer-v2.0.zip`（中间层 + 编辑器 + 启动脚本 + 文档）

## 本版新增

**《水浒传之梁山好汉》存档/数据编辑器**（`.NET Framework 4.8 + WPF`，绿色版，免安装、免注册表、免管理员）：

| 页面 | 能改什么 | 文件 |
|---|---|---|
| 存档 | 角色等级 / 生命 / 气力 / 攻防命中敏捷必杀 / 经验 / 移动、7 个装备槽、金钱、当前关卡、隐藏技解锁 | `Save\*.sav` |
| 道具 | 200 件道具的攻/防/敏/必杀/移动/体力/气力 + 说明查看 | `Data\GOODS.DAB` |
| 人物编辑 | 72 个职业的基础值 / 成长率，每个职业的技能数值（技能树子窗） | `Data\HUMAN.HUM` |
| 关卡编辑 | 地图格子图块（tileId）、布阵（单位类型/队别/坐标/等级/动作/朝向）、撤销重做、图块板 | `Map\*.MAP` + `*.ACT` |

**使用方式**：解压便携包 → 把原版游戏放进 `game\` → 双击 **`start-editor.bat`**（自动把包内 `game\` 当游戏目录）；
跑游戏仍是 `start-game.bat`，两个入口各管各的。

**安全设计**：所有写入都走「干跑预览 → 确认 → 自动备份 → 写临时文件 → 替换 → 重读校验」；
存档备份在 `Save\backup_save\`，本体数据备份为同目录 `*.bak`；「恢复…」可列出全部备份并预览后回滚。
游戏运行中改存档会被游戏内存存档覆盖、改 `Data`/`Map` 需重启游戏生效——编辑器只做非阻塞提示，不阻止保存。

## 兼容性

- **数据格式与旧版 Win32 编辑器 V2.3 逐字节兼容**：旧 CLI 与新 CLI 由 golden 对拍（55 条严格用例）保证「同一输入 + 同一操作 = 同一 SHA-256」。
- 中间层（`ShuiHuDDraw.dll`）行为不变；版本号随包升到 2.0（`bin\shim.log` 首行为 `=== ShuiHu Win11 Layer v2.0 shim loaded ... ===`）。
- 需要 .NET Framework 4.8（Win10 1903+ / Win11 自带，无需安装）。

## 便携包内容

```
ShuiHu-Win11-Layer-v2.0\
├─ start-game.bat / start-game.ps1          跑游戏（临时接管 DirectDraw）
├─ start-editor.bat / start-editor.ps1      改存档（四页编辑器）
├─ install.bat / uninstall.bat              常驻注册 / 卸载（可选）
├─ bin\ShuiHuDDraw.dll + shim.ini           中间层
├─ editor\ShuiHuEdit.exe + Core.dll         编辑器（net48 WPF）
├─ doc\ 使用说明.md / 编辑器使用说明.md / 中间层说明.md / BGM与F11验收证据.md
├─ game\                                    把原版游戏文件放这里（不含本体与音乐）
└─ VERSION.txt / build-info.txt / README.md / LICENSE
```

## 校验

`dist\SHA256SUMS.txt` 含 zip、`bin/ShuiHuDDraw.dll`、`editor/ShuiHuEdit.exe`、`editor/ShuiHuEdit.Core.dll` 的 SHA-256。

## 已知限制

- 关卡编辑页的 **UPPER/GRID 图块板只读**（改附加层链条需要数据层新 API，留待后续）；地图单位画站立帧（不做动画）。
- 存档/道具/人物页为字段级编辑，无多选批量编辑（方案既定 v1 范围）。
- 编辑器只按 1920×1080 设计（按用户要求不做 1366×768 降级）；高 DPI 下等比放大。