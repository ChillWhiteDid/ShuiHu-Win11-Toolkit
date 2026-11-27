using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using System.IO;
using System.Windows;
using System.Windows.Media.Imaging;
using ShuiHuEdit.App.Infrastructure;
using ShuiHuEdit.App.Services;
using ShuiHuEdit.App.ViewModels.Map;
using ShuiHuEdit.Core;

namespace ShuiHuEdit.App.ViewModels
{
    /// <summary>
    /// 「关卡编辑」页的 ViewModel（P5/P6）：MAP 棋盘 + ACT 布阵。
    ///
    /// <para><b>职责边界</b>：本类只管「数据与状态」——载入 MAP/ACT/GRP/PAL/MAN、格与布阵字段的
    /// 内存改写、脏标记与变更清单、撤销/重做快照、图块板分页；画布渲染在 <c>Controls\MapCanvas</c>，
    /// 写入/恢复的确认对话框在 <c>Views\MapPage.xaml.cs</c>。数据只走 <c>ShuiHuEdit.Core</c>
    /// （<see cref="ShMap"/> / <see cref="ShAct"/> / <see cref="ShGrp"/> / <see cref="ShPal"/> / <see cref="ShMan"/>）。</para>
    ///
    /// <para><b>写入语义</b>（草图 §8.3）：干跑变更清单 → 用户确认 → MAP/ACT <b>各自</b>
    /// 备份 → 原子写 → 重读校验（由 Core <c>Write()</c> 完成）→ 从磁盘重载、清空撤销栈。</para>
    /// </summary>
    public sealed class MapPageViewModel : ObservableObject
    {
        /// <summary>撤销栈上限（整关快照：N03 约 16 KB/步，32 步 < 1 MB）。</summary>
        public const int UndoLimit = 32;

        /// <summary>图块板每页个数（8×8）。</summary>
        public const int PalettePageSize = 64;

        private readonly ObservableCollection<ActRowViewModel> _rows = new ObservableCollection<ActRowViewModel>();
        private readonly List<LevelSnapshot> _undoStack = new List<LevelSnapshot>();
        private readonly List<LevelSnapshot> _redoStack = new List<LevelSnapshot>();

        private PageContext _ctx;
        private MapLevelData _data;
        private ShMap _baseMap;          // 磁盘原始状态（算变更清单用）
        private ShAct _baseAct;
        private string _loadedMapName;
        private string _loadError = string.Empty;

        private ActRowViewModel _selectedRow;
        private int _curGx = -1;
        private int _curGy = -1;
        private int _curTileId;
        private int _curLayerCount;
        private int _curLayerZ;
        private string _hoverInfo = "格 —（把鼠标移到地图上）";
        private bool _showGrid = true;
        private double _zoom = 1.0;
        private int _changedCells;
        private int _changedFields;
        private int _changedRecords;
        private int _actCountDelta;
        private bool _batchOpen;

        private bool _paletteVisible;
        private int _paintTile;
        private string _paletteTab = "GROUND";
        private int _palettePage = 1;
        private TileThumb _selectedThumb;
        private readonly ObservableCollection<TileThumb> _paletteItems = new ObservableCollection<TileThumb>();

        private byte[] _copiedRecord;

        /// <summary>构造：准备下拉框选项（不载入数据）。</summary>
        public MapPageViewModel()
        {
            TeamChoices = new List<ChoiceItem>
            {
                new ChoiceItem { Id = 0, Text = "0 我方" },
                new ChoiceItem { Id = 1, Text = "1 中立" },
                new ChoiceItem { Id = 2, Text = "2 敌方" },
                new ChoiceItem { Id = 4, Text = "4 特殊" },
            };
            FacingChoices = new List<ChoiceItem>
            {
                new ChoiceItem { Id = 0, Text = "0 上" },
                new ChoiceItem { Id = 1, Text = "1 左" },
                new ChoiceItem { Id = 2, Text = "2 下" },
                new ChoiceItem { Id = 3, Text = "3 右" },
            };
            ActionChoices = new List<ChoiceItem>();
            string[] actNames =
            {
                "0 无（默认）", "1 攻击指定对象", "2 选技/确认目标", "3 移动后攻击", "4 到达判定",
                "5 移动到目标", "6 施放（特殊）", "7 待机/不可选", "8 未定", "9 新建对象（特殊）", "10 攻击变体",
            };
            for (int i = 0; i < actNames.Length; i++) ActionChoices.Add(new ChoiceItem { Id = i, Text = actNames[i] });
        }

        // ---------------------------------------------------------------- 事件

        /// <summary>数据或显示状态变了：页面据此刷新画布/按钮/状态栏。</summary>
        public event EventHandler Changed;

        /// <summary>请求把画布镜头移到当前格（选行 / 定位）。</summary>
        public event EventHandler FocusCellRequested;

        // ---------------------------------------------------------------- 只读属性

        /// <summary>当前关卡渲染数据（null = 未打开）。</summary>
        public MapLevelData Data { get { return _data; } }

        /// <summary>布阵记录行（DataGrid 数据源）。</summary>
        public ObservableCollection<ActRowViewModel> Rows { get { return _rows; } }

        /// <summary>是否已打开一张地图。</summary>
        public bool HasLevel { get { return _data != null && _data.Map != null; } }

        /// <summary>本关是否有 ACT（没有则布阵区只读）。</summary>
        public bool HasAct { get { return _data != null && _data.Act != null; } }

        /// <summary>是否选中了一条布阵记录。</summary>
        public bool HasSelection { get { return _selectedRow != null; } }

        /// <summary>是否有未落盘改动。</summary>
        public bool IsDirty { get { return _changedCells > 0 || _changedFields > 0 || _actCountDelta != 0; } }

        /// <summary>地图状态行（页头显示）。</summary>
        public string MapStatus
        {
            get
            {
                if (!HasLevel) return "MAP：未打开";
                string name = Path.GetFileName(_data.MapPath);
                return string.Format("MAP：{0} · {1}×{2} · {3} 条记录（格 {4} + 附加层 {5}）",
                    name, _data.Map.W, _data.Map.H, _data.Map.N, _data.Map.Cells, _data.Map.Layers);
            }
        }

        /// <summary>布阵状态行。</summary>
        public string ActStatus
        {
            get
            {
                if (!HasLevel) return "ACT：未打开";
                if (!HasAct) return "ACT：无同名 .ACT（布阵只读）";
                return string.Format("ACT：{0} · {1} 条记录",
                    Path.GetFileName(_data.ActPath), _data.Act.Count);
            }
        }

        /// <summary>资源缺失/降级提示（空串 = 全齐）。</summary>
        public string ResourceWarning
        {
            get
            {
                if (!HasLevel) return _loadError;
                return _data.Warning;
            }
        }

