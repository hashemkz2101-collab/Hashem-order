// تعریف طراحی مدل: ابزارهای ثابت و متغیر آستین و تعداد ابزار بخش‌ها
import '../core/ui_colors.dart';
import 'package:flutter/material.dart';

import '../core/format.dart';
import 'design_models.dart';
import 'model_catalog.dart';
import 'stages/common.dart';

/// ویرایش تعریف مدل؛ اگر ذخیره شد مدل ویرایش‌شده برمی‌گردد
Future<ModelPreset?> showModelPresetDialog(
  BuildContext context, {
  required ModelPreset preset,
  required String title,
  required FixedToolCatalog catalog,
}) {
  final p = ModelPreset.fromJson(preset.toJson());
  return showDialog<ModelPreset>(
    context: context,
    builder: (_) => _PresetDialog(preset: p, title: title, catalog: catalog),
  );
}

class _PresetDialog extends StatefulWidget {
  const _PresetDialog({required this.preset, required this.title, required this.catalog});
  final ModelPreset preset;
  final String title;
  final FixedToolCatalog catalog;

  @override
  State<_PresetDialog> createState() => _PresetDialogState();
}

class _PresetDialogState extends State<_PresetDialog> {
  ModelPreset get p => widget.preset;

  /// مدل جیبی که در حال ویرایش است
  PendolEnding _pe = PendolEnding.kodok;
  PendolStyle get _ps => p.styleOf(_pe);

