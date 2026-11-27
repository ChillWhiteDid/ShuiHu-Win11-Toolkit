using System.ComponentModel;
using System.Windows;
using System.Windows.Input;
using ShuiHuEdit.App.Infrastructure;
using ShuiHuEdit.App.ViewModels;
using ShuiHuEdit.App.Views.Dialogs;

namespace ShuiHuEdit.App.Views
{
    /// <summary>
    /// 人物编辑页（P5）：HUMAN.HUM 的 72 个职业基础值 / 成长率 + 技能树子窗（草图 §13.4）。
    ///
    /// <para>本类只做四件事：懒建 <see cref="HumanPageViewModel"/>（壳在构造后才 <c>Attach</c> 上下文）、
    /// 同步脏标记与上下文统计、把工具条/页内按钮转成 ViewModel 调用、按需打开技能树子窗。</para>
    /// </summary>
    public partial class HumanPage : PageBase
    {
        private HumanPageViewModel _vm;

        public HumanPage()
        {
            InitializeComponent();
        }

        public override string Title { get { return "人物编辑"; } }

        public override string Subtitle { get { return "HUMAN.HUM · 72 个职业的基础值 / 成长率（游戏本体数据）"; } }

        /// <summary>人物编辑页可写（改游戏本体职业表）。</summary>
        public override bool CanWrite { get { return true; } }

        public override string WriteLabel { get { return "写入人物表"; } }

        private HumanPageViewModel Vm
        {
            get
            {
                if (_vm != null) return _vm;
                if (Ctx == null) return null;
                _vm = new HumanPageViewModel(Ctx);
                _vm.PropertyChanged += OnVmPropertyChanged;
                DataContext = _vm;
                return _vm;
            }
        }

        public override void OnActivated()
        {
            base.OnActivated();
            HumanPageViewModel vm = Vm;
            if (vm == null) return;
            vm.EnsureLoaded();
            SyncFromVm();
        }

        public override void OnDirectoryChanged()
        {
            HumanPageViewModel vm = Vm;
            if (vm == null) return;
            vm.OnDirectoryChanged();
            SyncFromVm();
        }

        public override void Reload()
        {
            HumanPageViewModel vm = Vm;
            if (vm == null) return;
            vm.ReloadFromDisk();
            SyncFromVm();
        }

        public override bool RequestWrite()
        {
            HumanPageViewModel vm = Vm;
            if (vm == null) return false;
            bool ok = vm.RequestWrite(Window.GetWindow(this));
            SyncFromVm();
            return ok;
        }

        public override bool RequestRestore()
        {
            HumanPageViewModel vm = Vm;
            if (vm == null) return false;
            bool ok = vm.RequestRestore(Window.GetWindow(this));
            SyncFromVm();
            return ok;
        }

        private void OnVmPropertyChanged(object sender, PropertyChangedEventArgs e)
        {
            if (e.PropertyName == "IsDirty" || e.PropertyName == "ContextStatusText") SyncFromVm();
        }

        private void SyncFromVm()
        {
            if (_vm == null) return;
            IsDirty = _vm.IsDirty;
            SetContextStatus(_vm.ContextStatusText);
        }

        // ------------------------------------------------------------ 页内按钮

        /// <summary>「人物技能表…」：打开技能树子窗（模态）。子窗只改内存，落盘仍走本页「写入人物表」。</summary>
        private void OnSkillTreeClick(object sender, RoutedEventArgs e)
        {
            HumanPageViewModel vm = Vm;
            if (vm == null || vm.Human == null || vm.SelectedProfessionId < 0)
            {
                MessageBox.Show("请先在左侧选一个职业。", "ShuiHuEdit — 人物技能表",
                    MessageBoxButton.OK, MessageBoxImage.Information);
                return;
            }

            var win = new SkillTreeWindow(vm.Human, vm.SelectedProfessionId, vm.OnExternalSkillEdit)
            {
                Owner = Window.GetWindow(this)
            };
            win.ShowDialog();
            vm.OnExternalSkillEdit();
            SyncFromVm();
        }

        private void OnWriteClick(object sender, RoutedEventArgs e)
        {
            RequestWrite();
        }

        private void OnRestoreClick(object sender, RoutedEventArgs e)
        {
            RequestRestore();
        }

        private void OnReloadClick(object sender, RoutedEventArgs e)
        {
            Reload();
        }

        /// <summary>字段输入框里按回车 = 失焦提交。</summary>
        private void OnFieldKeyDown(object sender, KeyEventArgs e)
        {
            if (e.Key != Key.Enter) return;
            var element = sender as UIElement;
            if (element == null) return;
            element.MoveFocus(new TraversalRequest(FocusNavigationDirection.Next));
            e.Handled = true;
        }
    }
}