        /// <summary>脏标记摘要。</summary>
        public string DirtySummary
        {
            get
            {
                if (!HasLevel) return string.Empty;
                if (!IsDirty) return "✓ 无改动";
                var parts = new List<string>();
                if (_changedCells > 0) parts.Add("MAP " + _changedCells + " 格");
                if (_actCountDelta != 0) parts.Add("ACT 记录数 " + (_actCountDelta > 0 ? "+" : "") + _actCountDelta);
                else if (_changedRecords > 0) parts.Add("ACT " + _changedRecords + " 条 / " + _changedFields + " 字段");
                return "● 已改：" + string.Join(" · ", parts.ToArray());
            }
        }

        /// <summary>状态栏「上下文统计」：如「N03 36×54 · 布阵 72 条 · 已改 3 处」。</summary>
        public string ContextStatsText
        {
            get
            {
                if (!HasLevel) return string.IsNullOrEmpty(_loadError) ? "未打开关卡" : _loadError;
                string s = _data.MapName + " " + _data.Map.W + "×" + _data.Map.H;
                s += HasAct ? " · 布阵 " + _data.Act.Count + " 条" : " · 无 ACT";
                int k = _changedCells + _changedFields + Math.Abs(_actCountDelta);
                s += k > 0 ? " · 已改 " + k + " 处" : " · 无改动";
                return s;
            }
        }

        /// <summary>空状态/引导文案的可见性（VM 直接给 Visibility，省掉 WPF 转换器）。</summary>
        public Visibility EmptyVisibility
        {
            get { return HasLevel ? Visibility.Collapsed : Visibility.Visible; }
        }

        /// <summary>空状态文案。</summary>
        public string EmptyMessage
        {
            get
            {
                if (!string.IsNullOrEmpty(_loadError)) return _loadError;
                return "先在工具条选择「游戏目录」，再从「地图」下拉选择关卡；同名 .ACT 会自动配对。\n" +
                       "地图画布用 C# 自绘（GROUND.GRP + DEFAULT.PAL，46/23 菱形投影），\n" +
                       "左键单击选格 / 拖动平移，滚轮缩放（25%/100%/200%/400%）。";
            }
        }

        /// <summary>是否有未保存改动时不允许切换关卡（页面用对话框确认后可强制）。</summary>
        public bool CanSwitchLevel { get { return !IsDirty; } }

        // ---------------------------------------------------------------- 当前格 / 视图

        /// <summary>当前格 X（-1 = 无）。</summary>
        public int CurrentGx { get { return _curGx; } }

        /// <summary>当前格 Y（-1 = 无）。</summary>
        public int CurrentGy { get { return _curGy; } }

        /// <summary>当前格地面 tileId（1 基；0 = 空）。</summary>
        public int CurrentTileId { get { return _curTileId; } }

        /// <summary>当前格信息（画布左上 HUD）。</summary>
        public string CurrentCellInfo
        {
            get
            {
                if (!HasLevel) return "当前格：—";
                if (_curGx < 0 || _curGy < 0) return "当前格：—（左键点地图选格）";
                string s = string.Format("当前格 ({0},{1}) · 地面 tile {2}", _curGx, _curGy, _curTileId);
                if (_curLayerCount > 0) s += string.Format(" · 附加层 {0} 层 · 上层 z {1}", _curLayerCount, _curLayerZ);
                return s;
            }
        }

        /// <summary>鼠标悬停格信息（随鼠标刷新）。</summary>
        public string HoverInfo
        {
            get { return _hoverInfo; }
            private set { if (SetField(ref _hoverInfo, value)) RaisePropertyChanged("HoverInfo"); }
        }

        /// <summary>是否画菱形网格线。</summary>
        public bool ShowGrid
        {
            get { return _showGrid; }
            set
            {
                if (SetField(ref _showGrid, value))
                {
                    RaisePropertyChanged("ShowGrid");
                    RaiseChanged();
                }
            }
        }

        /// <summary>缩放档位（0.25 / 1 / 2 / 4）。</summary>
        public double Zoom
        {
            get { return _zoom; }
            set
            {
                double z = value;
                if (z <= 0) z = 1.0;
                if (SetField(ref _zoom, z))
                {
                    RaisePropertyChanged("Zoom");
                    RaisePropertyChanged("ZoomText");
                    RaiseChanged();
                }
            }
        }

        /// <summary>缩放显示文本。</summary>
        public string ZoomText
        {
            get
            {
                if (Math.Abs(_zoom - 0.25) < 1e-6) return "25%";
                return (_zoom * 100).ToString("0") + "%";
            }
        }

        // ---------------------------------------------------------------- 图块板（P6）

        /// <summary>图块板是否展开。</summary>
        public bool PaletteVisible
        {
            get { return _paletteVisible; }
            set
            {
                if (SetField(ref _paletteVisible, value))
                {
                    RaisePropertyChanged("PaletteVisible");
                    RaisePropertyChanged("PaletteVisibility");
                    RaiseChanged();
                }
            }
        }

        /// <summary>图块板可见性（绑定用）。</summary>
        public Visibility PaletteVisibility
        {
            get { return _paletteVisible ? Visibility.Visible : Visibility.Collapsed; }
        }

        /// <summary>当前图块板页签（GROUND / UPPER / GRID）。</summary>
        public string PaletteTab
        {
            get { return _paletteTab; }
        }

        /// <summary>图块板当前页列表。</summary>
        public ObservableCollection<TileThumb> PaletteItems { get { return _paletteItems; } }

        /// <summary>图块板当前页（1 基）。</summary>
        public int PalettePage
        {
            get { return _palettePage; }
        }

        /// <summary>图块板总页数。</summary>
        public int PalettePageCount
        {
            get
            {
                int total = PaletteTabTotal();
                return Math.Max(1, (total + PalettePageSize - 1) / PalettePageSize);
            }
        }

        /// <summary>图块板页脚信息。</summary>
        public string PaletteInfo
        {
            get
            {
                int total = PaletteTabTotal();
                string s = string.Format("{0} {1} 个 · 页 {2}/{3}", _paletteTab, total, _palettePage, PalettePageCount);
                if (_paletteTab == "GROUND")
                {
                    s += _paintTile > 0 ? " · 画笔 tile " + _paintTile + "（点画布涂格）" : " · 未选图块";
                }
                else
                {
                    s += " · 只读预览（v1 只编辑地面 tileId）";
                }
                return s;
            }
        }

