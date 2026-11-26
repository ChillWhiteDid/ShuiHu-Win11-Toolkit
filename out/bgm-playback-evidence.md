# BGM 播放实现与验收（2026-11-26）

> 目标：原版 `ShuiHu.exe`（CD 原版，未打 InMM 补丁）在 Win11 下直接播 BGM，不用 InMM、不改 exe。
> 结论 [观察]：已实现并实测通过 —— 中间层接管 CD-Audio MCI，音源优先级 **CD 镜像 > MP3 > 静音**。

## 1. 做法

原版游戏播 BGM 的调用链（`mci_log=1` 实测）：`MCI_OPEN(devtype=0x204 CD-Audio)` → `MCI_SET(fmt=TMSF=0xA)` →
`MCI_PLAY(from=TMSF(轨号,0,0,0), to=TMSF(轨号+1,…), MCI_NOTIFY)`；Win11 上没有音频 CD → `MCI_PLAY` 返回 262（`MCIERR_HARDWARE`）。

中间层在 exe 的 `WINMM!mciSendCommandA` IAT 上接管（`src\shim.c`）：

| 音源 | 判定 | 播放方式 |
|---|---|---|
| ① CD 镜像 | `out\game\Music\*.cue` + cue 里 `FILE` 指向的 `*.bin` 存在 | 按 cue 的 `TRACK/INDEX 01` 算每条音轨的扇区区间，从 bin 流式读 2352 B/扇区 PCM（44.1k/16bit/立体声，CD-DA 大端 → 逐字节对换成小端）→ `waveOut` 4 缓冲播放 |
| ② MP3 | 没有可用 cue/bin，但 `Music\TrackNN.mp3` 存在 | 交给系统 MCI `mpegvideo` 播（系统解码器可用） |
| ③ 静音 | 两者都没有 | 返回 262（与原版无光盘行为一致，不阻塞游戏） |

MCI 消息覆盖：`OPEN`（伪设备号 0xB1D0）、`SET`（时间格式）、`PLAY`（FROM/TO/NOTIFY）、`STOP`、`PAUSE`、`SEEK`、`CLOSE`、`STATUS`（LENGTH/POSITION/MODE/NUMBER_OF_TRACKS/CURRENT_TRACK/READY/…）、`GETDEVCAPS`。

配置：`bin\shim.ini` 新增 **`bgm=1`**（默认开；`0` = 完全不管 MCI，回到系统原行为）。
`bgm=1` 时 **跳过 InMM 的 IAT 补丁**（两者都改 WINMM 导入，不能同时生效）；`inmm` 键保留为旧方案开关。

## 2. 实测（2026-11-26，`out\game\Music` 同时放了 CD1.bin/CD1.cue 与 23 首 mp3）

| 场景 | 日志关键行 | 设备音频峰值 | 进程 |
|---|---|---|---|
| A：CD+MP3 都在（应优先 CD） | `bgm: source=CD bin='…\Music\CD1.bin' (399879 扇区, 25 轨)`<br>`bgm: CD 播放 轨2 (257689..266312 扇区, 114973 ms)` | **100.00%** | 存活 |
| B：只留 MP3 | `bgm: source=MP3 dir='…\Music'`<br>`bgm: MP3 播放 轨2 (115044 ms) '…\Music\Track02.mp3'` | **84.60%** | 存活 |
| C：Music 整个移走 | `bgm: 没有找到 Music\*.cue+*.bin 或 Music\TrackNN.mp3 → 不播放 BGM`<br>`bgm: 无音源 → MCIERR_HARDWARE(262)，静音` | **0.00%** | 存活 |
| D：自然流程（skip_intro=0，等片头 112 s 到标题） | `bgm: source=CD …`<br>`bgm: MCI_OPEN CD-Audio 已接管`<br>`bgm: CD 播放 轨2 (257689..266312 扇区, 114973 ms)`（进程启动后 +112.3 s，正好片头结束） | **100.00%** | 存活（150 s 冒烟 15/15） |

