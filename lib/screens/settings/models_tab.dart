import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../models/models.dart';
import '../../widgets/ui.dart';

/// تعریف دسته‌ها و مدل‌های لباس با قیمت عادی و فوری
class ModelsTab extends StatefulWidget {
  const ModelsTab({super.key, required this.state});
  final AppState state;

  @override
  State<ModelsTab> createState() => _ModelsTabState();
}

class _ModelsTabState extends State<ModelsTab> {
  List<ModelCategory> _cats = [];
  List<GarmentModel> _models = [];
  String? _catId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cats = await widget.state.db.categories();
    final models = await widget.state.db.models();
    if (!mounted) return;
    setState(() {
      _cats = cats;
      _models = models;
      if (_catId == null || !cats.any((c) => c.id == _catId)) {
        _catId = cats.isNotEmpty ? cats.first.id : null;
      }
    });
  }

  Future<void> _editCategory([ModelCategory? c]) async {
    final name = TextEditingController(text: c?.name ?? '');
    final order = TextEditingController(text: faDigits(c?.sortOrder ?? _cats.length));
    bool active = c?.active ?? true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setLocal) => AlertDialog(
          title: Text(c == null ? 'دسته جدید' : 'ویرایش دسته'),
          content: SizedBox(
            width: 360,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'نام دسته')),
              const SizedBox(height: 10),
              TextField(controller: order, decoration: const InputDecoration(labelText: 'ترتیب نمایش')),
              SwitchListTile(
                  title: const Text('فعال'), value: active, onChanged: (v) => setLocal(() => active = v)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('انصراف')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('ذخیره')),
          ],
        ),
      ),
    );
    if (ok != true || name.text.trim().isEmpty || !mounted) return;
    final cat = ModelCategory(
        id: c?.id ?? newId(), name: name.text.trim(), sortOrder: parseInt(order.text) ?? 0, active: active);
    await guard(context, () => widget.state.db.saveCategory(cat));
    _catId = cat.id;
    _load();
  }

  Future<void> _editModel([GarmentModel? m]) async {
    if (_cats.isEmpty) {
      showMessage(context, 'ابتدا یک دسته تعریف کنید.', error: true);
      return;
    }
    final code = TextEditingController(text: m?.code ?? '');
    final name = TextEditingController(text: m?.name ?? '');
    final normal = TextEditingController(text: m == null ? '' : money(m.normalPrice, withUnit: false));
    final urgent = TextEditingController(text: m == null ? '' : money(m.urgentPrice, withUnit: false));
    String catId = m?.categoryId ?? _catId ?? _cats.first.id;
    bool scarf = m?.hasScarf ?? false;
    bool jantak = m?.hasJantak ?? false;
    bool active = m?.active ?? true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setLocal) => AlertDialog(
          title: Text(m == null ? 'مدل جدید' : 'ویرایش مدل'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                DropdownButtonFormField<String>(
                  value: catId,
                  decoration: const InputDecoration(labelText: 'دسته'),
                  items: [for (final c in _cats) DropdownMenuItem(value: c.id, child: Text(c.name))],
                  onChanged: (v) => setLocal(() => catId = v ?? catId),
                ),
                const SizedBox(height: 10),
                TextField(
                    controller: code,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(labelText: 'کد مدل')),
                const SizedBox(height: 10),
                TextField(controller: name, decoration: const InputDecoration(labelText: 'نام مدل *')),
                const SizedBox(height: 10),
                MoneyField(controller: normal, label: 'قیمت عادی'),
                const SizedBox(height: 10),
                MoneyField(controller: urgent, label: 'قیمت فوری'),
                CheckboxListTile(
                    title: const Text('امکان روسری'),
                    value: scarf,
                    onChanged: (v) => setLocal(() => scarf = v ?? false)),
                CheckboxListTile(
                    title: const Text('امکان جان‌تک'),
                    value: jantak,
                    onChanged: (v) => setLocal(() => jantak = v ?? false)),
                SwitchListTile(title: const Text('فعال'), value: active, onChanged: (v) => setLocal(() => active = v)),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('انصراف')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('ذخیره')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    if (name.text.trim().isEmpty) {
      showMessage(context, 'نام مدل را وارد کنید.', error: true);
      return;
    }
    final model = GarmentModel(
      id: m?.id ?? newId(),
      categoryId: catId,
      code: enDigits(code.text.trim()),
      name: name.text.trim(),
      normalPrice: parseInt(normal.text) ?? 0,
      urgentPrice: parseInt(urgent.text) ?? (parseInt(normal.text) ?? 0),
      hasScarf: scarf,
      hasJantak: jantak,
      active: active,
    );
    await guard(context, () => widget.state.db.saveModel(model), success: 'مدل ذخیره شد.');
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final models = _models.where((m) => m.categoryId == _catId).toList();
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        width: 260,
        child: ListView(padding: const EdgeInsets.all(12), children: [
          FilledButton.tonalIcon(
              onPressed: () => _editCategory(), icon: const Icon(Icons.add), label: const Text('دسته جدید')),
          const SizedBox(height: 8),
          for (final c in _cats)
            ListTile(
              selected: c.id == _catId,
              title: Text(c.name, style: TextStyle(color: c.active ? null : Colors.grey)),
              subtitle: Text('${faDigits(_models.where((m) => m.categoryId == c.id).length)} مدل'),
              onTap: () => setState(() => _catId = c.id),
              trailing: IconButton(icon: const Icon(Icons.edit, size: 18), onPressed: () => _editCategory(c)),
            ),
        ]),
      ),
      const VerticalDivider(width: 1),
      Expanded(
        child: ListView(padding: const EdgeInsets.all(12), children: [
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(onPressed: () => _editModel(), icon: const Icon(Icons.add), label: const Text('مدل جدید')),
          ),
          const SizedBox(height: 8),
          if (models.isEmpty) const EmptyState('در این دسته مدلی تعریف نشده است.'),
          for (final m in models)
            Card(
              child: ListTile(
                title: Text('${m.code.isEmpty ? '' : '${faDigits(m.code)} — '}${m.name}',
                    style: TextStyle(color: m.active ? null : Colors.grey)),
                subtitle: Text('عادی ${money(m.normalPrice)} · فوری ${money(m.urgentPrice)}'
                    '${m.hasScarf ? ' · روسری' : ''}${m.hasJantak ? ' · جان‌تک' : ''}${m.active ? '' : ' · غیرفعال'}'),
                trailing: IconButton(icon: const Icon(Icons.edit), onPressed: () => _editModel(m)),
              ),
            ),
        ]),
      ),
    ]);
  }
}
