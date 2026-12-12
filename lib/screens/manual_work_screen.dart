import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../data/catalog.dart';
import '../models/models.dart';
import '../widgets/ui.dart';

/// فاکتورهای خرده‌کاری و سهم نیروهای دستی
class ManualWorkScreen extends StatefulWidget {
  const ManualWorkScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ManualWorkScreen> createState() => _ManualWorkScreenState();
}

class _ManualWorkScreenState extends State<ManualWorkScreen> {
  final _search = TextEditingController();
  List<SmallWork> _items = [];
  Catalog? _catalog;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = await Catalog.load(widget.state.db);
    final items = await widget.state.db.smallWorks(query: _search.text);
    if (!mounted) return;
    setState(() {
      _catalog = c;
      _items = items;
    });
  }

  Future<void> _create() async {
    final c = _catalog!;
    final name = TextEditingController();
    final phone = TextEditingController();
    final desc = TextEditingController();
    final amount = TextEditingController();
    final paid = TextEditingController();
    MoneyAccount? account = c.accounts.firstOrNull;
    String workerId = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setLocal) => AlertDialog(
          title: const Text('ثبت فاکتور خرده‌کاری'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: name, decoration: const InputDecoration(labelText: 'نام مشتری *')),
                const SizedBox(height: 10),
                TextField(
                    controller: phone,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(labelText: 'شماره همراه')),
                const SizedBox(height: 10),
                TextField(
                    controller: desc, maxLines: 2, decoration: const InputDecoration(labelText: 'شرح خرده‌کاری')),
                const SizedBox(height: 10),
                MoneyField(controller: amount, label: 'مبلغ (تومان)'),
                const SizedBox(height: 10),
                MoneyField(controller: paid, label: 'مبلغ پرداخت‌شده (تومان)'),
                const SizedBox(height: 10),
                AccountPicker(accounts: c.accounts, value: account, onChanged: (a) => setLocal(() => account = a)),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: workerId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'نیروی دستی'),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('بدون نیرو')),
                    for (final w in c.workers)
                      DropdownMenuItem(value: w.id, child: Text('${w.name} (${faDigits(w.sharePercent)}٪)')),
                  ],
                  onChanged: (v) => setLocal(() => workerId = v ?? ''),
                ),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('انصراف')),
            FilledButton(
              onPressed: () async {
                final worker = c.workers.where((w) => w.id == workerId).firstOrNull;
                final a = parseInt(amount.text) ?? 0;
                final w = SmallWork(
                  id: newId(),
                  no: '',
                  customerName: name.text.trim(),
                  phone: enDigits(phone.text.trim()),
                  description: desc.text.trim(),
                  amount: a,
                  paidAmount: parseInt(paid.text) ?? 0,
                  workerId: workerId,
                  workerName: worker?.name ?? '',
                  workerShare: worker == null ? 0 : (a * worker.sharePercent / 100).round(),
                  createdAt: nowIso(),
                  userName: widget.state.userName,
                );
                final r = await guard(d, () => widget.state.db.createSmallWork(w, account));
                if (r != null && d.mounted) Navigator.pop(d, true);
              },
              child: const Text('ثبت خرده‌کاری'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) _load();
  }

  Future<void> _pay(SmallWork w) async {
    final c = _catalog!;
    final amount = TextEditingController(text: money(w.remaining, withUnit: false));
    MoneyAccount? account = c.accounts.firstOrNull;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setLocal) => AlertDialog(
          title: Text('پرداخت خرده‌کاری ${faDigits(w.no)}'),
          content: SizedBox(
            width: 380,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              KeyValue('مانده', money(w.remaining), bold: true),
              const SizedBox(height: 10),
              MoneyField(controller: amount, label: 'مبلغ'),
              const SizedBox(height: 10),
              AccountPicker(accounts: c.accounts, value: account, onChanged: (a) => setLocal(() => account = a)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('انصراف')),
            FilledButton(
              onPressed: () async {
                if (account == null) {
                  showMessage(d, 'حساب کارت یا صندوق را انتخاب کنید.', error: true);
                  return;
                }
                final r = await guard(d, () async {
                  await widget.state.db.paySmallWork(w, parseInt(amount.text) ?? 0, account!, widget.state.userName);
                  return true;
                });
                if (r != null && d.mounted) Navigator.pop(d, true);
              },
              child: const Text('ثبت پرداخت'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_catalog == null) return const Center(child: CircularProgressIndicator());
    // جمع سهم هر نیرو در فهرست فعلی
    final shares = <String, int>{};
    for (final w in _items.where((x) => x.workerName.isNotEmpty)) {
      shares[w.workerName] = (shares[w.workerName] ?? 0) + w.workerShare;
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [
        Expanded(
          child: TextField(
            controller: _search,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'جست‌وجوی مشتری، شماره یا شرح'),
            onSubmitted: (_) => _load(),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton.icon(onPressed: _create, icon: const Icon(Icons.add), label: const Text('ثبت خرده‌کاری')),
      ]),
      const SizedBox(height: 12),
      if (shares.isNotEmpty)
        SectionCard(
          title: 'سهم نیروها (فهرست فعلی)',
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in shares.entries) Chip(label: Text('${e.key}: ${money(e.value)}')),
          ]),
        ),
      if (_items.isEmpty)
        const EmptyState('فاکتور خرده‌کاری ثبت نشده است.', icon: Icons.handyman_outlined)
      else
        for (final w in _items)
          Card(
            child: ListTile(
              title: Text('خرده‌کاری ${faDigits(w.no)} — ${w.customerName}'),
              subtitle: Text('${w.description.isEmpty ? '' : 'کار: ${w.description} · '}'
                  'مبلغ: ${money(w.amount)} · پرداخت: ${money(w.paidAmount)} · مانده: ${money(w.remaining)}'
                  '${w.workerName.isEmpty ? '' : ' · نیرو: ${w.workerName}'} · ${jalaliFromIso(w.createdAt)}'),
              trailing: w.remaining > 0
                  ? OutlinedButton(onPressed: () => _pay(w), child: const Text('دریافت وجه'))
                  : StatusChip('تسویه', color: Colors.green.shade700),
            ),
          ),
    ]);
  }
}
