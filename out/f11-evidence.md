# F11 跳关在 Win11 中间层里失效 —— 排查记录（2026-11-26）

## 1. 结论（当前状态）

| 结论 | 等级 | 证据 |
|---|---|---|
| 用户按 F11 时，**WM_KEYDOWN(vk=0x7A) 确实到达游戏窗口**，并被中间层 wndproc 记录 | [观察] | `bin\shim.log`：`input: WM_KEYDOWN vk=0x7A lparam=0x00000001` ×3（真实 `keybd_event`，间隔 2 s） |
| 游戏**收到 F11 后画面完全不变**（未跳关） | [观察] | 关卡内截图前后 diff = **0.00%**（`out\shots\f2-before.png` / `f3-after.png`） |
| **不止 F11：整个键盘在中间层里都不生效** —— ESC / 右方向键 / 空格 同样 0% 变化 | [观察] | `k1-esc.png`/`k2-right.png`/`k3-space.png` 逐次 diff 均 0.00%；日志里三次 `WM_KEYDOWN` 都有（0x1B scan 0x01 / 0x27 scan 0x4D / 0x20 scan 0x39） |
| 鼠标能用，是因为游戏对 **鼠标窗口消息** 有处理路径；键盘没有窗口消息处理路径（WM_CHAR 除外，用于建角输名，由 shim 注入） | [推断] | 鼠标能点开「新遊戲／取回進度／確定」；键盘全灭；`FUN_00412780` 只特判 0x50/0x102/0x3B9 |
| 游戏键盘走 **DirectInput**（动态 `CoCreateInstance(CLSID_DirectInput)`，导入表看不出来） | [观察] | `FUN_0041FEC0`：CLSID `25E609E0-B259-11CF-BFC7-444553540000` / IID `89521360-AA8A-11CF-BFC7-444553540000`（DX3 一代），`Initialize(...,0x500)` |
| 键盘/鼠标的**每帧轮询函数在 Win11 上没被调用**（此前 Frida 实测 `FUN_0041FF90` 计数 0），所以 DirectInput 设备状态根本没被读 → 键盘无输入 | [推断] | 本轮键盘全灭 + 旧证据「鼠标轮询从不被调用」；待做：`get_call_graph 0x41FF90` backward 找调用者与门控 |
| F11 的跳关逻辑在**键盘被消费的那条链**里（不是 WM_KEYDOWN 直接处理） | [推断] | F11 消息到了但无反应；若走消息路径应生效 |
| 全库搜不到 `VK_F11(0x7A)` 立即数比较（`push 0x7A`/`cmp eax,0x7A`/`cmp dword[esp+8],0x7A` 全 0 命中） | [观察] | REA `search_bytes` 多次 0 匹配 → F11 不是按虚拟键号硬编码判断 |
| 消息表里 WM_KEYDOWN 只有一个处理函数 `FUN_00404590`（`0x43B5CF` 消息表首项），其体只做**重建 DirectInput 设备**（`FUN_0041FEC0`）后调基类，不处理任何键 | [观察] | REA 读 `0x43B5CF` 消息表 + 反编译 `0x404590` |

**一句话**：不是 F11 单独丢了，是**中间层里键盘整体没有输入通路**；F11 只是用户唯一会用的键，所以先被发现。

## 2. 复现步骤（已验证）

1. 中间层正常启动，等片头结束（约 110 s）到标题；
2. **必须用真实鼠标**（`SetCursorPos` + `mouse_event`；PostMessage 合成点击无效 —— 见 §4）点「新遊戲」→ 建角界面默认名「武龍」→ 点「確定」→ 进第 1 关；
3. 右键 ×8 推完开场旁白（右键是游戏自身的 0xF10D，正常生效）；
4. 真实键盘按 F11（`keybd_event(0x7A,0,0)`）：日志有 `WM_KEYDOWN vk=0x7A`，画面 0% 变化；
5. 再按 ESC / → / 空格：同样 0% 变化。

## 3. 关键地址（VA，ShuiHu.org，sha256 f892318b…）