  void _set(void Function() f) => setState(f);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('تعریف طراحی مدل «${widget.title}»'),
      content: SizedBox(
        width: 820,
        height: 600,
        child: ListView(children: [
          StageSection(title: 'دسته و مقادیر پیش‌فرض', children: [
            wrapFields([
              SizedBox(
                width: 180,
                child: DropdownButtonFormField<DesignCategory>(
                  value: p.category,
                  decoration: const InputDecoration(labelText: 'دستهٔ مدل'),
                  items: [for (final c in DesignCategory.values) DropdownMenuItem(value: c, child: Text(c.label))],
                  onChanged: (v) => _set(() => p.category = v ?? p.category),
                ),
              ),
              FilterChip(
                label: const Text('بچگانه (فاصله دامن ۳۰)'),
                selected: p.child,
                onSelected: (v) => _set(() => p.child = v),
              ),
              FilterChip(
                label: const Text('رودک دارد'),
                selected: p.hasRodok,
                onSelected: (v) => _set(() {
                  p.hasRodok = v;
                  p.syncSlots();
                }),
              ),
              NumField(label: 'تعداد بنوک', value: p.bonookCount.toDouble(), width: 100, step: 1,
                  onChanged: (v) => _set(() {
                        p.bonookCount = v.round().clamp(1, 6);
                        p.syncSlots();
                      })),
              TextValueField(
                key: ValueKey('kajkol-code-${p.modelId}'),
                label: 'کد کجکول',
                value: p.kajkolCode,
                width: 110,
                onChanged: (v) => _set(() => p.kajkolCode = v.trim()),
              ),
              NumField(label: 'تعداد ابزار ثابت', value: p.fixedDefs.length.toDouble(), width: 120, step: 1,
                  onChanged: (v) => _set(() => _setFixedCount(v.round().clamp(0, 8)))),
              NumField(label: 'ابزار کنار تویی (از ثابت اول، دوم…)', value: p.jigTahiSideCount.toDouble(), width: 110,
                  onChanged: (v) => _set(() => p.jigTahiSideCount = v.round().clamp(0, 12))),
              NumField(label: 'ابزار کنار زیح', value: p.jigEdgeCount.toDouble(), width: 110,
                  onChanged: (v) => _set(() => p.jigEdgeCount = v.round().clamp(0, 12))),
              NumField(label: 'ابزار شلوار (≤۵)', value: p.pantsToolCount.toDouble(), width: 110,
                  onChanged: (v) => _set(() => p.pantsToolCount = v.round().clamp(1, 5))),
              NumField(label: 'ابزار دامن (≤۱۲)', value: p.damanToolCount.toDouble(), width: 110,
                  onChanged: (v) => _set(() => p.damanToolCount = v.round().clamp(1, 12))),
              NumField(label: 'ابزار رکب (≤۱۲)', value: p.rekabToolCount.toDouble(), width: 110,
                  onChanged: (v) => _set(() => p.rekabToolCount = v.round().clamp(1, 12))),
              NumField(label: 'فاصله جان‌تک', value: p.janTakGapMm,
                  onChanged: (v) => _set(() => p.janTakGapMm = v)),
              NumField(label: 'ارتفاع مثلث پندول', suffix: 'cm', value: p.pendolTriangleHeightCm, width: 130,
                  onChanged: (v) => _set(() => p.pendolTriangleHeightCm = v)),
              NumField(label: 'پندول از کف', suffix: 'cm', value: p.pendolFloorCm,
                  onChanged: (v) => _set(() => p.pendolFloorCm = v)),
              NumField(label: 'تعداد کودوک (≤۲۰)', value: p.pendolKodokCount.toDouble(), width: 120,
                  onChanged: (v) => _set(() => p.pendolKodokCount = v.round().clamp(1, 20))),
            ]),
          ]),
          StageSection(title: 'ابزارهای ثابت مدل (${faDigits(p.fixedDefs.length)} ابزار)', children: [
             Text('نام و کد هر ابزار ثابت را مشخص کنید. هر ابزار ثابت را می‌توان در ترتیب آستین چند بار استفاده کرد.',
                style: TextStyle(color: Ui.muted)),
            const SizedBox(height: 8),
            for (var i = 0; i < p.fixedDefs.length; i++) _fixedRow(i),
          ]),
          StageSection(
            title: 'ترتیب ابزارها در آستین (از پایین آستین به بالا)',
            actions: [
              TextButton(
                onPressed: () => _set(() {
                  p.sleeveSlots
                    ..clear()
                    ..addAll([
                      for (var i = 0; i < p.fixedDefs.length; i++) PresetSlot(ref: ModelPreset.fixedRef(i)),
                      for (var i = 0; i < p.bonookCount; i++) PresetSlot(ref: ModelPreset.bonookRef(i)),
                      if (p.hasRodok) PresetSlot(ref: ModelPreset.rodokRef),
                      PresetSlot(ref: ModelPreset.capRef),
                    ]);
                }),
                child: const Text('ترتیب ساده'),
              ),
              TextButton(
                onPressed: () => _set(() {
                  p.sleeveSlots
                    ..clear()
                    ..addAll(ModelPreset.defaultSleeveSlots());
                  p.syncSlots();
                }),
                child: const Text('پیش‌فرض'),
              ),
            ],
            children: [
              Text('ورودی‌های مرحلهٔ مدل: ${faDigits(p.variableRefs.length)} ورودی متغیر '
                  '(${faDigits(p.bonookCount)} بنوک${p.hasRodok ? '، رودک' : ''}، کپ) و ${faDigits(p.fixedDefs.length)} ابزار ثابت. '
                  'هر جایگاه یکی از این‌ها را انتخاب می‌کند؛ ابزار ثابت می‌تواند چند جا تکرار شود.',
                  style:  TextStyle(color: Ui.muted)),
              const SizedBox(height: 8),
              ReorderableListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                onReorder: (o, n) => _set(() {
                  if (n > o) n -= 1;
                  p.sleeveSlots.insert(n, p.sleeveSlots.removeAt(o));
                }),
                children: [
                  for (var i = 0; i < p.sleeveSlots.length; i++) KeyedSubtree(key: ObjectKey(p.sleeveSlots[i]), child: _slot(i)),
                ],
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => _set(() {
                    final at = p.sleeveSlots.isNotEmpty && p.sleeveSlots.last.isCap ? p.sleeveSlots.length - 1 : p.sleeveSlots.length;
                    p.sleeveSlots.insert(at, PresetSlot(ref: p.fixedDefs.isNotEmpty ? ModelPreset.fixedRef(0) : ModelPreset.bonookRef(0)));
                  }),
                  icon: const Icon(Icons.add),
                  label: const Text('افزودن جایگاه ابزار'),
                ),
              ),
            ],
          ),
          StageSection(
            title: 'مدل‌های جیب (ابزارهای مربع از لبه به داخل)',
            actions: [
              TextButton(
                onPressed: () => _set(() {
                  _ps.slots
                    ..clear()
                    ..addAll(ModelPreset.defaultPendolSlots());
                  p.syncSlots();
                }),
                child: const Text('پیش‌فرض'),
              ),
            ],
            children: [
               Text(
                  'هر مدل سه مدل جیب دارد (کودوک، گل، کودوک دمنی). برای هر کدام روشن یا خاموش بودن و ترتیب ابزارهایش را همین‌جا '
                  'مشخص کنید؛ در مرحلهٔ پندول با زدن دکمهٔ هر مدل جیب، همین ابزارها و ترتیب وارد می‌شود.',
                  style: TextStyle(color: Ui.muted)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 6, children: [
                for (final e in PendolEnding.values)
                  ChoiceChip(
                    label: Text('${e.label}${p.styleOf(e).enabled ? '' : ' (خاموش)'}'),
                    selected: _pe == e,
                    onSelected: (_) => _set(() => _pe = e),
                  ),
              ]),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('جیب «${_pe.label}» برای این مدل روشن باشد'),
                value: _ps.enabled,
                onChanged: (v) => _set(() => _ps.enabled = v),
              ),
              if (_ps.enabled) ...[
                ReorderableListView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  onReorder: (o, n) => _set(() {
                    if (n > o) n -= 1;
                    _ps.slots.insert(n, _ps.slots.removeAt(o));
                  }),
                  children: [
                    for (var i = 0; i < _ps.slots.length; i++)
                      KeyedSubtree(key: ObjectKey(_ps.slots[i]), child: _slot(i, list: _ps.slots, gap: false)),
                  ],
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => _set(() => _ps.slots.add(
                        PresetSlot(ref: p.fixedDefs.isNotEmpty ? ModelPreset.fixedRef(0) : ModelPreset.bonookRef(0)))),
                    icon: const Icon(Icons.add),
                    label: const Text('افزودن ابزار جیب'),
                  ),
                ),
                const SizedBox(height: 8),
                wrapFields([
                  SizedBox(
                    width: 240,
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('pkt-tool-${_pe.key}-${_ps.kodokToolRef}-${p.allRefs.length}'),
                      value: p.allRefs.contains(_ps.kodokToolRef) || _ps.kodokToolRef == ModelPreset.noKodokRef ? _ps.kodokToolRef : '',
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'ابزار ساخت کودوک جیب'),
                      items: [
                        const DropdownMenuItem(value: ModelPreset.noKodokRef, child: Text('بدون کودوک')),
                        const DropdownMenuItem(value: '', child: Text('بدون ابزار (فقط تپهٔ وسط)')),
                        for (final r in p.allRefs) DropdownMenuItem(value: r, child: Text(p.refTitle(r))),
                      ],
                      onChanged: (v) => _set(() => _ps.kodokToolRef = v ?? ''),
                    ),
                  ),
                  TextValueField(
                    key: ValueKey('pkt-center-${p.modelId}-${_pe.key}'),
                    label: 'تپهٔ وسط کودوک جیب',
                    value: _ps.kodokCode,
                    width: 150,
                    onChanged: (v) => _set(() => _ps.kodokCode = v.trim()),
                  ),
                ]),
              ],
            ],
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('انصراف')),
        FilledButton(onPressed: () => Navigator.pop(context, p), child: const Text('ذخیره')),
      ],
    );
  }

  void _setFixedCount(int n) {
    while (p.fixedDefs.length < n) {
      final kinds = p.category.allowedFixedKinds;
      final k = kinds.isEmpty ? FixedToolKind.zeh : kinds[p.fixedDefs.length % kinds.length];
      final codes = widget.catalog.codes[k] ?? const [];
      p.fixedDefs.add(FixedToolDef(name: k.label, code: codes.isEmpty ? '' : codes.first));
    }
    while (p.fixedDefs.length > n) {
      p.fixedDefs.removeLast();
    }
    p.syncSlots();
  }

  Widget _fixedRow(int i) {
    final f = p.fixedDefs[i];
    final names = {for (final k in p.category.allowedFixedKinds) k.label, if (f.name.isNotEmpty) f.name}.toList();
    final kind = widget.catalog.kindOf(f.code);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        SizedBox(width: 24, child: Text(faDigits(i + 1), textAlign: TextAlign.center)),
        SizedBox(
          width: 150,
          child: DropdownButtonFormField<String>(
            key: ValueKey('fname-$i-${f.name}-${p.category.key}'),
            value: names.contains(f.name) ? f.name : null,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'نوع ابزار'),
            items: [for (final n in names) DropdownMenuItem(value: n, child: Text(n))],
            onChanged: (v) => _set(() {
              f.name = v ?? f.name;
              final k = FixedToolKind.values.where((e) => e.label == f.name).firstOrNull;
              final codes = k == null ? const <String>[] : (widget.catalog.codes[k] ?? const <String>[]);
              if (codes.isNotEmpty && !codes.contains(f.code)) f.code = codes.first;
            }),
          ),
        ),
        const SizedBox(width: 8),
        TextValueField(
          key: ValueKey('fixed-code-$i-${p.fixedDefs.length}-${f.name}'),
          label: 'کد',
          value: f.code,
          width: 110,
          onChanged: (v) => _set(() => f.code = v.trim()),
        ),
        const SizedBox(width: 8),
        if (kind != null) Text(kind.label, style: const TextStyle(color: Colors.brown)),
      ]),
    );
  }

  Widget _slot(int i, {List<PresetSlot>? list, bool gap = true}) {
    final slots = list ?? p.sleeveSlots;
    final s = slots[i];
    final active = p.slotActive(s);
    final refs = p.allRefs;
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Ui.dark ? Ui.blue : (s.fixed ? Colors.grey.shade100 : (active ? null : Colors.red.shade50)),
        border: Border.all(color: Ui.dark && s.fixed ? Ui.gold : Ui.line2, width: Ui.dark && s.fixed ? 2.5 : 1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(children: [
        ReorderableDragStartListener(
          index: i,
          child: const MouseRegion(cursor: SystemMouseCursors.grab, child: Icon(Icons.drag_indicator, size: 20)),
        ),
        SizedBox(width: 24, child: Text(faDigits(i + 1), textAlign: TextAlign.center)),
        SizedBox(
          width: 200,
          child: DropdownButtonFormField<String>(
            key: ValueKey('sref-${identityHashCode(slots)}-$i-${s.ref}-${slots.length}-${refs.length}'),
            value: refs.contains(s.ref) ? s.ref : null,
            isExpanded: true,
            decoration: InputDecoration(labelText: active ? 'ابزار' : 'غیرفعال (${p.refTitle(s.ref)})'),
            items: [for (final r in refs) DropdownMenuItem(value: r, child: Text(p.refTitle(r)))],
            onChanged: (v) => _set(() => s.ref = v ?? s.ref),
          ),
        ),
        const SizedBox(width: 6),
        if (!s.fixed && gap)
          TextValueField(
            key: ValueKey('slot-code-${identityHashCode(slots)}-$i-${slots.length}-${s.ref}'),
            label: 'کد پیش‌فرض',
            value: s.code,
            width: 100,
            onChanged: (v) => _set(() => s.code = v),
          ),
        const SizedBox(width: 6),
        if (gap)
        NumField(
          key: ValueKey('slot-gap-$i-${slots.length}'),
          label: i == 0 ? 'فاصله از پایین' : 'فاصله از قبلی',
          value: s.gapMm,
          allowNegative: true,
          width: 110,
          onChanged: (v) => _set(() => s.gapMm = v),
        ),
        const Spacer(),
        IconButton(
          onPressed: () => _set(() => slots.removeAt(i)),
          icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
        ),
      ]),
    );
  }
}