峰值由 `tools\audio-peak.ps1`（默认输出设备会话峰值）采样，>0 即证明真的在出声。

## 3. 字节序（重要修正：本 CD1.bin 的音频是**小端**，不能交换）

**教训 [观察]**：CD-DA 标准是**大端**，但本工程的 `CD1.bin` 是**重建镜像**，音频段实际是**小端 PCM**。
最初实现按「标准 CD 假设」无条件大端→小端交换 → 实测用户听到的全是**沙沙声**（白噪声）。
离线统计（轨 2，跳过开头 0.30 s 静音后取 2 秒）：

| 读法 | peak | rms | mean abs(diff)/rms |
|---|---|---|---|
| 按小端直读（正确） | ~22037 | ~3900 | **0.61**（音乐：相邻样点连续） |
| 按大端读（错） | 32768 | ~13800 | **0.84~1.06**（噪声） |

⇒ **小端直读**才是音乐。实现改成**自动检测**（`bgm_detect_swap()`）：从轨起点向后扫到第一个「有声音」的 8 KB 窗口
（轨起点可能有静音前导，实测轨 2 约 0.30 s），分别按小端/大端算 `mean|Δ|/rms`，取更平滑（更像音乐）的一种；
两种读法差异 <20% 或都太安静时继续往后找，最后兜底「小端直读」。
`bin\shim.ini` 新增 `bgm_swap`：`auto`（默认）/ `0` 强制小端直读 / `1` 强制大端交换（给真·大端 CD 镜像用）。

> **用户实测反馈（2026-11-26）**：CD 文件在 → 沙沙声；移走 CD 改走 MP3 → 音乐正常。原因就是本节问题。
> 修复后日志：`CD 字节序检测 -> 小端直读 (窗口 12, rms_le=3923 rms_be=13817 平滑度 le=0.61 be=0.84)`，峰值 52.33%。
## 4. 踩坑记录

1. **MCI 别名是「线程作用域」**：在游戏主线程 `mciSendStringA("open … alias bgmmp3")` 之后，从自己创建的工作线程 `status bgmmp3 mode` 返回 **263（MCIERR_INVALID_DEVICE_NAME）**。最初用它做「播完检测」，结果 300ms 就误判播完 → 发 `MM_MCINOTIFY` → 游戏立刻重开重播（实测 300ms 一轮的 OPEN/CLOSE 抖动）。修法：MP3 改为主线程开/停、不做工作线程轮询（游戏本来就只在切场景时 CLOSE/OPEN）。
2. **MP3 快速切歌要重试**：游戏会在一帧内 `CLOSE` → `OPEN` 同一文件，`mciSendStringA` 偶尔返回失败 → 加了 4 次 ×80ms 重试 + 先清残留 alias。
3. **CD 播放要按 cue 而不是猜**：`CD1.bin` 第 1 轨是数据轨（0:00–57:15），音轨 2 从扇区 257,689 起；不读 cue 无法知道边界。

## 5. 已知限制 / 未验证

- [未知] **跨轨切换**：实测只到标题（轨 2）；进关卡后 `music.ini` 曲目号 → 轨号（2..24）的切换逻辑未实机验证（需要能操控进关卡）。
- [观察] CD 轨播完（约 115 s）时会向游戏窗口发 `MM_MCINOTIFY`；MP3 不发（游戏当前不查询 MCI 状态，实测无影响）。
- [未知] 音量/声道：直出 `waveOut`，没有独立音量控制；CD 与 MP3 响度不同（100% vs 84.6% 峰值）。
- 音乐文件**不入代码仓库**（第三方版权；`.gitignore` 已排除 `out\game\`）。
- `Music\` 里若只有 `*.bin` 没有 `*.cue`，当前不播（无法定位音轨）；请把 cue 一起放入。
- 轨起点可能有静音前导（本镜像轨 2 约 0.30 s）；这是镜像内容，不是播放问题。
