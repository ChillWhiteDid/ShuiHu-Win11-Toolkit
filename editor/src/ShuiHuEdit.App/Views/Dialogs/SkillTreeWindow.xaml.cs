using System;
using System.Windows;
using System.Windows.Input;
using ShuiHuEdit.App.ViewModels.Human;
using ShuiHuEdit.Core;

namespace ShuiHuEdit.App.Views.Dialogs
{
    /// <summary>
    /// 技能树子窗（草图 §5）：显示某职业的全部 58 B 技能子项与 51 B 记录里 7 个技能槽，
    /// 允许修改数值（不增删条数，隐藏技标志可改）。
    ///
    /// <para>只改内存（与人物页共用一个 <see cref="ShHuman"/> 实例），通过 <c>onChanged</c> 回调提示人物页刷新；
    /// 落盘在人物页的「写入人物表」（草图 §5.7：应用 = 只写主窗内存，落盘仍在主窗）。</para>
    /// </summary>
    public partial class SkillTreeWindow : Window
    {
        private readonly SkillTreeViewModel _vm;

        /// <summary>供 XAML 设计器使用（运行期由下面的构造函数创建）。</summary>
        public SkillTreeWindow()
        {
            InitializeComponent();
        }

        /// <param name="human">已载入的职业表（子窗直接改它的内存）。</param>
        /// <param name="cls">职业 id（0..71）。</param>
        /// <param name="onChanged">任一字段改动后的回调（人物页刷新摘要/脏标记用）。</param>
        public SkillTreeWindow(ShHuman human, int cls, Action onChanged)
            : this()
        {
            _vm = new SkillTreeViewModel(human, cls, onChanged);
            DataContext = _vm;
        }

        /// <summary>子窗的 ViewModel（供页面在关闭后复核状态）。</summary>
        public SkillTreeViewModel ViewModel { get { return _vm; } }

        private void OnCloseClick(object sender, RoutedEventArgs e)
        {
            Close();
        }

        /// <summary>整条导入：选源职业 / 源技能，把其 58 B 整条覆盖到当前选中技能。</summary>
        private void OnImportClick(object sender, RoutedEventArgs e)
        {
            if (_vm == null || !_vm.HasSelection)
            {
                MessageBox.Show("请先选择要被覆盖的目标技能。", "ShuiHuEdit — 整条导入",
                    MessageBoxButton.OK, MessageBoxImage.Information);
                return;
            }

            var dlg = new SkillImportWindow(_vm.Human, _vm.ClassIndex, _vm.SelectedIndex, _vm.SelectedInfo)
            {
                Owner = this
            };
            if (dlg.ShowDialog() != true) return;

            if (!_vm.ImportFrom(dlg.SourceClass, dlg.SourceSkillIndex))
            {
                MessageBox.Show("导入失败（源技能参数非法）。", "ShuiHuEdit — 整条导入",
                    MessageBoxButton.OK, MessageBoxImage.Warning);
            }
        }

        private void OnResetClick(object sender, RoutedEventArgs e)
        {
            if (_vm == null) return;
            if (_vm.ChangedCount == 0)
            {
                MessageBox.Show("本窗还没有修改。", "ShuiHuEdit — 技能树",
                    MessageBoxButton.OK, MessageBoxImage.Information);
                return;
            }
            _vm.ResetWindowEdits();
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