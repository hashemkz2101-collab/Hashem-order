// ویجت‌های مشترک ویرایشگرهای مراحل طراحی
import '../../core/ui_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/format.dart';
import '../design_models.dart';

IconData _kindIcon(AssetKind k) => switch (k) {
      AssetKind.tools => Icons.build_outlined,
      AssetKind.tappe => Icons.flag,
      AssetKind.jantak => Icons.auto_awesome,
      AssetKind.vol => Icons.view_week_outlined,
    };

/// دکمهٔ آچار: انتخاب منبع تصویر (بنوک‌ها / کپ و گل‌ها / پوشهٔ جان‌تک / پوشهٔ ول)
class SourceMenu extends StatelessWidget {
  const SourceMenu({super.key, required this.kind, required this.options, required this.onSelected, this.enabled = true});
  final AssetKind kind;
  final List<AssetKind> options;
  final ValueChanged<AssetKind> onSelected;
  final bool enabled;

  static String _title(AssetKind k) => switch (k) {
        AssetKind.tools => 'بنوک‌ها (پوشهٔ ابزارها)',
        AssetKind.tappe => 'کپ و گل‌ها (پوشهٔ تپه‌ها)',
        AssetKind.jantak => 'پوشهٔ جان‌تک',
        AssetKind.vol => 'پوشهٔ ول',
      };

  @override
  Widget build(BuildContext context) => PopupMenuButton<AssetKind>(
        enabled: enabled,
        tooltip: 'منبع تصویر: ${_title(kind)}',
        icon: Icon(Icons.build, size: 18, color: kind == options.first ? null : Colors.deepOrange),
        initialValue: kind,
        onSelected: onSelected,
        itemBuilder: (_) => [
          for (final k in options)
            CheckedPopupMenuItem(value: k, checked: k == kind, child: Row(children: [
              Icon(_kindIcon(k), size: 16),
              const SizedBox(width: 6),
              Text(_title(k)),
            ])),
        ],
      );
}

String fmtNum(double v) {
  if (v == v.roundToDouble()) return v.toStringAsFixed(0);
  return v.toStringAsFixed(1);
}

/// فیلد عددی که با تغییر مقدار بیرونی هم به‌روز می‌شود
class NumField extends StatefulWidget {
  const NumField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.suffix,
    this.enabled = true,
    this.width = 110,
    this.allowNegative = false,
    this.step,
    this.scrub = false,
    this.sliderMin,
    this.sliderMax,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final String? suffix;
  final bool enabled;
  final double width;
  final bool allowNegative;

  /// اگر داده شود دکمه‌های − و + (تنظیم دستی) کنار فیلد می‌آید
  final double? step;

  /// اگر true باشد، با کشیدن روی فیلد (راست=زیاد، چپ=کم) مقدار عوض می‌شود
  final bool scrub;

  /// اگر هر دو داده شوند، یک نوار کشویی (Slider) برای تنظیم سریع کنار فیلد می‌آید
  final double? sliderMin;
  final double? sliderMax;

  @override
  State<NumField> createState() => _NumFieldState();
}

class _NumFieldState extends State<NumField> {
  late final TextEditingController _c = TextEditingController(text: fmtNum(widget.value));
  final _focus = FocusNode();

  @override
  void didUpdateWidget(NumField old) {
    super.didUpdateWidget(old);
    final cur = double.tryParse(enDigits(_c.text));
    if (!_focus.hasFocus && cur != widget.value) _c.text = fmtNum(widget.value);
  }

