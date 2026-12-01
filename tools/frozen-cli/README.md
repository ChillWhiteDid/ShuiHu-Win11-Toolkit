# frozen-cli —— golden 对拍用的冻结旧 CLI（只读）

来源：`REA\WorkingDir\ShuiHu\shuihu-edit\bin\`（编辑器 V2.3，git HEAD `24f2780` / 2026-11-15）
复制日期：2026-11-28（`shuihu-edit` 归档前 P0 冻结；原仓库已于 2026-11-28 归档）

| 文件 | 字节 | SHA-256 |
|---|---:|---|
| `shuihu-edit-CLI.exe` | 109056 | `E5FB30A3DB5D7EEA2421298B4BAE28BD69878DBBC71E400A3E155F64F01E353F` |
| `shuihu-edit-CLI-mingw.exe` | 206148 | `571F99D44A5961008257A219D39FD16CD2966831A88D6735AA9AB5AC4A5ECAD0` |

规则：
1. **只读参照**，不修改、不替换；`tools\editor-golden.ps1` 的默认 `-OldCli` 首选本目录。
2. 未归档的检出里，脚本找不到本副本时回退旧路径 `..\shuihu-edit\bin\shuihu-edit-CLI.exe`。
3. 这是旧 Win32 编辑器的冻结产物，只用于 golden 对拍；新编辑器（`editor\`，C#）的命令表面与它兼容。
4. 原 `shuihu-edit` 仓库已于 2026-11-28 归档并删除；需要源码/历史时从归档包取。
