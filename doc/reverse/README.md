# doc\reverse\ —— 逆向资料（迁自 `ShuiHu-Re`）

本目录是《水浒传之梁山好汉》（`ShuiHu.org`）的逆向分析资料，**只读参考**，不是产品代码。
迁移依据：`doc\编辑器重制与整合方案.md` §10（U8 已定案）。

## 目录

| 目录 | 内容 | 用途 |
|---|---|---|
| `core\`（3 份 / 560 KB） | `ShuiHu-分析报告.md`（唯一权威分析报告，464 KB）、`开发说明.md`（旧编辑器开发规格）、`ShuiHu-分析报告-错误模式与整改.md`（报告写作规范） | 数据格式的**唯一依据**；编辑器 C# 重写时逐节对照 |
| `topics\`（18 份 / 853 KB） | PAB 脚本 / PANEL 压缩 / 字体 / 战斗系统 / 战斗结算 / 数值升级 / 技能与朝向 / 技能动作与防御 / 中立行为 / UI 层 / 动画时钟 / 商店窗口 / 单位绘制排查 / Win11 重实现规格 / 实现审阅 / 自定关卡与自定人物可行性 / 原版关卡顺序 | 按主题查证 |
| `evidence\`（9 个 / 260 KB） | `probe_stats.sav`（golden 主样本）、`probe_skill*.sav`（7 个隐藏技实验样本）、`probe_crit99_20261111.png`（Win98 实机证据） | golden / 单元测试的**唯一样本存放处** |
| `archive_reference\`（21 份 / 253 KB） | 历史参考脚本/解码器/草图（2026-11-28 P0 增补）：17 个解析脚本 + `panel-decode.py` / `font-dump.py` + 旧 UI 草图 2 个 | 报告/专题里点名的参考实现；只读、**不进构建链** |

## 规则

1. **样本只有这一份**：测试代码用相对路径引用 `doc\reverse\evidence\`，不在 `editor\` 下另存副本（同一文件两处存在 → 改一处忘另一处）。
2. **不改原文**：这些是历史取证记录，结论若有更新，写在 `doc\editor\` 或代码注释里并注明「与报告 §x 不一致，原因…」。
3. **不做索引**：本目录不进 README 索引（方案 §10 的「临时文档」约定同样适用于逆向资料）。
4. **参考脚本只读**：历史 `.ps1` / `.py` 与旧 UI 草图在 `archive_reference\`，只读、**不进构建链**；正文里的 `ShuiHu-Re\...` 均为历史路径注记。

## 迁入清单与不迁清单（依据 §10）

- **迁入**：3 份 core + 18 份 topics + 9 个证据样本，合计约 **1.62 MB**。
- **2026-11-28 P0 增补**：17 个顶层脚本 + `panel-decode.py` / `font-dump.py` + `design\` 2 个草图（合计 **259,044 B / 21 份**）→ `archive_reference\`，只读、不进构建链；SHA-256 见该目录 `README.md`。
- **不迁**（约 30 MB）：`归档\`（60 份历史快照，约 19 MB）、`out\` 产物（CSV/PNG/JSON/PATCHED）、`tools\panel-out|font-out` 证据图、`目录盘点与清理建议.md`、`技能平衡表.md|csv`，以及**用户明确决定不迁的 `报告审读清单.md`**；P1（产物与证据图，约 6.56 MB）按 2026-11-28 决定不迁，在归档包内。

## 证据样本 SHA-256（迁入时核对）

| 文件 | SHA-256 |
|---|---|
| `probe_stats.sav` | `1A75708FC9A94EEEB9B4AF63439452B3BCAC5ED842B01E8AA0B1A905B7F865D2` |
| `probe_skill.sav` | `4E3DC1BAC3DF3B575B989B304CF4108493AE608743421C994469C3CAED2B6ED0` |
| `probe_skill_1.sav` | `C50DE369B4D4F821738FFBA59447AB17320282249D1254BE148754234D2E04CF` |
| `probe_skill_2.sav` | `1DAF90C3660CFA61E820893EF4D7D2461E54D1F4E9F80EF601C09BE558DC70B3` |
| `probe_skill_3.sav` | `0A855CEFEA8EC447F7A3C16F18E5A85F73FEA13B734838FEF63947A5A9931DDD` |
| `probe_skill_A.sav` | `441CD2974EC98D929B87A3E8B30DC661E4B460C0FF008B7A01A90551F6A6DE50` |
| `probe_skill_B.sav` | `BCBE58602E1E2C915A4924824DC55F9721488F18B8B4474304667D6DD4DC846C` |
| `probe_skill_C.sav` | `0990C454F148F1D851D49DEFA07EB8ABF88E8526C9FDFC3FE1E2752AA1D371A5` |
| `probe_crit99_20261111.png` | `689C862435A38E824AD473ADA1F0D409C4509D6AE2C022ABCBF7DF38DC8FD261` |

> 来源：`WorkingDir\ShuiHu\ShuiHu-Re\`（2026-11-27 迁入 28 个文件；2026-11-28 补迁 P0 参考脚本到 `archive_reference\`）。原目录已于 **2026-11-28 归档**（打包为 zip 后删除原目录）；历史快照与 P1 产物从归档包取，本仓库不再依赖旧目录。