  @override
  void dispose() {
    _c.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _bump(double d) {
    final v = widget.value + d;
    if (!widget.allowNegative && v < 0) return;
    _c.text = fmtNum(v);
    widget.onChanged(v);
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    final lo = widget.sliderMin, hi = widget.sliderMax;
    final hasSlider = lo != null && hi != null && hi > lo;
    Widget field = SizedBox(
      width: hasSlider ? 72 : widget.width,
      child: TextField(
        controller: _c,
        focusNode: _focus,
        enabled: widget.enabled,
        textDirection: TextDirection.ltr,
        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩.\-]'))],
        decoration: InputDecoration(
          labelText: hasSlider ? null : widget.label,
          suffixText: widget.suffix,
          isDense: true,
          prefixIcon: widget.scrub ? const Icon(Icons.swap_horiz, size: 16) : null,
        ),
        onChanged: (t) {
          final v = double.tryParse(enDigits(t));
          if (v == null) return;
          if (!widget.allowNegative && v < 0) return;
          widget.onChanged(v);
        },
      ),
    );
    if (widget.scrub && widget.enabled) {
      field = MouseRegion(
        cursor: SystemMouseCursors.resizeLeftRight,
        child: GestureDetector(
          onHorizontalDragUpdate: (d) => _bump(d.delta.dx * (widget.step ?? 1) * 0.3),
          child: field,
        ),
      );
    }
    if (!hasSlider) return field;
    // هر نوار کشویی در یک ردیف کامل: عنوان (راست) ← نوار کشویی ← کادر عدد کوچک (چپ)
    return SizedBox(
      width: double.infinity,
      child: Row(children: [
        SizedBox(
          width: 150,
          child: Text(widget.label, style: const TextStyle(fontSize: 13), maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
        Expanded(
          child: SizedBox(
            height: 28,
            child: Slider(
              min: lo,
              max: hi,
              divisions: ((hi - lo) / (step ?? 1)).round().clamp(1, 1000),
              value: widget.value.clamp(lo, hi).toDouble(),
              onChanged: widget.enabled
                  ? (v) {
                      _c.text = fmtNum(v);
                      widget.onChanged(v);
                    }
                  : null,
            ),
          ),
        ),
        const SizedBox(width: 6),
        field,
      ]),
    );
  }
}

/// فیلد متنی که با تغییر مقدار بیرونی هم به‌روز می‌شود
class TextValueField extends StatefulWidget {
  const TextValueField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.width,
    this.enabled = true,
    this.ltr = true,
    this.maxLines = 1,
    this.commitOnEnter,
  });

  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final double? width;
  final bool enabled;
  final bool ltr;
  final int maxLines;

  /// کدها (فیلد تک‌خطی چپ‌به‌راست) فقط با Enter اعمال می‌شوند تا هر کاراکتر کل طرح را دوباره نسازد.
  /// متن‌های توضیحی هم‌چنان با تایپ اعمال می‌شوند.
  final bool? commitOnEnter;

  bool get deferred => commitOnEnter ?? (ltr && maxLines == 1);

  @override
  State<TextValueField> createState() => _TextValueFieldState();
}

class _TextValueFieldState extends State<TextValueField> {
  late final TextEditingController _c = TextEditingController(text: widget.value);
  final _focus = FocusNode();
  var _pending = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      // خروج از فیلد بدون Enter هم مقدار تایپ‌شده را از دست نمی‌دهد
      if (!_focus.hasFocus) _commit();
    });
  }

  String get _text => widget.ltr ? enDigits(_c.text).trim() : _c.text;

  void _commit() {
    if (!_pending) return;
    _pending = false;
    widget.onChanged(_text);
  }

  @override
  void didUpdateWidget(TextValueField old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && _c.text != widget.value) _c.text = widget.value;
  }

  @override
  void dispose() {
    _c.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = TextField(
      controller: _c,
      focusNode: _focus,
      enabled: widget.enabled,
      maxLines: widget.maxLines,
      textDirection: widget.ltr ? TextDirection.ltr : TextDirection.rtl,
      decoration: InputDecoration(labelText: widget.label, isDense: true),
      onChanged: (t) {
        if (widget.deferred) {
          _pending = true;
        } else {
          widget.onChanged(widget.ltr ? enDigits(t).trim() : t);
        }
      },
      onSubmitted: widget.deferred ? (_) => _commit() : null,
    );
    return widget.width == null ? f : SizedBox(width: widget.width, child: f);
  }
}

class StageSection extends StatelessWidget {
  const StageSection({super.key, required this.title, required this.children, this.actions = const []});
  final String title;
  final List<Widget> children;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(title, style: Theme.of(context).textTheme.titleSmall)),
            ...actions,
          ]),
          const SizedBox(height: 8),
          ...children,
        ]),
      ),
    );
  }
}

Widget wrapFields(List<Widget> children) => Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: children);

/// ویرایشگر ردیف‌های ابزار. ترتیب فهرست از بالا به پایین = ترتیب ورود (روی بوم اولین ردیف پایین‌ترین است)
class RowsEditor extends StatelessWidget {
  const RowsEditor({
    super.key,
    required this.rows,
    required this.onChanged,
    this.advanced = false,
    this.gapLabel = 'فاصله از قبلی',
    this.allowCap = true,
    this.showSource,
    this.maxRows,
    this.selectedId = '',
    this.onSelect,
    this.showRepeatGap = false,
    this.repeatGapLabel = 'فاصله تکرار',
    this.allowMirror = false,
  });