        /// <summary>图块板当前选中项。</summary>
        public TileThumb SelectedThumb
        {
            get { return _selectedThumb; }
            set
            {
                if (SetField(ref _selectedThumb, value))
                {
                    if (value != null && _paletteTab == "GROUND")
                    {
                        _paintTile = value.TileId;
                    }
                    else
                    {
                        _paintTile = 0;
                    }
                    RaisePropertyChanged("PaintTile");
                    RaisePropertyChanged("PaintTileText");
                    RaisePropertyChanged("PaletteInfo");
                    RaiseChanged();
                }
            }
        }

        /// <summary>画笔 tileId（0 = 未选，此时左键拖动 = 平移）。</summary>
        public int PaintTile
        {
            get { return _paintTile; }
            set
            {
                int v = value < 0 ? 0 : value;
                if (SetField(ref _paintTile, v))
                {
                    RaisePropertyChanged("PaintTile");
                    RaisePropertyChanged("PaintTileText");
                    RaisePropertyChanged("PaletteInfo");
                    RaiseChanged();
                }
            }
        }

        /// <summary>画笔状态文本（工具条显示）。</summary>
        public string PaintTileText
        {
            get { return _paintTile > 0 ? "画笔 tile " + _paintTile + "（点画布涂格）" : "未选图块（单击=选格，拖动=平移）"; }
        }

        // ---------------------------------------------------------------- 布阵列表 / 表单

        /// <summary>选中的布阵记录行（DataGrid.SelectedItem 双向绑定）。</summary>
        public ActRowViewModel SelectedRow
        {
            get { return _selectedRow; }
            set
            {
                if (ReferenceEquals(_selectedRow, value)) return;
                _selectedRow = value;
                RaisePropertyChanged("SelectedRow");
                RaisePropertyChanged("HasSelection");
                if (value != null)
                {
                    SetCurrentCell(value.X, value.Y, true);
                    RaiseFocusCell();
                }
                RaiseChanged();
            }
        }

        /// <summary>队别下拉选项。</summary>
        public IList<ChoiceItem> TeamChoices { get; private set; }

        /// <summary>朝向下拉选项。</summary>
        public IList<ChoiceItem> FacingChoices { get; private set; }

        /// <summary>动作下拉选项。</summary>
        public IList<ChoiceItem> ActionChoices { get; private set; }

        // ---------------------------------------------------------------- 撤销 / 重做

        /// <summary>能否撤销。</summary>
        public bool CanUndo { get { return _undoStack.Count > 0 && HasLevel; } }

        /// <summary>能否重做。</summary>
        public bool CanRedo { get { return _redoStack.Count > 0 && HasLevel; } }

        /// <summary>撤销栈深度（状态栏提示用）。</summary>
        public string UndoText
        {
            get { return "撤销 (" + _undoStack.Count + "/" + UndoLimit + ")"; }
        }

        // ---------------------------------------------------------------- 载入

        /// <summary>注入页面上下文（由页面在 OnActivated 里调一次）。</summary>
        public void Attach(PageContext ctx)
        {
            _ctx = ctx;
        }

        /// <summary>
        /// 按当前壳选择（游戏目录 + 地图下拉）载入关卡；已载入同一张地图且不强制时直接返回。
        /// </summary>
        /// <returns>是否载入了新关卡。</returns>
        public bool LoadFromContext(bool force)
        {
            if (_ctx == null) { SetLoadError("页面上下文未初始化"); return false; }
            GameDirectoryService dir = _ctx.Dir;
            if (dir == null || !dir.IsValid) { SetLoadError("未选择游戏目录（工具条「游戏目录」）"); return false; }

            string name = dir.SelectedMapName;
            if (string.IsNullOrEmpty(name))
            {
                // 壳还没选择地图：优先用扫描到的第一张
                if (dir.MapNames.Count > 0) name = dir.MapNames[0];
            }
            if (string.IsNullOrEmpty(name)) { SetLoadError("游戏目录里没有 Map\\*.MAP"); return false; }

            // 同一张地图 + 同一个游戏目录：不重载（避免丢草稿）；目录/关卡任一变化都要重新载入
            if (!force && HasLevel &&
                string.Equals(_loadedMapName, name, StringComparison.OrdinalIgnoreCase) &&
                string.Equals(_data.GameDir, dir.Directory, StringComparison.OrdinalIgnoreCase)) return false;

            string mapPath = dir.SelectedMapPath(".MAP");
            if (mapPath == null)
            {
                mapPath = Path.Combine(dir.MapDirectory, name + ".MAP");
                if (!File.Exists(mapPath)) { SetLoadError("找不到地图文件：" + mapPath); return false; }
            }
            return LoadLevel(dir.Directory, name, mapPath);
        }

        /// <summary>从磁盘强制重读当前关卡（丢弃内存改动）并清空撤销栈。</summary>
        public bool ForceReload()
        {
            if (_data == null) return LoadFromContext(true);
            double keepZoom = _zoom;
            bool keepGrid = _showGrid;
            bool keepPalette = _paletteVisible;
            string gameDir = _data.GameDir;
            string mapName = _data.MapName;
            string mapPath = _data.MapPath;
            bool ok = LoadLevel(gameDir, mapName, mapPath);
            _zoom = keepZoom;
            _showGrid = keepGrid;
            _paletteVisible = keepPalette;
            RaisePropertyChanged("Zoom");
            RaisePropertyChanged("ZoomText");
            RaisePropertyChanged("ShowGrid");
            RaisePropertyChanged("PaletteVisible");
            RaisePropertyChanged("PaletteVisibility");
            return ok;
        }

        private bool LoadLevel(string gameDir, string mapName, string mapPath)
        {
            MapLevelData data;
            string error;
            int rc = MapLevelData.Load(gameDir, mapName, out data, out error);
            if (rc != 0)
            {
                SetLoadError(error);
                return false;
            }

            if (_data != null)
            {
                try { _data.Dispose(); }
                catch (Exception) { /* 释放失败不影响新数据 */ }
            }
            _data = data;
            _loadedMapName = mapName;
            _loadError = string.Empty;

            _baseMap = null;
            _baseAct = null;
            byte[] mapBytes = _data.Map.ToArray();
            if (mapBytes != null)
            {
                ShMap bm;
                if (ShMap.Adopt(out bm, mapBytes, _data.MapPath) == 0) _baseMap = bm;
            }
            if (_data.Act != null)
            {
                byte[] actBytes = _data.Act.ToArray();
                if (actBytes != null)
                {
                    ShAct ba;
                    if (ShAct.Adopt(out ba, actBytes, _data.ActPath) == 0) _baseAct = ba;
                }
            }

            _undoStack.Clear();
            _redoStack.Clear();
            _batchOpen = false;
            _copiedRecord = null;
            _selectedRow = null;
            _curGx = -1;
            _curGy = -1;
            _curTileId = 0;
            _curLayerCount = 0;
            _curLayerZ = 0;
            _changedCells = 0;
            _changedFields = 0;
            _changedRecords = 0;
            _actCountDelta = 0;

            RebuildRows();

            // 默认落在第一个有布阵记录/第一个有效格上，便于打开就有内容
            if (HasAct && _rows.Count > 0)
            {
                SelectedRow = _rows[0];
            }
            else if (HasLevel)
            {
                SetCurrentCell(0, 0, false);
            }

            _palettePage = 1;
            _selectedThumb = null;
            _paintTile = 0;
            RebuildPalette();
            RaiseAllLevelProps();
            RaiseChanged();
            return true;
        }

