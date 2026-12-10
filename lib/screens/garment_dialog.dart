import 'package:flutter/material.dart';

import '../core/format.dart';
import '../data/catalog.dart';
import '../models/models.dart';
import '../widgets/ui.dart';

/// افزودن یا ویرایش یک لباس در فاکتور
class GarmentDialog extends StatefulWidget {
  const GarmentDialog({super.key, required this.catalog, required this.settings, required this.garment});
  final Catalog catalog;
  final BranchSettings settings;
  final Garment garment;

  @override
  State<GarmentDialog> createState() => _GarmentDialogState();
}

class _GarmentDialogState extends State<GarmentDialog> {
  late Garment g;
  String? _categoryId;
  final _copies = TextEditingController();
  final _mainCode = TextEditingController();
  final _extra = TextEditingController();
  final _note = TextEditingController();

  Catalog get c => widget.catalog;

  @override
  void initState() {
    super.initState();
    g = widget.garment;
    final m = c.model(g.modelId);
    _categoryId = m?.categoryId ?? (c.categories.isNotEmpty ? c.categories.first.id : null);
    if (g.printTypeId.isEmpty && c.printTypes.isNotEmpty) {
      g.printTypeId = c.printTypes.first.id;
    }
    _copies.text = faDigits(g.copies < 1 ? 1 : g.copies);
    _mainCode.text = g.mainCode;
    _extra.text = g.extraFee == 0 ? '' : money(g.extraFee, withUnit: false);
    _note.text = g.note;
  }

  /// محاسبهٔ دوبارهٔ قیمت‌ها از روی مدل و گزینه‌ها
  void _reprice() {
    final m = c.model(g.modelId);
    final pt = c.printType(g.printTypeId);
    final s = widget.settings;
    if (m != null) {
      g.modelCode = m.code;
      g.modelName = m.name;
      g.categoryName = c.category(m.categoryId)?.name ?? '';
      g.unitPrice = g.urgent ? m.urgentPrice : m.normalPrice;
      if (!m.hasScarf) g.scarf = false;
      if (!m.hasJantak) g.jantak = false;
    }
    g.printTypeName = pt?.name ?? '';
    g.printExtra = pt?.extraPrice ?? 0;
    g.optionsPrice = (g.scarf ? s.scarfPrice : 0) + (g.jantak ? s.jantakPrice : 0) + (g.cutting ? s.cuttingPrice : 0);
    g.copies = (parseInt(_copies.text) ?? 1).clamp(1, 99).toInt();
    g.extraFee = parseInt(_extra.text) ?? 0;
    g.mainCode = enDigits(_mainCode.text.trim());
    g.note = _note.text.trim();
  }

  void _submit() {
    _reprice();
    if (g.modelId.isEmpty) {
      showMessage(context, 'ابتدا دسته‌بندی و سپس مدل را انتخاب کنید.', error: true);
      return;
    }
    Navigator.pop(context, g);
  }

  @override
  Widget build(BuildContext context) {
    _reprice();
    final models = _categoryId == null ? <GarmentModel>[] : c.modelsOf(_categoryId!);
    final m = c.model(g.modelId);
    final s = widget.settings;
    return AlertDialog(
      title: Text(g.code.isEmpty ? 'افزودن لباس' : 'ویرایش لباس ${faDigits(g.code)}'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _categoryId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'دسته اصلی مدل'),
                  items: [for (final x in c.categories) DropdownMenuItem(value: x.id, child: Text(x.name))],
                  onChanged: (v) => setState(() {
                    _categoryId = v;
                    if (c.model(g.modelId)?.categoryId != v) g.modelId = '';
                  }),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: ValueKey('model-$_categoryId'),
                  value: models.any((x) => x.id == g.modelId) ? g.modelId : null,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'مدل'),
                  items: [
                    for (final x in models)
                      DropdownMenuItem(
                          value: x.id,
                          child: Text('${x.code.isEmpty ? '' : '${faDigits(x.code)} - '}${x.name}',
                              overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (v) => setState(() => g.modelId = v ?? ''),
                ),
              ),
            ]),
            if (_categoryId != null && models.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('برای این دسته مدلی تعریف نشده است.', style: TextStyle(color: Colors.orange)),
              ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: c.printType(g.printTypeId) == null ? null : g.printTypeId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'نوع چاپ'),
                  items: [
                    for (final p in c.printTypes)
                      DropdownMenuItem(
                          value: p.id,
                          child: Text(p.extraPrice == 0 ? p.name : '${p.name} (+${money(p.extraPrice)})')),
                  ],
                  onChanged: (v) => setState(() => g.printTypeId = v ?? ''),
                ),
              ),
              const SizedBox(width: 12),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('عادی')),
                  ButtonSegment(value: true, label: Text('فوری')),
                ],
                selected: {g.urgent},
                onSelectionChanged: (v) => setState(() => g.urgent = v.first),
              ),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              SizedBox(
                width: 110,
                child: TextField(
                  controller: _copies,
                  textAlign: TextAlign.center,
                  decoration: const InputDecoration(labelText: 'تعداد کپی'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _mainCode,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: 'کد طرح / تپه', hintText: 'مثلاً 211'),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              if (m?.hasScarf ?? false)
                FilterChip(
                  label: Text('روسری (+${money(s.scarfPrice)})'),
                  selected: g.scarf,
                  onSelected: (v) => setState(() => g.scarf = v),
                ),
              if (m?.hasJantak ?? false)
                FilterChip(
                  label: Text('جان‌تک (+${money(s.jantakPrice)})'),
                  selected: g.jantak,
                  onSelected: (v) => setState(() => g.jantak = v),
                ),
              FilterChip(
                label: Text('برش دارد (+${money(s.cuttingPrice)})'),
                selected: g.cutting,
                onSelected: (v) => setState(() => g.cutting = v),
              ),
            ]),
            const SizedBox(height: 12),
            MoneyField(controller: _extra, label: 'هزینهٔ اضافه', onChanged: (_) => setState(() {})),
            const SizedBox(height: 12),
            TextField(controller: _note, maxLines: 2, decoration: const InputDecoration(labelText: 'توضیحات لباس')),
            const Divider(height: 28),
            KeyValue('قیمت مدل (${g.urgent ? 'فوری' : 'عادی'})', money(g.unitPrice)),
            if (g.printExtra != 0) KeyValue('اضافهٔ نوع چاپ', money(g.printExtra)),
            if (g.optionsPrice != 0) KeyValue('گزینه‌ها', money(g.optionsPrice)),
            if (g.copies > 1) KeyValue('تعداد کپی', '× ${faDigits(g.copies)}'),
            if (g.extraFee != 0) KeyValue('هزینهٔ اضافه', money(g.extraFee)),
            KeyValue('مبلغ این لباس', money(g.total), bold: true),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('انصراف')),
        FilledButton(onPressed: _submit, child: const Text('تأیید')),
      ],
    );
  }
}