  final List<DecorationRow> rows;
  final VoidCallback onChanged;

  /// تنظیمات تکمیلی: ابزارهای ثابت هم نمایش داده و قابل تغییرند؛ در حالت عادی مخفی‌اند
  final bool advanced;
  final String gapLabel;
  final bool allowCap;

  /// نمایش آچار منبع تصویر؛ پیش‌فرض همان [allowCap]
  final bool? showSource;
  final int? maxRows;
  final String selectedId;
  final ValueChanged<String>? onSelect;
  final bool showRepeatGap;
  final String repeatGapLabel;

  /// گزینهٔ آینه (وارونه کردن ابزار). جهت آینه خودکار از جهت نوار می‌آید:
  /// در ردیف افقی (دامن) آینه عمودی می‌شود، در ردیف عمودی (رکب) آینه افقی.
  final bool allowMirror;

  @override
  Widget build(BuildContext context) {
    final visible = [for (var i = 0; i < rows.length; i++) if (advanced || !rows[i].fixed) i];
    final fixedCount = rows.length - visible.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!advanced && fixedCount > 0)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text('${faDigits(fixedCount)} ابزار ثابت مدل مخفی است؛ با «تنظیمات تکمیلی» قابل مشاهده و ویرایش می‌شود.',
              style: const TextStyle(color: Colors.brown, fontSize: 12)),
        ),
      ReorderableListView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        onReorder: (o, n) {
          if (n > o) n -= 1;
          final objs = [for (final i in visible) rows[i]];
          objs.insert(n, objs.removeAt(o));
          for (var k = 0; k < visible.length; k++) {
            rows[visible[k]] = objs[k];
          }
          onChanged();
        },
        children: [
          for (var k = 0; k < visible.length; k++)
            KeyedSubtree(key: ValueKey('row-${rows[visible[k]].id}'), child: _row(context, visible[k], k)),
        ],
      ),
      if (rows.isEmpty)
         Padding(padding: EdgeInsets.all(8), child: Text('ابزاری اضافه نشده است.', style: TextStyle(color: Ui.muted))),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: maxRows != null && rows.length >= maxRows!
              ? null
              : () {
                  rows.add(DecorationRow());
                  onChanged();
                },
          icon: const Icon(Icons.add),
          label: Text(maxRows == null ? 'افزودن ابزار' : 'افزودن ابزار (حداکثر ${faDigits(maxRows)})'),
        ),
      ),
    ]);
  }

  Widget _row(BuildContext context, int i, int pos) {
    final r = rows[i];
    final locked = r.fixed && !advanced;
    final selected = r.id == selectedId;
    return InkWell(
      onTap: onSelect == null ? null : () => onSelect!(selected ? '' : r.id),
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: Ui.dark
              ? Ui.blue
              : (selected ? Colors.orange.shade50 : (r.fixed ? Colors.grey.shade100 : null)),
          borderRadius: BorderRadius.circular(6),
          border: Ui.dark
              // همهٔ ابزارها (ثابت و متغیر) کادر طلایی یکسان؛ فقط ردیف‌های پوشهٔ کپ و گل دو برابر ضخیم‌تر
              ? Border.all(color: selected ? Ui.goldLight : Ui.gold, width: (r.isCap ? 2.5 : 1.25) + (selected ? 0.5 : 0))
              : Border.all(color: selected ? Colors.orange : Ui.line2),
        ),
        child: Row(children: [
          ReorderableDragStartListener(
            index: pos,
            child: const MouseRegion(
              cursor: SystemMouseCursors.grab,
              child: Tooltip(message: 'برای جابه‌جایی بکشید', child: Icon(Icons.drag_indicator, size: 20)),
            ),
          ),
          SizedBox(width: 22, child: Text(faDigits(i + 1), textAlign: TextAlign.center)),
          Tooltip(
            message: r.fixed ? 'ابزار ثابت مدل' : 'ابزار متغیر',
            child: Icon(r.fixed ? Icons.lock_outline : Icons.edit_outlined, size: 16, color: r.fixed ? Colors.brown : Colors.teal),
          ),
          const SizedBox(width: 6),
          TextValueField(
            key: ValueKey('code-${r.id}'),
            label: r.isCap ? 'کد کپ' : 'کد ابزار',
            value: r.code,
            width: 90,
            enabled: !locked,
            onChanged: (v) {
              r.code = v;
              onChanged();
            },
          ),
          const SizedBox(width: 6),
          NumField(
            key: ValueKey('gap-${r.id}'),
            label: gapLabel,
            value: r.gapMm,
            allowNegative: true,
            width: 110,
            step: 1,
            scrub: true,
            onChanged: (v) {
              r.gapMm = v;
              onChanged();
            },
          ),
          if (showRepeatGap)
            NumField(
              key: ValueKey('rg-${r.id}'),
              label: repeatGapLabel,
              value: r.repeatGapMm,
              width: 80,
              onChanged: (v) {
                r.repeatGapMm = v;
                onChanged();
              },
            ),
          const Spacer(),
          if (allowMirror)
            IconButton(
              tooltip: 'آینه کردن ابزار ${r.reversed ? '(فعال)' : ''}',
              visualDensity: VisualDensity.compact,
              onPressed: locked
                  ? null
                  : () {
                      r.reversed = !r.reversed;
                      onChanged();
                    },
              icon: Icon(Icons.flip, size: 18, color: r.reversed ? Colors.deepPurple : null),
            ),
          if (showSource ?? allowCap)
            SourceMenu(
              kind: r.kind,
              enabled: !locked,
              options: const [AssetKind.tools, AssetKind.tappe, AssetKind.jantak, AssetKind.vol],
              onSelected: (k) {
                r.kind = k;
                r.kindLocked = true;
                onChanged();
              },
            ),
          IconButton(
            tooltip: r.enabled ? 'غیرفعال کردن' : 'فعال کردن',
            visualDensity: VisualDensity.compact,
            onPressed: () {
              r.enabled = !r.enabled;
              onChanged();
            },
            icon: Icon(r.enabled ? Icons.visibility : Icons.visibility_off, size: 18),
          ),
          IconButton(
            tooltip: 'حذف',
            visualDensity: VisualDensity.compact,
            onPressed: locked
                ? null
                : () {
                    rows.removeAt(i);
                    onChanged();
                  },
            icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
          ),
        ]),
      ),
    );
  }
}