        private void SetLoadError(string error)
        {
            _loadError = error ?? string.Empty;
            if (_data != null)
            {
                try { _data.Dispose(); } catch (Exception) { }
            }
            _data = null;
            _baseMap = null;
            _baseAct = null;
            _loadedMapName = null;
            _rows.Clear();
            _undoStack.Clear();
            _redoStack.Clear();
            _curGx = -1;
            _curGy = -1;
            _changedCells = 0;
            _changedFields = 0;
            _changedRecords = 0;
            _actCountDelta = 0;
            RaiseAllLevelProps();
            RaiseChanged();
        }

        private void RaiseAllLevelProps()
        {
            RaisePropertyChanged("Data");
            RaisePropertyChanged("HasLevel");
            RaisePropertyChanged("HasAct");
            RaisePropertyChanged("HasSelection");
            RaisePropertyChanged("MapStatus");
            RaisePropertyChanged("ActStatus");
            RaisePropertyChanged("ResourceWarning");
            RaisePropertyChanged("DirtySummary");
            RaisePropertyChanged("ContextStatsText");
            RaisePropertyChanged("EmptyVisibility");
            RaisePropertyChanged("EmptyMessage");
            RaisePropertyChanged("CurrentCellInfo");
            RaisePropertyChanged("CanUndo");
            RaisePropertyChanged("CanRedo");
            RaisePropertyChanged("UndoText");
            RaisePropertyChanged("PaletteInfo");
            RaisePropertyChanged("PalettePageCount");
        }

        private void RebuildRows()
        {
            _rows.Clear();
            if (_data != null && _data.Act != null)
            {
                int maxX = _data.Map.W;
                int maxY = _data.Map.H;
                for (int i = 0; i < _data.Act.Count; i++)
                {
                    _rows.Add(new ActRowViewModel(_data.Act, i, maxX, maxY, PushUndoSnapshot, OnRowEdited));
                }
            }
        }

        private void OnRowEdited()
        {
            if (_selectedRow != null) SetCurrentCell(_selectedRow.X, _selectedRow.Y, false);
            RecomputeDirty();
            RaiseChanged();
        }

        // ---------------------------------------------------------------- 当前格

        /// <summary>设置当前格（越界自动忽略），可选把镜头移过去。</summary>
        public void SetCurrentCell(int gx, int gy, bool focus)
        {
            if (!HasLevel) return;
            if (gx < 0 || gy < 0 || gx >= _data.Map.W || gy >= _data.Map.H) return;
            _curGx = gx;
            _curGy = gy;
            _curTileId = _data.Map.Tile(gx, gy);
            _curLayerCount = _data.LayerCount(gx, gy);
            _curLayerZ = _curLayerCount > 0 ? _data.LayerZ(gx, gy, _curLayerCount - 1) : 0;
            RaisePropertyChanged("CurrentGx");
            RaisePropertyChanged("CurrentGy");
            RaisePropertyChanged("CurrentTileId");
            RaisePropertyChanged("CurrentCellInfo");
            if (focus) RaiseFocusCell();
            RaiseChanged();
        }

        /// <summary>鼠标悬停：只更新 HUD 文案，不改变当前格。</summary>
        public void OnCanvasHover(int gx, int gy)
        {
            if (!HasLevel || gx < 0 || gy < 0 || gx >= _data.Map.W || gy >= _data.Map.H)
            {
                HoverInfo = HasLevel ? "鼠标：—（离开地图）" : "格 —（把鼠标移到地图上）";
                return;
            }
            int tile = _data.Map.Tile(gx, gy);
            int layers = _data.LayerCount(gx, gy);
            int z = layers > 0 ? _data.LayerZ(gx, gy, layers - 1) : 0;
            HoverInfo = string.Format("鼠标格 ({0},{1}) · 地面 tile {2} · 附加层 {3} 层 · 上层 z {4}",
                gx, gy, tile, layers, z);
        }

        /// <summary>画布左键单击：设当前格；画笔模式下涂格；否则选中该格上的布阵单位。</summary>
        public void OnCanvasClick(int gx, int gy)
        {
            if (!HasLevel) return;
            if (_paintTile > 0)
            {
                PaintCell(gx, gy);
                return;
            }
            SetCurrentCell(gx, gy, false);
            ActRowViewModel hit = FindUnitAt(gx, gy);
            if (hit != null)
            {
                _selectedRow = hit;
                RaisePropertyChanged("SelectedRow");
                RaisePropertyChanged("HasSelection");
                RaiseFocusCell();
            }
        }

        /// <summary>画笔涂一格（画笔为 0 时什么都不做）。</summary>
        public void PaintCell(int gx, int gy)
        {
            if (!HasLevel || _paintTile <= 0) return;
            if (gx < 0 || gy < 0 || gx >= _data.Map.W || gy >= _data.Map.H) return;
            int old = _data.Map.Tile(gx, gy);
            if (old == _paintTile)
            {
                SetCurrentCell(gx, gy, false);
                return;
            }
            if (!_batchOpen) PushUndoSnapshot();
            _batchOpen = true;
            _data.Map.SetTile(gx, gy, _paintTile);
            SetCurrentCell(gx, gy, false);
            RecomputeDirty();
            RaisePropertyChanged("DirtySummary");
            RaisePropertyChanged("ContextStatsText");
            RaiseChanged();
        }

        /// <summary>结束一次连续涂格（鼠标松开时页面调用，避免拖动时压几百个撤销快照）。</summary>
        public void EndEditBatch()
        {
            if (_batchOpen)
            {
                _batchOpen = false;
                RaisePropertyChanged("CanUndo");
                RaisePropertyChanged("CanRedo");
                RaisePropertyChanged("UndoText");
            }
        }

        private ActRowViewModel FindUnitAt(int gx, int gy)
        {
            for (int i = 0; i < _rows.Count; i++)
            {
                if (_rows[i].X == gx && _rows[i].Y == gy) return _rows[i];
            }
            return null;
        }