- `0x43B5CF`：窗口类消息表，首项 `{0x100, 0,0,0, sig=9, pfn=0x404590}`
- `0x404590` → `FUN_0041FEC0(&DAT_00448900, hInstance)`：**重建 DirectInput + 建鼠标/键盘设备**（`FUN_0041FD00`=SysMouse `0x43D830`、`FUN_0041FDE0`=SysKeyboard `0x43D840`）
- `0x43D800`：`c_dfDIMouse` 数据格式；`0x43D850`=CLSID_DirectInput；`0x43D860`=IID_IDirectInput(DX3)
- 输入管理器 `DAT_00448900`（队列/光标/事件，见项目既有记忆）
- `FUN_0041FF90`：游戏自带鼠标轮询（虚函数）——Win11 上从未被调用（旧 Frida 证据）

## 4. 本次新踩到的坑（重要，影响以后所有自动化）

1. **PostMessage 合成鼠标点击对「存档列表」无效**：标题菜单能靠 shim 光标同步生效，但存档对话框的命中测试用的不是同一份坐标（点第一行会被当成“点外面”而关闭列表）。**要驱动游戏必须用真实输入**：`SetCursorPos` + `mouse_event`（可选带扫描码的 `keybd_event`）。
2. **打印窗口截图**：`PrintWindow(hwnd, hdc, 2)` 得到的是**含标题栏的窗口内容按客户区尺寸裁切**，所以「PNG 坐标 → 客户区坐标」要 **y−28、x−4**，再 ÷2 才是 640×480 游戏坐标。标题栏高度随 DPI 变，别写死。
3. **截图为 0% 差异时先怀疑“是不是同一张”**：`PrintWindow` 对已退出/最小化窗口会返回坏矩形或旧内容；本次多次 0% 里只有关卡内那几张是真 0%。

## 5. 下一步（续跑清单）

1. `get_call_graph 0x41FF90 backward` 找鼠标/键盘轮询的调用者，看是哪个条件没满足（线程没起 / 标志没置 / 定时器没装）；
2. 若轮询挂在**输入线程**上：查 `FUN_004205B0` 创建的线程在 Win11 上是否起来（CreateThread 返回值/线程数）；
3. 若轮询只是被一个全局标志挡住：在 shim 里置位即可让键盘（含 F11）原生恢复；
4. 若轮询根本依赖 DirectInput 事件对象：考虑在 shim 里**挂钩 CLSID_DirectInput**（与 ddraw 同一手法）提供键盘状态垫片，在 `GetDeviceState` 返回的 256 字节里伪造 F11 位（DIK_F11 = 0x57），或直接让真实设备可用；
5. 回归：改完先用本文件的 §2 步骤验证 F11 跳关，再验证普通按键（ESC/方向/空格）与鼠标，避免“修好键盘带坏鼠标”。
## 6. 根因定位（2026-11-26 第二轮，REA 静态 + 中间层运行时探针）

### 6.1 输入线程与设备全都存在

| 观测 | 值 | 说明 |
|---|---|---|
| 输入管理器 | `DAT_00448900` | 建对象时 `FUN_004205B0`（InitInstance `0x4122EA` 调用）→ `FUN_00420510` 用 `FUN_00435aff` 创建线程 `0x4202A0` |
| 线程句柄 | `mgr+0x2C` 非空 | 线程确实启动 |
| DirectInput 对象 | `mgr+0` 非空 | `CoCreateInstance` 成功 |
| 鼠标设备 | `mgr+4` 非空 | `FUN_0041FD00` 创建，`GUID_SysMouse=0x43D830` |
| 键盘设备 | `mgr+8` 非空 | `FUN_0041FDE0` 创建，`GUID_SysKeyboard=0x43D840` |
| 事件对象 | `0x448BB0/0x448BB4/0x448BB8` 是 **MFC CEvent 对象指针**，其 `+4` 内核句柄 `0xEC/0xF0/0xF4` 全部 `GetHandleInformation` 有效 | 线程等待的 3 个事件没问题 |

### 6.2 真正的原因：键盘设备从未被 Acquire

