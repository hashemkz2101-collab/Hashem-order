import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../models/models.dart';
import '../../widgets/ui.dart';

/// انواع چاپ
class PrintTypesTab extends StatefulWidget {
  const PrintTypesTab({super.key, required this.state});
  final AppState state;

  @override
  State<PrintTypesTab> createState() => _PrintTypesTabState();
}

class _PrintTypesTabState extends State<PrintTypesTab> {
  List<PrintType> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await widget.state.db.printTypes();
    if (mounted) setState(() => _items = r);
  }

  Future<void> _edit([PrintType? t]) async {
    final name = TextEditingController(text: t?.name ?? '');
    final extra = TextEditingController(text: t == null || t.extraPrice == 0 ? '' : money(t.extraPrice, withUnit: false));
    bool active = t?.active ?? true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setLocal) => AlertDialog(
          title: Text(t == null ? 'نوع چاپ جدید' : 'ویرایش نوع چاپ'),
          content: SizedBox(
            width: 380,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'نام نوع چاپ')),
              const SizedBox(height: 10),
              MoneyField(controller: extra, label: 'مبلغ اضافه روی قیمت مدل'),
              SwitchListTile(title: const Text('فعال'), value: active, onChanged: (v) => setLocal(() => active = v)),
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
    await guard(
        context,
        () => widget.state.db.savePrintType(PrintType(
            id: t?.id ?? newId(),
            name: name.text.trim(),
            extraPrice: parseInt(extra.text) ?? 0,
            active: active)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return _SimpleList(
      addLabel: 'نوع چاپ جدید',
      onAdd: () => _edit(),
      children: [
        for (final t in _items)
          ListTile(
            title: Text(t.name, style: TextStyle(color: t.active ? null : Colors.grey)),
            subtitle: Text('اضافه: ${money(t.extraPrice)}${t.active ? '' : ' · غیرفعال'}'),
            trailing: IconButton(icon: const Icon(Icons.edit), onPressed: () => _edit(t)),
          ),
      ],
    );
  }
}

/// حساب‌های صندوق و بانک
class AccountsTab extends StatefulWidget {
  const AccountsTab({super.key, required this.state});
  final AppState state;

  @override
  State<AccountsTab> createState() => _AccountsTabState();
}

class _AccountsTabState extends State<AccountsTab> {
  List<MoneyAccount> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await widget.state.db.accounts();
    if (mounted) setState(() => _items = r);
  }

  Future<void> _edit([MoneyAccount? a]) async {
    final title = TextEditingController(text: a?.title ?? '');
    String kind = a?.kind ?? 'bank';
    bool active = a?.active ?? true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setLocal) => AlertDialog(
          title: Text(a == null ? 'حساب جدید' : 'ویرایش حساب'),
          content: SizedBox(
            width: 380,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'عنوان حساب', hintText: 'مثلاً کارت ملت شعبه')),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'cash', label: Text('صندوق')),
                  ButtonSegment(value: 'bank', label: Text('بانک / کارت')),
                ],
                selected: {kind},
                onSelectionChanged: (v) => setLocal(() => kind = v.first),
              ),
              SwitchListTile(title: const Text('فعال'), value: active, onChanged: (v) => setLocal(() => active = v)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('انصراف')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('ذخیره')),
          ],
        ),
      ),
    );
    if (ok != true || title.text.trim().isEmpty || !mounted) return;
    await guard(
        context,
        () => widget.state.db
            .saveAccount(MoneyAccount(id: a?.id ?? newId(), title: title.text.trim(), kind: kind, active: active)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return _SimpleList(
      addLabel: 'حساب جدید',
      onAdd: () => _edit(),
      children: [
        for (final a in _items)
          ListTile(
            leading: Icon(a.kind == 'cash' ? Icons.point_of_sale : Icons.credit_card),
            title: Text(a.title, style: TextStyle(color: a.active ? null : Colors.grey)),
            subtitle: Text('${a.kindLabel}${a.active ? '' : ' · غیرفعال'}'),
            trailing: IconButton(icon: const Icon(Icons.edit), onPressed: () => _edit(a)),
          ),
      ],
    );
  }
}

/// نیروهای دستی و درصد سهم
class WorkersTab extends StatefulWidget {
  const WorkersTab({super.key, required this.state});
  final AppState state;

  @override
  State<WorkersTab> createState() => _WorkersTabState();
}

class _WorkersTabState extends State<WorkersTab> {
  List<Worker> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await widget.state.db.workers();
    if (mounted) setState(() => _items = r);
  }

  Future<void> _edit([Worker? w]) async {
    final name = TextEditingController(text: w?.name ?? '');
    final phone = TextEditingController(text: w?.phone ?? '');
    final share = TextEditingController(text: faDigits(w?.sharePercent ?? 0));
    bool active = w?.active ?? true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setLocal) => AlertDialog(
          title: Text(w == null ? 'نیروی جدید' : 'ویرایش نیرو'),
          content: SizedBox(
            width: 380,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'نام نیرو')),
              const SizedBox(height: 10),
              TextField(
                  controller: phone,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: 'شماره همراه')),
              const SizedBox(height: 10),
              TextField(
                  controller: share,
                  decoration: const InputDecoration(labelText: 'سهم از خرده‌کاری', suffixText: '٪')),
              SwitchListTile(title: const Text('فعال'), value: active, onChanged: (v) => setLocal(() => active = v)),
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
    final pct = (parseInt(share.text) ?? 0).clamp(0, 100).toInt();
    await guard(
        context,
        () => widget.state.db.saveWorker(Worker(
            id: w?.id ?? newId(),
            name: name.text.trim(),
            phone: enDigits(phone.text.trim()),
            sharePercent: pct,
            active: active)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return _SimpleList(
      addLabel: 'نیروی جدید',
      onAdd: () => _edit(),
      children: [
        for (final w in _items)
          ListTile(
            leading: const Icon(Icons.engineering_outlined),
            title: Text(w.name, style: TextStyle(color: w.active ? null : Colors.grey)),
            subtitle: Text('سهم ${faDigits(w.sharePercent)}٪'
                '${w.phone.isEmpty ? '' : ' · ${faDigits(w.phone)}'}${w.active ? '' : ' · غیرفعال'}'),
            trailing: IconButton(icon: const Icon(Icons.edit), onPressed: () => _edit(w)),
          ),
      ],
    );
  }
}

class _SimpleList extends StatelessWidget {
  const _SimpleList({required this.addLabel, required this.onAdd, required this.children});
  final String addLabel;
  final VoidCallback onAdd;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      Align(
        alignment: Alignment.centerRight,
        child: FilledButton.icon(onPressed: onAdd, icon: const Icon(Icons.add), label: Text(addLabel)),
      ),
      const SizedBox(height: 8),
      if (children.isEmpty) const EmptyState('موردی تعریف نشده است.'),
      for (final c in children) Card(child: c),
    ]);
  }
}