        /// <summary>工具条「定位」：按输入的 X/Y 选格并把镜头移过去。</summary>
        public bool TryLocateCell(string xText, string yText, out string error)
        {
            error = null;
            if (!HasLevel) { error = "没有打开关卡"; return false; }
            int gx, gy;
            if (!int.TryParse((xText ?? string.Empty).Trim(), out gx) ||
                !int.TryParse((yText ?? string.Empty).Trim(), out gy))
            {
                error = "X / Y 必须是整数";
                return false;
            }
            if (gx < 0 || gx >= _data.Map.W || gy < 0 || gy >= _data.Map.H)
            {
                error = string.Format("坐标越界：本图 {0}×{1}（X 0..{2}、Y 0..{3}）",
                    _data.Map.W, _data.Map.H, _data.Map.W - 1, _data.Map.H - 1);
                return false;
            }
            SetCurrentCell(gx, gy, true);
            return true;
        }

        /// <summary>工具条「设置图块」：把输入的 tileId 写到当前格（脏标记 + 撤销快照）。</summary>
        public bool TryApplyTile(string tileText, out string error)
        {
            error = null;
            if (!HasLevel) { error = "没有打开关卡"; return false; }
            int tile;
            if (!int.TryParse((tileText ?? string.Empty).Trim(), out tile))
            {
                error = "tileId 必须是整数";
                return false;
            }
            int maxTile = _data.Ground != null ? _data.Ground.Count - 1 : ShMap.MaxTileHint;
            if (tile < 0 || tile > 65535)
            {
                error = "tileId 必须在 0..65535";
                return false;
            }
            if (tile > maxTile)
            {
                error = string.Format("tileId {0} 超出 GROUND.GRP 条目下标上限 {1}（0 基直接索引，0 = 空）",
                    tile, maxTile);
                return false;
            }
            if (_curGx < 0 || _curGy < 0)
            {
                error = "先用左键在地图上选一个格（或上面的「定位」）";
                return false;
            }
            if (_data.Map.Tile(_curGx, _curGy) == tile) return true;

            PushUndoSnapshot();
            _data.Map.SetTile(_curGx, _curGy, tile);
            SetCurrentCell(_curGx, _curGy, false);
            RecomputeDirty();
            RaisePropertyChanged("DirtySummary");
            RaisePropertyChanged("ContextStatsText");
            RaiseChanged();
            return true;
        }

        // ---------------------------------------------------------------- 撤销 / 重做 / 快照

        private sealed class LevelSnapshot
        {
            public byte[] Map;
            public byte[] Act;
        }

        private LevelSnapshot CaptureSnapshot()
        {
            if (_data == null || _data.Map == null) return null;
            return new LevelSnapshot
            {
                Map = _data.Map.ToArray(),
                Act = _data.Act != null ? _data.Act.ToArray() : null,
            };
        }

        /// <summary>为下一次改动压入一份整关快照（行编辑 / 设置图块 / 增删记录前调用）。</summary>
        private void PushUndoSnapshot()
        {
            LevelSnapshot snap = CaptureSnapshot();
            if (snap == null) return;
            _undoStack.Add(snap);
            if (_undoStack.Count > UndoLimit) _undoStack.RemoveAt(0);
            _redoStack.Clear();
            RaisePropertyChanged("CanUndo");
            RaisePropertyChanged("CanRedo");
            RaisePropertyChanged("UndoText");
        }

        /// <summary>撤销一步（整关快照灌回）。</summary>
        public bool Undo()
        {
            if (_undoStack.Count == 0 || !HasLevel) return false;
            LevelSnapshot snap = _undoStack[_undoStack.Count - 1];
            _undoStack.RemoveAt(_undoStack.Count - 1);
            LevelSnapshot current = CaptureSnapshot();
            if (current != null) _redoStack.Add(current);

            if (!RestoreSnapshot(snap)) return false;
            RaisePropertyChanged("CanUndo");
            RaisePropertyChanged("CanRedo");
            RaisePropertyChanged("UndoText");
            return true;
        }

        /// <summary>重做一步。</summary>
        public bool Redo()
        {
            if (_redoStack.Count == 0 || !HasLevel) return false;
            LevelSnapshot snap = _redoStack[_redoStack.Count - 1];
            _redoStack.RemoveAt(_redoStack.Count - 1);
            LevelSnapshot current = CaptureSnapshot();
            if (current != null) _undoStack.Add(current);

            if (!RestoreSnapshot(snap)) return false;
            RaisePropertyChanged("CanUndo");
            RaisePropertyChanged("CanRedo");
            RaisePropertyChanged("UndoText");
            return true;
        }

        private bool RestoreSnapshot(LevelSnapshot snap)
        {
            if (snap == null || _data == null || _data.Map == null) return false;
            int rc = _data.Map.AdoptFrom(snap.Map);
            if (rc != 0) return false;
            if (snap.Act != null && _data.Act != null)
            {
                rc = _data.Act.AdoptFrom(snap.Act);
                if (rc != 0) return false;
            }
            int keepGx = _curGx;
            int keepGy = _curGy;
            RebuildRows();
            _selectedRow = null;
            RaisePropertyChanged("SelectedRow");
            RaisePropertyChanged("HasSelection");
            if (keepGx >= 0 && keepGy >= 0) SetCurrentCell(keepGx, keepGy, false);
            RecomputeDirty();
            RaisePropertyChanged("DirtySummary");
            RaisePropertyChanged("ContextStatsText");
            RaiseChanged();
            return true;
        }

        // ---------------------------------------------------------------- 布阵增删 / 复制粘贴

        /// <summary>新增一条布阵记录（默认落在当前格 / 沿用选中记录的类型与队别）。</summary>
        public bool AddUnit(out string message)
        {
            message = null;
            if (!HasAct) { message = "本关没有同名 .ACT，布阵只读"; return false; }
            if (_data.Act.Count >= ShAct.Max) { message = "已到 ACT 记录数上限 255"; return false; }

            var rec = new byte[ShAct.Rec];
            int type = _selectedRow != null ? _selectedRow.Type : 3;
            int team = _selectedRow != null ? _selectedRow.Team : 2;
            int gx = _curGx >= 0 ? _curGx : 0;
            int gy = _curGy >= 0 ? _curGy : 0;
            ByteUtil.SetU16(rec, ActFields.Type, type & 0xFFFF);
            rec[ActFields.Team] = (byte)(team & 0xFF);
            ByteUtil.SetU16(rec, ActFields.X, gx & 0xFFFF);
            ByteUtil.SetU16(rec, ActFields.Y, gy & 0xFFFF);
            ByteUtil.SetU16(rec, ActFields.Level, 1);

            PushUndoSnapshot();
            int idx = _selectedRow != null ? _selectedRow.Index + 1 : _data.Act.Count;
            if (_data.Act.Insert(idx, rec) != 0) { message = "插入记录失败"; return false; }

            RebuildRows();
            SelectedRow = idx < _rows.Count ? _rows[idx] : null;
            RecomputeDirty();
            RaiseChanged();
            message = "已新增 1 条布阵记录（内存暂存，点工具条「写入地图」才落盘）";
            return true;
        }