/// دو دکمهٔ تنظیم کپ نسبت به مرکز افقی بوم: کپ وسط / فاصلهٔ بین کپ‌ها وسط
class CapCenterButtons extends StatelessWidget {
  const CapCenterButtons({super.key, required this.rows, required this.onChanged});
  final List<DecorationRow> rows;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final caps = rows.where((r) => r.isCap).toList();
    if (caps.isEmpty) return const SizedBox.shrink();
    final mode = caps.first.centerMode;
    void set(int m) {
      for (final r in caps) {
        r.centerMode = r.centerMode == m ? 0 : m;
      }
      onChanged();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(spacing: 8, runSpacing: 6, children: [
        FilterChip(
          avatar: const Icon(Icons.vertical_align_center, size: 16),
          label: const Text('کپ وسط'),
          selected: mode == 1,
          onSelected: (_) => set(1),
        ),
        FilterChip(
          avatar: const Icon(Icons.space_bar, size: 16),
          label: const Text('فاصلهٔ کپ‌ها وسط'),
          selected: mode == 2,
          onSelected: (_) => set(2),
        ),
      ]),
    );
  }
}

class JanTakEditor extends StatelessWidget {
  const JanTakEditor({super.key, required this.config, required this.onChanged, this.readOnlyCode = false});
  final JanTakConfig config;
  final VoidCallback onChanged;
  final bool readOnlyCode;

