using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using ShuiHuEdit.App.ViewModels;
using ShuiHuEdit.App.Views;

namespace ShuiHuEdit.App
{
    /// <summary>
    /// 无人值守自检（P4 起每个阶段都要能跑）：
    /// <code>
    /// ShuiHuEdit.exe --smoke [--game &lt;游戏目录&gt;] [--out &lt;png路径&gt;] [--page &lt;页面名&gt;]
    /// </code>
    /// 做的事：建壳 → 依次导航全部页面（验证 XAML/主题/页面实例化）→ 切到指定页 →
    /// 用 <see cref="RenderTargetBitmap"/> 离屏渲染一张 PNG（不依赖真实屏幕/不抓屏）→ 写日志 → 退出码 0/1。
    /// </summary>
    public static class SmokeRunner
    {
        /// <summary>参数里是否带 --smoke。</summary>
        public static bool IsSmoke(string[] args)
        {
            if (args == null) return false;
            foreach (string a in args)
            {
                if (string.Equals(a, "--smoke", StringComparison.OrdinalIgnoreCase)) return true;
            }
            return false;
        }

        /// <summary>跑一次自检，返回进程退出码。</summary>
        public static int Run(string[] args)
        {
            string gameDir = GetArg(args, "--game");
            string outArg = GetArg(args, "--out");
            string pageArg = GetArg(args, "--page") ?? "存档";
            string outPath = string.IsNullOrEmpty(outArg) ? DefaultOutputPath() : Path.GetFullPath(outArg);
            string logPath = Path.Combine(Path.GetDirectoryName(outPath) ?? ".", "smoke.log");

            var sb = new StringBuilder();
            var errors = new List<string>();
            ShellWindow window = null;

            try
            {
                if (!string.IsNullOrEmpty(gameDir))
                {
                    // 让 ShellViewModel 启动时直接恢复该目录
                    App.Settings.LastGameDir = gameDir;
                }

                window = new ShellWindow { Width = 1720, Height = 980, WindowStartupLocation = WindowStartupLocation.Manual, Left = 40, Top = 40 };
                window.Show();
                Pump();

                ShellViewModel vm = window.DataContext as ShellViewModel;
                if (vm == null) throw new InvalidOperationException("ShellWindow.DataContext 不是 ShellViewModel");

                sb.AppendLine("window = " + window.ActualWidth + "x" + window.ActualHeight);
                sb.AppendLine("gameDir = " + (vm.HasGameDirectory ? vm.GameDirectory : "（未选择 / 无效）"));
                sb.AppendLine("saveChoices = " + vm.SaveChoices.Count + " / goodsChoices = " + vm.GoodsChoices.Count + " / mapChoices = " + vm.MapChoices.Count);
                // 排序自检：下拉项顺序（自然排序下应为 ACT2-2 < ACT3-1 < … < ACT10-1）
                if (vm.MapChoices.Count > 0)
                {
                    var mapNames = vm.MapChoices.Select(m => m.BaseName).ToList();
                    string head = string.Join(", ", mapNames.Take(8));
                    string tail = mapNames.Count > 10 ? string.Join(", ", mapNames.Skip(mapNames.Count - 2)) : "";
                    sb.AppendLine("mapOrder = " + head + (tail.Length > 0 ? " … " + tail : ""));
                }
                if (vm.SaveChoices.Count > 0)
                {
                    sb.AppendLine("saveOrder = " + string.Join(", ", vm.SaveChoices.Select(c => c.Name)));
                }

                // 逐页导航：验证每个页面的 XAML 与 OnActivated/OnDirectoryChanged 不抛异常
                foreach (NavItemViewModel nav in vm.NavItems)
                {
                    try
                    {
                        vm.NavigateTo(nav);
                        Pump();
                        sb.AppendLine("page OK : " + nav.Title + "  title=" + vm.PageTitle + "  canWrite=" + vm.CanWrite);
                    }
                    catch (Exception ex)
                    {
                        errors.Add("页面 " + nav.Title + " 失败：" + ex.GetType().Name + " " + ex.Message);
                    }
                }

                // 切回目标页并渲染
                NavItemViewModel target = null;
                foreach (NavItemViewModel nav in vm.NavItems)
                {
                    if (string.Equals(nav.Title, pageArg, StringComparison.Ordinal)) { target = nav; break; }
                }
                if (target == null) throw new InvalidOperationException("找不到页面：" + pageArg);
                vm.NavigateTo(target);
                Pump();
                window.UpdateLayout();

                int w = (int)Math.Round(window.ActualWidth);
                int hh = (int)Math.Round(window.ActualHeight);
                if (w <= 0 || hh <= 0) throw new InvalidOperationException("窗口尺寸非法：" + w + "x" + hh);

                var rtb = new RenderTargetBitmap(w, hh, 96, 96, PixelFormats.Pbgra32);
                rtb.Render(window);
                var encoder = new PngBitmapEncoder();
                encoder.Frames.Add(BitmapFrame.Create(rtb));

                Directory.CreateDirectory(Path.GetDirectoryName(outPath) ?? ".");
                using (var fs = new FileStream(outPath, FileMode.Create, FileAccess.Write))
                {
                    encoder.Save(fs);
                }
                sb.AppendLine("screenshot = " + outPath + " (" + w + "x" + hh + ")");
                sb.AppendLine("page = " + pageArg);

                // 代码构建的「写入前干跑预览」对话框：构造 + 离屏渲染一次。
                // 2026-11-27 用户点「写入」时报「指定的元素已经是另一个元素的逻辑子元素」：
                // 同一个 ListBox 先塞进 ScrollViewer 又设为 Border.Child；只跑页面导航的 smoke 抓不到，
                // 所以这里把对话框也构造一遍（不写盘、不弹给用户看，渲染到 smoke-dialog.png）。
                try
                {
                    var dlgLines = new List<string>
                    {
                        "生命 131 → 150", "攻击 88 → 95", "移动 5 → 6"
                    };
                    Window dlg = Views.Dialogs.Dialogs.CreateWritePreviewWindow(
                        "写入存档", "C:\\game\\Save\\save0.sav", dlgLines, "smoke：仅构造，不写盘", null);
                    dlg.WindowStartupLocation = WindowStartupLocation.Manual;
                    dlg.Left = -20000;
                    dlg.Top = -20000;
                    dlg.ShowInTaskbar = false;
                    dlg.Show();
                    Pump();
                    dlg.UpdateLayout();

                    int dw = (int)Math.Round(dlg.ActualWidth);
                    int dh = (int)Math.Round(dlg.ActualHeight);
                    if (dw <= 0 || dh <= 0) throw new InvalidOperationException("对话框尺寸非法：" + dw + "x" + dh);

                    var drb = new RenderTargetBitmap(dw, dh, 96, 96, PixelFormats.Pbgra32);
                    drb.Render(dlg);
                    var denc = new PngBitmapEncoder();
                    denc.Frames.Add(BitmapFrame.Create(drb));
                    string dlgPath = Path.Combine(Path.GetDirectoryName(outPath) ?? ".", "smoke-dialog.png");
                    using (var dfs = new FileStream(dlgPath, FileMode.Create, FileAccess.Write))
                    {
                        denc.Save(dfs);
                    }
                    dlg.Close();
                    sb.AppendLine("dialog OK : 写入预览 " + dw + "x" + dh + " → " + dlgPath);
                }
                catch (Exception dex)
                {
                    errors.Add("写入预览对话框构造失败：" + dex);
                }
            }
            catch (Exception ex)
            {
                errors.Add("自检异常：" + ex);
            }
            finally
            {
                try { if (window != null) window.Close(); } catch (Exception) { }
            }

            sb.AppendLine(errors.Count == 0 ? "SMOKE: PASS" : "SMOKE: FAIL");
            foreach (string e in errors) sb.AppendLine("  - " + e);

            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(logPath) ?? ".");
                File.WriteAllText(logPath, sb.ToString(), new UTF8Encoding(false));
                Console.WriteLine(sb.ToString());
            }
            catch (Exception)
            {
                // 日志写不出来时仍返回退出码
            }