        /// <summary>删除选中的布阵记录。</summary>
        public bool DeleteSelectedUnit(out string message)
        {
            message = null;
            if (!HasAct) { message = "本关没有同名 .ACT，布阵只读"; return false; }
            if (_selectedRow == null) { message = "先在表格里选中一条记录"; return false; }
            if (_data.Act.Count <= 1) { message = "只剩 1 条记录，Core 不允许把 ACT 清空"; return false; }

            int idx = _selectedRow.Index;
            PushUndoSnapshot();
            if (_data.Act.Delete(idx) != 0) { message = "删除记录失败"; return false; }
            RebuildRows();
            SelectedRow = _rows.Count > 0 ? _rows[Math.Min(idx, _rows.Count - 1)] : null;
            RecomputeDirty();
            RaiseChanged();
            message = "已删除记录 " + (idx + 1) + "（内存暂存）";
            return true;
        }

        /// <summary>复制选中的布阵记录到内存剪贴板。</summary>
        public bool CopySelectedUnit(out string message)
        {
            message = null;
            if (!HasAct) { message = "本关没有同名 .ACT，布阵只读"; return false; }
            if (_selectedRow == null) { message = "先在表格里选中一条记录"; return false; }
            _copiedRecord = _data.Act.GetRecord(_selectedRow.Index);
            if (_copiedRecord == null) { message = "复制失败"; return false; }
            message = "已复制记录 " + (_selectedRow.Index + 1) + "（内存剪贴板）";
            RaisePropertyChanged("PasteEnabled");
            RaiseChanged();
            return true;
        }

        /// <summary>能否粘贴（有内存剪贴板 + 有 ACT）。</summary>
        public bool PasteEnabled { get { return _copiedRecord != null && HasAct; } }

        /// <summary>把内存剪贴板里的记录插到选中记录之后（无选中则追加到末尾）。</summary>
        public bool PasteUnit(out string message)
        {
            message = null;
            if (!HasAct) { message = "本关没有同名 .ACT，布阵只读"; return false; }
            if (_copiedRecord == null) { message = "剪贴板为空（先「复制单位」）"; return false; }
            if (_data.Act.Count >= ShAct.Max) { message = "已到 ACT 记录数上限 255"; return false; }

            PushUndoSnapshot();
            int idx = _selectedRow != null ? _selectedRow.Index + 1 : _data.Act.Count;
            if (_data.Act.Insert(idx, _copiedRecord) != 0) { message = "粘贴失败"; return false; }
            RebuildRows();
            SelectedRow = idx < _rows.Count ? _rows[idx] : null;
            RecomputeDirty();
            RaiseChanged();
            message = "已在第 " + (idx + 1) + " 条处粘贴 1 条记录（内存暂存）";
            return true;
        }

        // ---------------------------------------------------------------- 脏标记 / 变更清单

        private void RecomputeDirty()
        {
            int cells = 0;
            int records = 0;
            int fields = 0;
            int actDelta = 0;

            if (HasLevel && _baseMap != null && _data.Map.W == _baseMap.W && _data.Map.H == _baseMap.H)
            {
                for (int y = 0; y < _data.Map.H; y++)
                {
                    for (int x = 0; x < _data.Map.W; x++)
                    {
                        if (_data.Map.Tile(x, y) != _baseMap.Tile(x, y)) cells++;
                    }
                }
            }

            if (HasAct && _baseAct != null)
            {
                if (_data.Act.Count != _baseAct.Count)
                {
                    actDelta = _data.Act.Count - _baseAct.Count;
                }
                else
                {
                    int n = _data.Act.Count;
                    for (int i = 0; i < n; i++)
                    {
                        bool recChanged = false;
                        for (int f = 0; f < ActFieldList.Length; f++)
                        {
                            ActFieldDef fd = ActFieldList[f];
                            if (_data.Act.Get(i, fd.Off, fd.Size) != _baseAct.Get(i, fd.Off, fd.Size))
                            {
                                fields++;
                                recChanged = true;
                            }
                        }
                        if (recChanged) records++;
                    }
                }
            }

            _changedCells = cells;
            _changedFields = fields;
            _changedRecords = records;
            _actCountDelta = actDelta;
            RaisePropertyChanged("IsDirty");
            RaisePropertyChanged("DirtySummary");
            RaisePropertyChanged("ContextStatsText");
            RaisePropertyChanged("CanSwitchLevel");
        }

        private struct ActFieldDef
        {
            public string Name;
            public int Off;
            public int Size;
        }

        private static readonly ActFieldDef[] ActFieldList =
        {
            new ActFieldDef { Name = "类型", Off = ActFields.Type, Size = 2 },
            new ActFieldDef { Name = "单位号", Off = ActFields.F2, Size = 2 },
            new ActFieldDef { Name = "朝向", Off = ActFields.F4, Size = 1 },
            new ActFieldDef { Name = "队别", Off = ActFields.Team, Size = 1 },
            new ActFieldDef { Name = "X", Off = ActFields.X, Size = 2 },
            new ActFieldDef { Name = "Y", Off = ActFields.Y, Size = 2 },
            new ActFieldDef { Name = "第三坐标", Off = ActFields.Fa, Size = 2 },
            new ActFieldDef { Name = "等级", Off = ActFields.Level, Size = 2 },
            new ActFieldDef { Name = "标志", Off = ActFields.Flag, Size = 1 },
            new ActFieldDef { Name = "动作", Off = ActFields.Action, Size = 1 },
            new ActFieldDef { Name = "关联对象", Off = ActFields.F10, Size = 2 },
            new ActFieldDef { Name = "目标坐标", Off = ActFields.F12, Size = 4 },
            new ActFieldDef { Name = "目标Z", Off = ActFields.F16, Size = 2 },
            new ActFieldDef { Name = "槽0", Off = ActFields.SlotOff(0), Size = 2 },
            new ActFieldDef { Name = "槽1", Off = ActFields.SlotOff(1), Size = 2 },
            new ActFieldDef { Name = "槽2", Off = ActFields.SlotOff(2), Size = 2 },
            new ActFieldDef { Name = "槽3", Off = ActFields.SlotOff(3), Size = 2 },
            new ActFieldDef { Name = "槽4", Off = ActFields.SlotOff(4), Size = 2 },
            new ActFieldDef { Name = "槽5", Off = ActFields.SlotOff(5), Size = 2 },
            new ActFieldDef { Name = "槽6", Off = ActFields.SlotOff(6), Size = 2 },
        };