中间层内探针（shim 直接调用设备 vtable）实测：

```
diag-kbd: device not acquired (gds=0x8007000C); shim Acquire hr=0x80070005
```

- `GetDeviceState(256)` → **0x8007000C = DIERR_NOTACQUIRED**（设备没被 Acquire）
- `Acquire()` → **0x80070005 = E_ACCESSDENIED**（前台独占优先级限制）
- 输入线程 `0x4202A0` 的循环是：`WaitForMultipleObjects(3 个 CEvent)` → 返回 1 调 `FUN_004201A0`（**键盘 GetDeviceData**）→ 返回 0 调 `FUN_0041FF90`（鼠标）；`FUN_004201A0` 里 `GetDeviceData`（vtable+0x28）失败（未 Acquire）就直接 return，**所以键盘事件永远进不了队列**。
- 键盘事件入队后走 `this+0x3C = 修饰键状态 | DAT_00446204/0x446368[事件类型]` → `FUN_0041FF40`（环形队列），与鼠标 0xF10C/0xF10D 同一队列。

### 6.3 协作级别（从代码直接读出）

`FUN_0041FD00`（鼠标）与 `FUN_0041FDE0`（键盘）里都是：

```asm
push 0x6          ; DISCL_NONEXCLUSIVE(2) | DISCL_FOREGROUND(4)
push <hwnd>
push <device>
call [vtable+0x34]   ; SetCooperativeLevel
```

**是前台独占级 → 窗口不在前台时 Acquire 必失败（0x80070005）**。原版在 Win98 里靠某次窗口激活/焦点回调去 Acquire；中间层里窗口被 shim 换成带边框窗口、激活时序变了，Acquire 那一步没成功，之后再没有激活事件 → 键盘永久 NOTACQUIRED。

[推断] 这解释了两点：① 鼠标还能用（鼠标不依赖 DInput 轮询，shim 直接同步 `mgr+0x40/0x44` 并由游戏窗口消息路径产生 0xF10C）；② F11/ESC/方向/空格 全灭。

### 6.4 本轮新增的实验性代码（默认关闭，不改变正常行为）

| ini 键 | 默认 | 作用 |
|---|---|---|
| `diag` | 0 | 每 2s 打印输入管理器/设备/事件/线程状态，并尝试读键盘设备（诊断用） |
| `kbd_fix` | 0 | 实验性的“补 Acquire”：窗口在前台时每 500ms 对键盘/鼠标设备调一次 `Acquire` |
| （无） | — | WM_KEYDOWN/UP/SYSKEYDOWN 现在无条件写 shim.log（便于确认按键到达） |

**警告**：`kbd_fix=1` 在本机实测会导致游戏 **0xC0000005 崩溃**（Acquire 与输入线程并发操作 DInput 设备不安全，或 SetCooperativeLevel 的 hwnd 不匹配时设备状态异常）——因此默认关闭，只作诊断。`diag=1` 里也有一次 Acquire 尝试，同理只用于排查。

### 6.5 下一步（精确到地址）

1. **找游戏自己的 Acquire 调用点**：在 `0x41F000–0x421000` 区间搜 `call dword ptr [reg+0x1C]`（Acquire 槽 7）；确认它挂在哪个消息/回调上（候选：`FUN_00404590` 的 WM_KEYDOWN 重建输入、`0x404600` 区域的消息处理）。
2. 若该回调在中间层里根本没触发：**shim 在窗口建立后主动向游戏窗口 PostMessage 一条能触发它的消息**（例如 `WM_ACTIVATE(0x6)` / `WM_SETFOCUS`），让游戏自己 Acquire，而不是 shim 直接碰设备（避免 6.4 的崩溃）。
3. 若 Acquire 仍失败：检查 SetCooperativeLevel 传入的 hwnd 是否等于实际窗口（在中间层里用探针记录该 hwnd）；必要时 shim 用**正确的 hwnd 重设协作级**后再让游戏 Acquire（注意线程安全，需在游戏主线程的消息回调里做）。
4. 兜底方案仍是：shim 挂钩 `CLSID_DirectInput`，给 `GetDeviceState` 提供键盘状态垫片（F11 = DIK 0x57）。
## 7. 最终修复：F11 = 消息 → 事件码 0x145 注入（2026-11-26，已实测）

