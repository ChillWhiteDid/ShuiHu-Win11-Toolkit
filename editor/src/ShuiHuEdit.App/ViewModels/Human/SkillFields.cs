using System;
using System.Collections.Generic;
using ShuiHuEdit.Core;

namespace ShuiHuEdit.App.ViewModels.Human
{
    /// <summary>
    /// 58 B 技能子项的一个可编辑字段定义：中文标签 + 允许范围 + Core 读写委托。
    ///
    /// <para>委托直接指向 <see cref="ShHuman"/> 的公开访问器，因此**界面校验与 Core 校验不会出现两套口径**：
    /// 范围写成 Core 允许的范围，写失败（返回非 0）由 <see cref="FieldEditor"/> 负责还原显示值。</para>
    ///
    /// <para>字段偏移与语义见 <c>ShuiHuEdit.Core.Human.cs</c> 的类注释（技能子项 +0x00..+0x3A）；
    /// 段表 = +0x1C 起 5 段 × 6 B，Core 只暴露前 4 段（<c>SkillSeg/SetSkillSeg</c> 的 seg = 0..3）。</para>
    /// </summary>
    public sealed class SkillFieldDef
    {
        /// <summary>字段中文标签。</summary>
        public string Label { get; set; }

        /// <summary>允许下限（含）。</summary>
        public int Min { get; set; }

        /// <summary>允许上限（含）。</summary>
        public int Max { get; set; }

        /// <summary>读取：<c>(human, cls, i) =&gt; value</c>。</summary>
        public Func<ShHuman, int, int, int> Get { get; set; }

        /// <summary>写入：<c>(human, cls, i, v) =&gt; Core 返回码（0 = 成功）</c>。</summary>
        public Func<ShHuman, int, int, int, int> Set { get; set; }
    }

    /// <summary>
    /// 技能子项的可编辑字段表（14 个标量 + 4 段 × 3 项段表 = 26 项），技能树子窗与人物页共用。
    ///
    /// <para>刻意**不含**技能子项条数 <c>n</c>（记录 +0x2D）与记录 +0x2F 的 u32：那是文件布局 / 运行时指针，
    /// 增删条数会改变文件长度并破坏后续记录偏移，Core 也不提供写入口（草图 §5.7「隐藏技编辑边界」）。</para>
    /// </summary>
    public static class SkillFields
    {
        /// <summary>字段个数（26）。</summary>
        public const int Count = 26;

        /// <summary>前 14 项是标量字段，后 12 项是 4 段 × {触发帧, 倍率%, 方向}。</summary>
        public static readonly SkillFieldDef[] All = Build();

        /// <summary>段表在 <see cref="All"/> 里的起始下标。</summary>
        public const int SegmentStart = 14;

        private static SkillFieldDef[] Build()
        {
            var list = new List<SkillFieldDef>();

            Add(list, "技能号", 0, 65535,
                delegate(ShHuman h, int c, int i) { return h.SkillSid(c, i); },
                delegate(ShHuman h, int c, int i, int v) { return h.SetSkillSid(c, i, v); });
            Add(list, "类别", 0, 11,
                delegate(ShHuman h, int c, int i) { return h.SkillCat(c, i); },
                delegate(ShHuman h, int c, int i, int v) { return h.SetSkillCat(c, i, v); });
            Add(list, "学习等级", 1, 30,
                delegate(ShHuman h, int c, int i) { return h.SkillLevel(c, i); },
                delegate(ShHuman h, int c, int i, int v) { return h.SetSkillLevel(c, i, v); });
            Add(list, "隐藏技", 0, 1,
                delegate(ShHuman h, int c, int i) { return h.SkillHidden(c, i); },
                delegate(ShHuman h, int c, int i, int v) { return h.SetSkillHidden(c, i, v); });
            Add(list, "气力消耗", 0, 999,
                delegate(ShHuman h, int c, int i) { return h.SkillCost(c, i); },
                delegate(ShHuman h, int c, int i, int v) { return h.SetSkillCost(c, i, v); });
            Add(list, "威力", -32768, 32767,
                delegate(ShHuman h, int c, int i) { return h.SkillPower(c, i); },
                delegate(ShHuman h, int c, int i, int v) { return h.SetSkillPower(c, i, v); });
            Add(list, "命中", -999, 999,
                delegate(ShHuman h, int c, int i) { return h.SkillHit(c, i); },
                delegate(ShHuman h, int c, int i, int v) { return h.SetSkillHit(c, i, v); });
            Add(list, "暴击", 0, 999,
                delegate(ShHuman h, int c, int i) { return h.SkillCrit(c, i); },
                delegate(ShHuman h, int c, int i, int v) { return h.SetSkillCrit(c, i, v); });
            Add(list, "射程", 0, 99,
                delegate(ShHuman h, int c, int i) { return h.SkillReach(c, i); },
                delegate(ShHuman h, int c, int i, int v) { return h.SetSkillReach(c, i, v); });
            Add(list, "最小射程", 0, 99,
                delegate(ShHuman h, int c, int i) { return h.SkillMinReach(c, i); },
                delegate(ShHuman h, int c, int i, int v) { return h.SetSkillMinReach(c, i, v); });
            Add(list, "范围半径", 0, 99,
                delegate(ShHuman h, int c, int i) { return h.SkillRange(c, i); },
                delegate(ShHuman h, int c, int i, int v) { return h.SetSkillRange(c, i, v); });
            Add(list, "特效号/SE", 0, 999,
                delegate(ShHuman h, int c, int i) { return h.SkillAoe(c, i); },
                delegate(ShHuman h, int c, int i, int v) { return h.SetSkillAoe(c, i, v); });
            Add(list, "附加状态%", 0, 100,
                delegate(ShHuman h, int c, int i) { return h.SkillStatus(c, i); },
                delegate(ShHuman h, int c, int i, int v) { return h.SetSkillStatus(c, i, v); });
            Add(list, "动作块", 0, 255,
                delegate(ShHuman h, int c, int i) { return h.SkillAction(c, i); },
                delegate(ShHuman h, int c, int i, int v) { return h.SetSkillAction(c, i, v); });

            // 4 段 × {触发帧, 倍率%, 方向}（Core 只暴露 seg 0..3）
            for (int seg = 0; seg < 4; seg++)
            {
                int s = seg;
                string prefix = "段" + (seg + 1).ToString(System.Globalization.CultureInfo.InvariantCulture) + " ";
                Add(list, prefix + "触发帧", 0, 9999,
                    delegate(ShHuman h, int c, int i) { return h.SkillSeg(c, i, s, 0); },
                    delegate(ShHuman h, int c, int i, int v) { return h.SetSkillSeg(c, i, s, 0, v); });
                Add(list, prefix + "倍率%", 0, 9999,
                    delegate(ShHuman h, int c, int i) { return h.SkillSeg(c, i, s, 1); },
                    delegate(ShHuman h, int c, int i, int v) { return h.SetSkillSeg(c, i, s, 1, v); });
                Add(list, prefix + "方向", 0, 3,
                    delegate(ShHuman h, int c, int i) { return h.SkillSeg(c, i, s, 2); },
                    delegate(ShHuman h, int c, int i, int v) { return h.SetSkillSeg(c, i, s, 2, v); });
            }

            return list.ToArray();
        }

        private static void Add(List<SkillFieldDef> list, string label, int min, int max,
                                Func<ShHuman, int, int, int> get, Func<ShHuman, int, int, int, int> set)
        {
            list.Add(new SkillFieldDef { Label = label, Min = min, Max = max, Get = get, Set = set });
        }
    }
}