        /// <summary>干跑变更清单（写入确认对话框里显示）。</summary>
        public List<string> BuildChangeLines(int maxLines)
        {
            var lines = new List<string>();
            if (!HasLevel)
            {
                lines.Add("（未打开关卡）");
                return lines;
            }
            RecomputeDirty();

            lines.Add("目标：MAP/ACT 都是游戏本体数据（改动对所有存档与新开局生效）");
            lines.Add(string.Empty);
            lines.Add("== 地图 MAP ==" );
            if (_changedCells == 0)
            {
                lines.Add("（无改动）");
            }
            else if (_baseMap != null && _data.Map.W == _baseMap.W && _data.Map.H == _baseMap.H)
            {
                bool truncated = false;
                for (int y = 0; y < _data.Map.H && !truncated; y++)
                {
                    for (int x = 0; x < _data.Map.W; x++)
                    {
                        int oldT = _baseMap.Tile(x, y);
                        int newT = _data.Map.Tile(x, y);
                        if (oldT == newT) continue;
                        lines.Add(string.Format("  格 ({0},{1}) 地面 tileId：{2} → {3}", x, y, oldT, newT));
                        if (lines.Count >= maxLines)
                        {
                            lines.Add("  …（变更过多，已截断，共 " + _changedCells + " 格）");
                            truncated = true;
                            break;
                        }
                    }
                }
            }

            lines.Add(string.Empty);
            lines.Add("== 布阵 ACT ==");
            if (_actCountDelta != 0)
            {
                lines.Add(string.Format("  记录数：{0} → {1}（增删 {2} 条）",
                    _baseAct == null ? 0 : _baseAct.Count, _data.Act == null ? 0 : _data.Act.Count, _actCountDelta));
            }
            else if (_changedRecords == 0)
            {
                lines.Add("（无改动）");
            }
            else
            {
                int printed = 0;
                bool truncated = false;
                for (int i = 0; i < _data.Act.Count && !truncated; i++)
                {
                    var diffs = new List<string>();
                    for (int f = 0; f < ActFieldList.Length; f++)
                    {
                        ActFieldDef fd = ActFieldList[f];
                        int oldV = _baseAct.Get(i, fd.Off, fd.Size);
                        int newV = _data.Act.Get(i, fd.Off, fd.Size);
                        if (oldV != newV) diffs.Add(fd.Name + " " + oldV + " → " + newV);
                    }
                    if (diffs.Count == 0) continue;
                    lines.Add(string.Format("  记录 {0}（类型 {1} 队 {2} ({3},{4})）：{5}",
                        i + 1,
                        _data.Act.Get(i, ActFields.Type, 2),
                        _data.Act.Get(i, ActFields.Team, 1),
                        _data.Act.Get(i, ActFields.X, 2),
                        _data.Act.Get(i, ActFields.Y, 2),
                        string.Join("，", diffs.ToArray())));
                    printed++;
                    if (lines.Count >= maxLines)
                    {
                        lines.Add("  …（变更过多，已截断，共 " + _changedRecords + " 条记录）");
                        truncated = true;
                    }
                }
                if (printed == 0) lines.Add("（无改动）");
            }
            return lines;
        }

        /// <summary>写入目标文件说明（确认对话框用）。</summary>
        public string BuildTargetFileText()
        {
            if (!HasLevel) return "（未打开关卡）";
            string s = "MAP：" + _data.MapPath;
            if (_changedFields > 0 || _actCountDelta != 0)
            {
                if (HasAct) s += "\nACT：" + _data.ActPath;
                else s += "\nACT：（本关没有 .ACT，布阵改动无法写入）";
            }
            return s;
        }

        /// <summary>
        /// 真正写盘：MAP / ACT 各自「备份 → 原子写 → 重读校验」（Core <c>Write()</c> 内完成），
        /// 成功后从磁盘重载并清空撤销栈。
        /// </summary>
        public bool WriteToDisk(out string message, out string backupText)
        {
            message = null;
            backupText = null;
            if (!HasLevel)
            {
                message = "没有打开关卡";
                return false;
            }
            RecomputeDirty();
            if (!IsDirty)
            {
                message = "没有需要写入的修改";
                return false;
            }

            var backups = new List<string>();
            bool mapWritten = false;
            bool actWritten = false;

            if (_changedCells > 0)
            {
                string bak;
                if (_data.Map.Backup(out bak) != 0)
                {
                    message = "MAP 备份失败，已中止（原文件未改动）";
                    return false;
                }
                backups.Add(bak);
                int rc = _data.Map.Write();
                if (rc != 0)
                {
                    message = "MAP 写入失败或写后校验不一致（Core 返回 " + rc + "）；备份：" + bak;
                    backupText = string.Join("\n", backups.ToArray());
                    return false;
                }
                mapWritten = true;
            }

            if (HasAct && (_changedFields > 0 || _actCountDelta != 0))
            {
                string bak;
                if (_data.Act.Backup(out bak) != 0)
                {
                    message = "ACT 备份失败" + (mapWritten ? "（注意：MAP 已写入成功）" : "，已中止（原文件未改动）");
                    backupText = string.Join("\n", backups.ToArray());
                    return false;
                }
                backups.Add(bak);
                int rc = _data.Act.Write();
                if (rc != 0)
                {
                    message = "ACT 写入失败或写后校验不一致（Core 返回 " + rc + "）" +
                              (mapWritten ? "；注意：MAP 已写入成功" : "") + "；备份：" + bak;
                    backupText = string.Join("\n", backups.ToArray());
                    return false;
                }
                actWritten = true;
            }

            backupText = backups.Count > 0 ? string.Join("\n", backups.ToArray()) : "（未产生备份）";

            // 写入成功：从磁盘重载（把基线推进到新文件内容）并清空撤销/重做
            ForceReload();
            message = "写入成功：" + (mapWritten ? "MAP " : "") + (actWritten ? "ACT" : "");
            if (mapWritten && !actWritten) message = "写入成功：MAP";
            if (!mapWritten && actWritten) message = "写入成功：ACT";
            return true;
        }

        // ---------------------------------------------------------------- 恢复备份

        /// <summary>备份目录（= 地图目录）。</summary>
        public string BackupDirectory
        {
            get
            {
                if (_data != null) return Path.GetDirectoryName(_data.MapPath) ?? string.Empty;
                if (_ctx != null) return _ctx.Dir.MapDirectory;
                return string.Empty;
            }
        }

        /// <summary>MAP 备份文件名通配（&lt;名&gt;.MAP_YYYYMMDD-HHMMSS.bak）。</summary>
        public string MapBackupPattern
        {
            get { return (_data != null ? _data.MapName : _loadedMapName ?? string.Empty) + ".MAP_*.bak"; }
        }