### 7.1 关键数据（REA 静态取证）

- 键盘扫描码→游戏事件码映射表 **`0x446204`**（另一套 `0x446368` 为带修饰键版本）：
  `0x446204 + 0x57*4 = 0x446360` 处读出 **`0x00000145`** → **F11（DIK 0x57）对应游戏事件码 `0x145`**；
  相邻 0x58 读得 `0x146`。
- 每帧 tick `FUN_00401C60` 里 **事件 `0x145` → `FUN_00401500`（载入/换关）**。
- 事件入队函数 `FUN_00420290(mgr, code)`（thiscall，特征 `8B 44 24 04 89 41 3C`）——中间层的 WM_CHAR 输入已经在用它。

### 7.2 实现（src\shim.c，约 20 行）

窗口消息路径（不依赖 DirectInput）：

```c
case WM_KEYDOWN:
    if ((wp & 0xFF) == 0x7A && g_in_ready && !(lp & 0x40000000)) {   /* F11、忽略自动重复 */
        void *script = *(void **)(g_in_base + (0x448198 - 0x400000));
        int lvl = script ? (int)*(unsigned short *)((BYTE *)script + 0x0A) : -1;
        if (now - last_f11 > 300 && lvl >= 0) {          /* 300ms 去抖；只在已载入关卡时生效 */
            input_enqueue(0x00000145u);                  /* 等价原版按 F11 → 换关 */
        }
    }
    break;
```

另外保留了一条「让游戏自己 Acquire DInput」的保险（见 §6.4/§7.4）：窗口重新变成前台时，shim 向游戏窗口补投一条
`WM_ACTIVATE(WA_ACTIVE)`，游戏自己的 `0x404600` 处理体会调 `FUN_00420370` → 对鼠标/键盘设备 `Acquire`。
实测补投后 `GetDeviceState` 从 `0x8007000C` 变成 **0**（设备已 acquire）。

### 7.3 实测（默认配置，diag=0）

流程：启动 → 片头 118 s → 激活窗口 → 新遊戲 → 確定 → 第 1 关 → 右键 x10 推旁白 → 真实键盘 F11。

| 观测 | 结果 |
|---|---|
| shim.log | `input: F11 -> enqueue game event 0x145 (跳关, level=1)`；下一次 `level=3` |
| 游戏内部 | `DAT_00448BAC = 0x00000145`；script level **1 → 3 → 4** |
| 画面 | 第 1 关（山道/旁白）→ 第 3 关（城镇，左侧商店菜单：酒店/武器店/打鐵鋪/藥鋪/當鋪/系統選項/離開），**逐像素差异 89.87%** |
| 稳定性 | 进程存活，无 0xC0000005 |

截图证据：`out\shots\ff-level.png`（第 1 关）、`ff-before.png`、`ff-after.png`（跳关后）。

### 7.4 仍未解决 / 边界

- **其它键盘键仍无效**：设备虽然被 acquire（`GetDeviceState` 成功、能读到 F11 按下位），但游戏输入线程
  `0x4202A0` 的 DirectInput 分支（`FUN_004201A0` 的 `GetDeviceData`）**没有把数据送进队列**（实测按键期间
  `DAT_00448BAC` 不出现对应事件码）。所以本次只保证 F11（走窗口消息注入）。
- F11 在**未载入关卡**（标题/片头）时被忽略（`F11 ignored (no level loaded)`），避免在标题画面误触发换关。
- 连按 F11 的换关有 3–4 s 过场；过场期间再按可能只生效一次（`script` 指针短暂为空）。

### 7.5 改动文件

- `src\shim.c`：F11 注入、WM_ACTIVATE 日志、`input_kick_activate()`、`diag`/`kbd_fix`（后两者默认关，仅诊断）。
- 运行时配置 `bin\shim.ini` **无需新增键**（`diag`/`kbd_fix` 缺省 0）。