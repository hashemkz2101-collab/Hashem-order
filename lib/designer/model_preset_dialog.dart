// تعریف طراحی مدل: ابزارهای ثابت و متغیر آستین و تعداد ابزار بخش‌ها
import 'package:flutter/material.dart';

import '../core/format.dart';
import 'design_models.dart';
import 'model_catalog.dart';
import 'stages/common.dart';

/// ویرایش تعریف مدل؛ اگر ذخیره شد مدل ویرایش‌شده برمی‌گردد
IconData _iconFor(FixedToolKind k) => switch (k) {
      FixedToolKind.shirag => Icons.diamond_outlined,
      FixedToolKind.tanab => Icons.linear_scale,
      FixedToolKind.kochkol => Icons.circle_outlined,
      FixedToolKind.rodok => Icons.square_outlined,
      FixedToolKind.zeh => Icons.remove,
      FixedToolKind.jalar => Icons.grain,
      FixedToolKind.darook => Icons.star_outline,
      FixedToolKind.cap => Icons.flag,
    };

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
                label: const Text('بچگانه (فاصله دامن ۳۰ میلی‌متر)'),
                selected: p.child,
                onSelected: (v) => _set(() => p.child = v),
              ),
              FilterChip(
                label: const Text('رودک دارد'),
                selected: p.hasRodok,
                onSelected: (v) => _set(() => p.hasRodok = v),
              ),
              NumField(label: 'ابزار کنار تویی', value: p.jigTahiSideCount.toDouble(), width: 110,
                  onChanged: (v) => _set(() => p.jigTahiSideCount = v.round().clamp(0, 12))),
              NumField(label: 'ابزار کنار زیح', value: p.jigEdgeCount.toDouble(), width: 110,
                  onChanged: (v) => _set(() => p.jigEdgeCount = v.round().clamp(0, 12))),
              NumField(label: 'ابزار شلوار (≤۵)', value: p.pantsToolCount.toDouble(), width: 110,
                  onChanged: (v) => _set(() => p.pantsToolCount = v.round().clamp(1, 5))),
              NumField(label: 'ابزار دامن (≤۱۲)', value: p.damanToolCount.toDouble(), width: 110,
                  onChanged: (v) => _set(() => p.damanToolCount = v.round().clamp(1, 12))),
              NumField(label: 'ابزار رکب (≤۱۲)', value: p.rekabToolCount.toDouble(), width: 110,
                  onChanged: (v) => _set(() => p.rekabToolCount = v.round().clamp(1, 12))),
              NumField(label: 'فاصله جان‌تک', suffix: 'mm', value: p.janTakGapMm,
                  onChanged: (v) => _set(() => p.janTakGapMm = v)),
              NumField(label: 'ارتفاع مثلث پندول', suffix: 'cm', value: p.pendolTriangleHeightCm, width: 130,
                  onChanged: (v) => _set(() => p.pendolTriangleHeightCm = v)),
              NumField(label: 'پندول از کف', suffix: 'cm', value: p.pendolFloorCm,
                  onChanged: (v) => _set(() => p.pendolFloorCm = v)),
              NumField(label: 'تعداد کودوک (≤۲۰)', value: p.pendolKodokCount.toDouble(), width: 120,
                  onChanged: (v) => _set(() => p.pendolKodokCount = v.round().clamp(1, 20))),
            ]),
          ]),
          StageSection(
            title: 'ابزارهای آستین (از پایین آستین به بالا)',
            actions: [
              TextButton(
                onPressed: () => _set(() {
                  p.sleeveSlots
                    ..clear()
                    ..addAll(ModelPreset.defaultSleeveSlots());
                }),
                child: const Text('پیش‌فرض'),
              ),
            ],
            children: [
              const Text('ابزار ثابت همیشه با همان کد می‌آید. برای ابزار متغیر، کد هنگام سفارش وارد می‌شود '
                  '(کد اینجا فقط پیش‌فرض است). آخرین ردیف معمولاً کپ است.',
                  style: TextStyle(color: Colors.black54)),
              const SizedBox(height: 8),
              Text('ابزارهای ثابت مجاز در دستهٔ «${p.category.label}»: زدن برای افزودن سریع',
                  style: const TextStyle(color: Colors.brown, fontSize: 12)),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final k in p.category.allowedFixedKinds)
                  ActionChip(
                    avatar: Icon(_iconFor(k), size: 16),
                    label: Text(k.label),
                    onPressed: widget.catalog.codes[k]!.isEmpty
                        ? null
                        : () => _set(() {
                              final insertAt = p.sleeveSlots.isNotEmpty && p.sleeveSlots.last.isCap
                                  ? p.sleeveSlots.length - 1
                                  : p.sleeveSlots.length;
                              p.sleeveSlots.insert(
                                  insertAt,
                                  PresetSlot(
                                    code: widget.catalog.codes[k]!.first,
                                    fixed: true,
                                    kind: k == FixedToolKind.cap ? AssetKind.tappe : AssetKind.tools,
                                    label: k.label,
                                  ));
                            }),
                  ),
              ]),
              const SizedBox(height: 8),
              for (var i = 0; i < p.sleeveSlots.length; i++) _slot(i),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => _set(() => p.sleeveSlots.insert(
                      p.sleeveSlots.isNotEmpty && p.sleeveSlots.last.isCap ? p.sleeveSlots.length - 1 : p.sleeveSlots.length,
                      PresetSlot())),
                  icon: const Icon(Icons.add),
                  label: const Text('افزودن جایگاه ابزار'),
                ),
              ),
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

  Widget _slot(int i) {
    final s = p.sleeveSlots[i];
    final kind = widget.catalog.kindOf(s.code);
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: s.fixed ? Colors.grey.shade100 : null,
        border: Border.all(color: Colors.black12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(children: [
        SizedBox(width: 24, child: Text(faDigits(i + 1), textAlign: TextAlign.center)),
        TextValueField(
          key: ValueKey('slot-code-$i-${p.sleeveSlots.length}'),
          label: s.isCap ? 'کد کپ' : 'کد',
          value: s.code,
          width: 90,
          onChanged: (v) => _set(() {
            s.code = v;
            if (widget.catalog.isFixed(v) && !s.isCap) s.fixed = true;
          }),
        ),
        const SizedBox(width: 6),
        NumField(
          key: ValueKey('slot-gap-$i-${p.sleeveSlots.length}'),
          label: i == 0 ? 'فاصله از پایین' : 'فاصله از قبلی',
          suffix: 'mm',
          value: s.gapMm,
          allowNegative: true,
          width: 110,
          onChanged: (v) => _set(() => s.gapMm = v),
        ),
        const SizedBox(width: 8),
        FilterChip(label: const Text('ثابت'), selected: s.fixed, onSelected: (v) => _set(() => s.fixed = v)),
        const SizedBox(width: 6),
        FilterChip(
          label: const Text('کپ'),
          selected: s.isCap,
          onSelected: (v) => _set(() => s.kind = v ? AssetKind.tappe : AssetKind.tools),
        ),
        const SizedBox(width: 8),
        if (kind != null) Text(kind.label, style: const TextStyle(color: Colors.brown)),
        const Spacer(),
        IconButton(
          onPressed: i == 0 ? null : () => _set(() => p.sleeveSlots.insert(i - 1, p.sleeveSlots.removeAt(i))),
          icon: const Icon(Icons.arrow_upward, size: 18),
        ),
        IconButton(
          onPressed: i == p.sleeveSlots.length - 1
              ? null
              : () => _set(() => p.sleeveSlots.insert(i + 1, p.sleeveSlots.removeAt(i))),
          icon: const Icon(Icons.arrow_downward, size: 18),
        ),
        IconButton(
          onPressed: () => _set(() => p.sleeveSlots.removeAt(i)),
          icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
        ),
      ]),
    );
  }
}