        /// <summary>ACT 备份文件名通配。</summary>
        public string ActBackupPattern
        {
            get { return (_data != null ? _data.MapName : _loadedMapName ?? string.Empty) + ".ACT_*.bak"; }
        }

        /// <summary>用一个 MAP 备份文件覆盖当前 MAP（覆盖前自动备份当前文件），成功后重载关卡。</summary>
        public bool RestoreMapFromBackup(string backupPath, out string message)
        {
            message = null;
            if (!HasLevel) { message = "没有打开关卡"; return false; }
            if (string.IsNullOrEmpty(backupPath) || !File.Exists(backupPath)) { message = "备份文件不存在"; return false; }

            ShMap bak;
            int rc = ShMap.Load(backupPath, out bak);
            if (rc != 0)
            {
                message = "该备份不是合法 MAP（Core 返回 " + rc + "）";
                return false;
            }

            ShMap adopted;
            rc = ShMap.Adopt(out adopted, bak.ToArray(), _data.MapPath);
            if (rc != 0) { message = "备份内容无法接管（Core 返回 " + rc + "）"; return false; }

            rc = adopted.Write();   // 内部：先备份当前文件 → 原子写 → 重读校验
            if (rc != 0)
            {
                message = "恢复写盘失败（Core 返回 " + rc + "，可能是备份失败或校验不一致）";
                return false;
            }
            message = "已用备份恢复 MAP：" + Path.GetFileName(backupPath);
            ForceReload();
            return true;
        }

        /// <summary>用一个 ACT 备份文件覆盖当前 ACT，成功后重载关卡。</summary>
        public bool RestoreActFromBackup(string backupPath, out string message)
        {
            message = null;
            if (!HasLevel) { message = "没有打开关卡"; return false; }
            if (string.IsNullOrEmpty(backupPath) || !File.Exists(backupPath)) { message = "备份文件不存在"; return false; }
            if (!HasAct) { message = "本关没有同名 .ACT，无法恢复"; return false; }

            ShAct bak;
            int rc = ShAct.Load(backupPath, out bak);
            if (rc != 0)
            {
                message = "该备份不是合法 ACT（Core 返回 " + rc + "）";
                return false;
            }

            ShAct adopted;
            rc = ShAct.Adopt(out adopted, bak.ToArray(), _data.ActPath);
            if (rc != 0) { message = "备份内容无法接管（Core 返回 " + rc + "）"; return false; }

            rc = adopted.Write();
            if (rc != 0)
            {
                message = "恢复写盘失败（Core 返回 " + rc + "，可能是备份失败或校验不一致）";
                return false;
            }
            message = "已用备份恢复 ACT：" + Path.GetFileName(backupPath);
            ForceReload();
            return true;
        }

        // ---------------------------------------------------------------- 图块板

        /// <summary>切换图块板页签（GROUND / UPPER / GRID）。</summary>
        public void SetPaletteTab(string tab)
        {
            if (tab != "GROUND" && tab != "UPPER" && tab != "GRID") return;
            if (_paletteTab == tab) return;
            _paletteTab = tab;
            _palettePage = 1;
            _selectedThumb = null;
            _paintTile = 0;
            RebuildPalette();
            RaisePropertyChanged("PaletteTab");
            RaisePropertyChanged("SelectedThumb");
            RaisePropertyChanged("PaintTile");
            RaisePropertyChanged("PaintTileText");
            RaisePropertyChanged("PaletteInfo");
            RaisePropertyChanged("PalettePage");
            RaisePropertyChanged("PalettePageCount");
            RaiseChanged();
        }

        /// <summary>图块板上一页。</summary>
        public void PalettePrevPage()
        {
            if (_palettePage > 1)
            {
                _palettePage--;
                RebuildPalette();
                RaisePropertyChanged("PalettePage");
                RaisePropertyChanged("PaletteInfo");
                RaiseChanged();
            }
        }

        /// <summary>图块板下一页。</summary>
        public void PaletteNextPage()
        {
            if (_palettePage < PalettePageCount)
            {
                _palettePage++;
                RebuildPalette();
                RaisePropertyChanged("PalettePage");
                RaisePropertyChanged("PaletteInfo");
                RaiseChanged();
            }
        }

        private int PaletteTabTotal()
        {
            if (_data == null) return 0;
            // 地面/上层图块在 MAP 里是 0 基直接索引（0 = 空），所以可选的 tileId 是 1..Count-1；
            // GRID 是光标图块库、不分 tileId 概念，直接按条目下标 0..Count-1 预览。
            if (_paletteTab == "UPPER") return _data.Upper != null ? Math.Max(0, _data.Upper.Count - 1) : 0;
            if (_paletteTab == "GRID") return _data.Grid != null ? _data.Grid.Count : 0;
            return _data.Ground != null ? Math.Max(0, _data.Ground.Count - 1) : 0;
        }

        private void RebuildPalette()
        {
            _paletteItems.Clear();
            if (_data == null) return;
            int total = PaletteTabTotal();
            int start = (_palettePage - 1) * PalettePageSize;
            int end = Math.Min(total, start + PalettePageSize);
            for (int i = start; i < end; i++)
            {
                GrpTile tile;
                int tileId;
                string label;
                if (_paletteTab == "GRID")
                {
                    tileId = i;
                    tile = _data.GetGridTile(i);
                    label = "GRID 条目 " + i;
                }
                else if (_paletteTab == "UPPER")
                {
                    tileId = i + 1;
                    tile = _data.GetUpperTile(tileId);
                    label = "UPPER tile " + tileId + "（只读预览）";
                }
                else
                {
                    tileId = i + 1;
                    tile = _data.GetGroundTile(tileId);
                    label = "GROUND tile " + tileId + "（点选后当画笔）";
                }

                BitmapSource bmp = tile != null ? tile.ToBitmap(_data.PaletteBgra) : null;
                _paletteItems.Add(new TileThumb
                {
                    TileId = tileId,
                    Label = label,
                    Image = bmp,
                });
            }
        }

        // ---------------------------------------------------------------- 状态刷新辅助

        private void RaiseChanged()
        {
            EventHandler h = Changed;
            if (h != null) h(this, EventArgs.Empty);
        }

        private void RaiseFocusCell()
        {
            EventHandler h = FocusCellRequested;
            if (h != null) h(this, EventArgs.Empty);
        }
    }

    /// <summary>图块板里的一格（缩略图 + tileId）。</summary>
    public sealed class TileThumb
    {
        /// <summary>tileId（1 基，和 MAP 记录里存的值一致）。</summary>
        public int TileId { get; set; }

        /// <summary>显示名（页签 + tileId）。</summary>
        public string Label { get; set; }

        /// <summary>缩略图（可能为 null = 解码失败）。</summary>
        public BitmapSource Image { get; set; }
    }
}