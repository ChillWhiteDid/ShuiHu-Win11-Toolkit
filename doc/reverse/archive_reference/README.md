# archive_reference —— 历史参考实现（迁自 `ShuiHu-Re`）

本目录是 2026-11-28 从 `ShuiHu\ShuiHu-Re\` **P0 增补迁移**过来的历史参考脚本/解码器/草图，
用于让 `doc\reverse\` 里的报告与专题（以及 `doccheck` 之类的文档工具）在旧目录归档后仍有可查的参考实现。

## 规则

1. **只读参考，不进构建链**：`build\*.bat` / `editor\*.sln` / 测试 / golden 均不依赖本目录；不要把它当产品代码（新编辑器的数据层已是 C# 重写）。
2. **不改原文**：文件内容保持迁入时的字节原样；发现结论有更新时，写在 `doc\editor\` 并注明出处，不要回改这里的脚本或 `doc\reverse\` 原文。
3. **历史工具可能有旧口径**：例如 `render-map.py` 用旧投影系数 45（后续定案是 46），不能拿它的输出当像素基准；`export-font.py` 依赖 Pillow（本机未装）。
4. **产物不在这里**：`out\` 的 CSV/PNG 与 `tools\panel-out|font-out` 证据图（P1）按 2026-11-28 决定未迁，仍在原 `ShuiHu-Re` 目录中（归档动作暂缓）。

## 文件清单（`SHA-256` 为迁入时核对值）

| 文件 | 字节 | SHA-256 | 迁自 |
|---|---:|---|---|
| `demo-patch-goods.ps1` | 1840 | `9F956E30BE3A1476F362647AC4C667579246320885DA3BF21AA6914FAC6792D6` | `ShuiHu-Re/demo-patch-goods.ps1` |
| `demo-patch-map.ps1` | 2045 | `A73CA54B1F7F31D9E8F5786684660F3EB499CA5F89643B98F390F626346127B4` | `ShuiHu-Re/demo-patch-map.ps1` |
| `doccheck.ps1` | 7186 | `87416F7723781DE12F7993BB1A1548777D6BD2AA6F5A769901BA1321CDE6FEFE` | `ShuiHu-Re/doccheck.ps1` |
| `draw_mockup.py` | 6399 | `2BCDF681D3E67C7984B3AAFCF3533B7B187662CEDFEBB69F91AEBA5309A4CA2A` | `ShuiHu-Re/design/draw_mockup.py` |
| `export-font.py` | 6120 | `0638BE026E56D3CD17238CF2C52F7D6FB2337A184DB7EB07A09ADA3E8FB7891A` | `ShuiHu-Re/export-font.py` |
| `export-images.ps1` | 2842 | `154FA99AF67225378272003AED72EB3C0000DF006CE9458BD47088647145AA63` | `ShuiHu-Re/export-images.ps1` |
| `font-dump.py` | 19096 | `6DBAC614A8C8E250590385598FCEE90CB278EBCB3C46F9FFB5EA047CEF8955A8` | `ShuiHu-Re/tools/font-dump.py` |
| `human-map-check.py` | 5871 | `1199C698658ACF30647BA8F4F242E829491658A658C806C6E78E732792D4F51E` | `ShuiHu-Re/human-map-check.py` |
| `image-fmt.ps1` | 4775 | `A35773880C4B5FD3182969EF440E37985049DD2C6C7DF6F3C9BDEFDE8DA735CE` | `ShuiHu-Re/image-fmt.ps1` |
| `map-fmt.ps1` | 8845 | `AE6B6FDA9DDD7FC718440F52EA2DCB5F6AE92C1501B048C98812F9F0C5A3A53C` | `ShuiHu-Re/map-fmt.ps1` |
| `pab-parse.py` | 13690 | `FDB7B63640A49A5340319C9C918F63C11CD7112B0DAA038D99595C9C74E0037D` | `ShuiHu-Re/pab-parse.py` |
| `panel-decode.py` | 20902 | `A268DE28EAD420B0F014E7B4A31FB25E1969B2AF88DD17F2BB9D231E2F737B8A` | `ShuiHu-Re/tools/panel-decode.py` |
| `parse-map.ps1` | 8393 | `0A3458B73443AF176E9E1EF48B7E6907FFA4F178ADB65ACA0562F22B348A7928` | `ShuiHu-Re/parse-map.ps1` |
| `parse-shuihu.ps1` | 3976 | `B975AA8027D17F6F561205FB661BFBCBA9C876386116A939A1F2500A0F36D99E` | `ShuiHu-Re/parse-shuihu.ps1` |
| `render-map.py` | 4554 | `B3E9E171431CAA827548CD35F2C20EE170FF135F44AD3B4C517BB8FAE86C0DFF` | `ShuiHu-Re/render-map.py` |
| `save-edit.py` | 3973 | `BB2059B70C71705F2DDEB6F80699720574B88C0A13D34548511273D397F2FE72` | `ShuiHu-Re/save-edit.py` |
| `save-parse.py` | 4823 | `9FF42BD3B5C13392C78F53532473B85B8471580397C67A28905EC42BA50BBDE3` | `ShuiHu-Re/save-parse.py` |
| `save-records.py` | 4139 | `B0987FCBB0E80F5CA102B5F0F64802DC319DECAFD7583E89B0F46F3793D73B4C` | `ShuiHu-Re/save-records.py` |
| `shuihu-fmt.ps1` | 9129 | `582021889A7F011B6AF264387A47ECEA29AD88C150CBF61E740FF2902077DFF2` | `ShuiHu-Re/shuihu-fmt.ps1` |
| `skill-balance.py` | 8760 | `42D9F16D38E751C9F77058D74089B015AB5982DB28D5A03DFB60ED34A1AB55BC` | `ShuiHu-Re/skill-balance.py` |
| `程序示意草图.png` | 111686 | `6728A1D26D644EF4A689F20F732C27E17CBA67E3C4490C8764FF5A76161CCF90` | `ShuiHu-Re/design/程序示意草图.png` |

## 来源与归档状态

- 来源：`C:\Users\songw\Documents\Repository\REA\ShuiHu\ShuiHu-Re\`（迁移前 211 文件 / 33.00 MiB）。
- 2026-11-28 曾生成三项目压缩归档包（含 `ShuiHu-Re` 全部文件，实测通过）；后按用户决定删除归档目录、归档动作暂缓，原 `ShuiHu-Re` 目录保留。
- 原 `ShuiHu-Re` 目录当前仍保留（待最终删除确认）；**本目录是脚本/科考参考物的工作副本**，不需要再回旧目录找这些文件。

## 未迁项（2026-11-28 决定）

- P1（`out\` 产物 18 个 + `tools\panel-out|font-out` 证据图 29 张，约 6.56 MiB）：**不做**，需要时从归档包取。
- `归档\` 60 份历史快照、`报告审读清单.md`、`技能平衡表.md/.csv`、`目录盘点与清理建议.md`：不迁。