  @override
  Widget build(BuildContext context) {
    final c = config;
    void set(void Function() f) {
      f();
      onChanged();
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      wrapFields([
        TextValueField(
            key: const ValueKey('jt-code'),
            label: 'کد جان‌تک',
            value: c.code,
            width: 110,
            enabled: !readOnlyCode,
            onChanged: (v) => set(() => c.code = v)),
        SourceMenu(
          kind: c.kind,
          options: const [AssetKind.jantak, AssetKind.tappe, AssetKind.tools],
          onSelected: (k) => set(() => c.kind = k),
        ),
        SizedBox(
          width: 170,
          child: DropdownButtonFormField<JanTakArrangement>(
            value: c.arrangement,
            isDense: true,
            decoration: const InputDecoration(labelText: 'چیدمان'),
            items: [for (final a in JanTakArrangement.values) DropdownMenuItem(value: a, child: Text(a.label))],
            onChanged: (v) => set(() => c.arrangement = v ?? c.arrangement),
          ),
        ),
        NumField(
            label: 'تعداد پایه', value: c.baseCount.toDouble(), width: 90, step: 1,
            onChanged: (v) => set(() => c.baseCount = v.round().clamp(1, 30))),
        if (c.arrangement != JanTakArrangement.triangle)
          NumField(
              label: 'تعداد ردیف', value: c.rowCount.toDouble(), width: 90, step: 1,
              onChanged: (v) => set(() => c.rowCount = v.round().clamp(1, 40))),
        NumField(
            label: 'فاصله افقی', value: c.horizontalGapMm, allowNegative: true, step: 1,
            sliderMin: -20, sliderMax: 80,
            onChanged: (v) => set(() => c.horizontalGapMm = v)),
        NumField(
            label: 'فاصله عمودی', value: c.verticalGapMm, allowNegative: true, step: 1,
            sliderMin: -20, sliderMax: 80,
            onChanged: (v) => set(() => c.verticalGapMm = v)),
        NumField(
            label: 'فاصله از کپ', value: c.initialGapMm, allowNegative: true, step: 1,
            onChanged: (v) => set(() => c.initialGapMm = v)),
        NumField(
            label: 'جابه‌جایی افقی', value: c.offsetXMm, allowNegative: true, step: 5,
            onChanged: (v) => set(() => c.offsetXMm = v)),
      ]),
    ]);
  }
}

class VolEditor extends StatelessWidget {
  const VolEditor({super.key, required this.config, required this.onChanged});
  final VolConfig config;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final c = config;
    void set(void Function() f) {
      f();
      onChanged();
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      NumField(
          label: 'فاصله ول‌ها از کپ', value: c.capGapMm, allowNegative: true, step: 1, width: 130, sliderMin: -20, sliderMax: 100,
          onChanged: (v) => set(() => c.capGapMm = v)),
      const SizedBox(height: 8),
      for (var i = 0; i < c.rows.length; i++)
        Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(border: Border.all(color: Ui.line2), borderRadius: BorderRadius.circular(6)),
          child: Row(children: [
            Expanded(
              child: wrapFields([
                Text(i == 0 ? 'ول وسط' : 'ردیف ${faDigits(i + 1)} (دو طرف)'),
                TextValueField(
                    key: ValueKey('vc-${c.rows[i].id}'),
                    label: 'کد ول', value: c.rows[i].code, width: 90,
                    onChanged: (v) => set(() => c.rows[i].code = v)),
                SourceMenu(
                  kind: c.rows[i].kind,
                  options: const [AssetKind.vol, AssetKind.tappe, AssetKind.tools],
                  onSelected: (k) => set(() => c.rows[i].kind = k),
                ),
                if (i > 0)
                  NumField(
                      key: ValueKey('vs-${c.rows[i].id}'),
                      label: 'فاصله افقی', value: c.rows[i].sideGapMm, allowNegative: true, step: 1, sliderMin: -20, sliderMax: 100,
                      onChanged: (v) => set(() => c.rows[i].sideGapMm = v)),
                NumField(
                    key: ValueKey('vf-${c.rows[i].id}'),
                    label: 'جابه‌جایی عمودی', value: c.rows[i].floorOffsetMm, allowNegative: true, step: 1, sliderMin: -50, sliderMax: 100,
                    onChanged: (v) => set(() => c.rows[i].floorOffsetMm = v)),
                NumField(
                    key: ValueKey('vr-${c.rows[i].id}'),
                    label: 'تکرار', value: c.rows[i].repeat.toDouble(), width: 70,
                    onChanged: (v) => set(() => c.rows[i].repeat = v.round().clamp(1, 50))),
                NumField(
                    key: ValueKey('vg-${c.rows[i].id}'),
                    label: 'فاصله تکرار', value: c.rows[i].repeatGapMm, allowNegative: true,
                    onChanged: (v) => set(() => c.rows[i].repeatGapMm = v)),
              ]),
            ),
            if (i > 0)
              IconButton(
                  tooltip: 'حذف ردیف',
                  onPressed: () => set(() => c.rows.removeAt(i)),
                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent)),
          ]),
        ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
            onPressed: () => set(() => c.rows.add(VolRow(code: c.rows.isEmpty ? '' : c.rows.last.code))),
            icon: const Icon(Icons.add),
            label: const Text('افزودن ردیف ول')),
      ),
    ]);
  }
}