            return errors.Count == 0 ? 0 : 1;
        }

        /// <summary>让 Dispatcher 处理一批消息（布局/渲染在 Show 之后需要它）。</summary>
        private static void Pump()
        {
            var frame = new DispatcherFrame();
            Dispatcher.CurrentDispatcher.BeginInvoke(DispatcherPriority.Background,
                new Action(() => frame.Continue = false));
            Dispatcher.PushFrame(frame);
            // 再让一轮 Loaded/布局跑完
            Dispatcher.CurrentDispatcher.Invoke(DispatcherPriority.ApplicationIdle, new Action(() => { }));
        }

        private static string GetArg(string[] args, string name)
        {
            if (args == null) return null;
            for (int i = 0; i < args.Length - 1; i++)
            {
                if (string.Equals(args[i], name, StringComparison.OrdinalIgnoreCase)) return args[i + 1];
            }
            return null;
        }

        /// <summary>默认输出：&lt;repo&gt;\out\tmp\app-smoke\smoke.png（从 exe 位置向上找 editor\ShuiHuEdit.sln）。</summary>
        private static string DefaultOutputPath()
        {
            string dir = AppDomain.CurrentDomain.BaseDirectory;
            for (int i = 0; i < 10 && dir != null; i++)
            {
                string marker = Path.Combine(dir, "editor", "ShuiHuEdit.sln");
                if (File.Exists(marker))
                {
                    return Path.Combine(dir, "out", "tmp", "app-smoke", "smoke.png");
                }
                DirectoryInfo parent = Directory.GetParent(dir);
                dir = parent == null ? null : parent.FullName;
            }
            return Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "smoke.png");
        }
    }
}