import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../models/models.dart';
import '../widgets/ui.dart';

/// گزارش دریافت‌ها و بازپرداخت‌ها در بازهٔ تاریخ
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  DateTime _from = DateTime.now();
  DateTime _to = DateTime.now();
  List<Receipt> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await widget.state.db.receipts(_from, _to);
    if (!mounted) return;
    setState(() {
      _items = r;
      _loading = false;
    });
  }

  Future<void> _pick(bool from) async {
    final d = await showDatePicker(
      context: context,
      initialDate: from ? _from : _to,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      helpText: from ? 'از تاریخ' : 'تا تاریخ',
    );
    if (d == null) return;
    setState(() {
      if (from) {
        _from = d;
      } else {
        _to = d;
      }
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final byAccount = <String, int>{};
    var income = 0, refunds = 0;
    for (final r in _items) {
      byAccount[r.accountTitle] = (byAccount[r.accountTitle] ?? 0) + r.amount;
      if (r.amount >= 0) {
        income += r.amount;
      } else {
        refunds += -r.amount;
      }
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        OutlinedButton.icon(
            onPressed: () => _pick(true), icon: const Icon(Icons.event), label: Text('از تاریخ ${jalaliDate(_from)}')),
        OutlinedButton.icon(
            onPressed: () => _pick(false), icon: const Icon(Icons.event), label: Text('تا تاریخ ${jalaliDate(_to)}')),
        FilledButton.tonalIcon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('تازه‌سازی گزارش')),
      ]),
      const SizedBox(height: 16),
      SectionCard(
        title: 'خلاصه',
        child: Column(children: [
          KeyValue('جمع دریافتی', money(income), color: Colors.green.shade700),
          KeyValue('جمع بازپرداخت به مشتری', money(refunds), color: Colors.red.shade700),
          KeyValue('خالص', money(income - refunds), bold: true),
          const Divider(),
          for (final e in byAccount.entries) KeyValue(e.key, money(e.value)),
        ]),
      ),
      if (_loading)
        const Center(child: CircularProgressIndicator())
      else if (_items.isEmpty)
        const EmptyState('در این بازه رسیدی ثبت نشده است.')
      else
        SectionCard(
          title: '${faDigits(_items.length)} رسید',
          child: Column(children: [
            for (final r in _items)
              ListTile(
                dense: true,
                leading: Icon(r.amount >= 0 ? Icons.south_west : Icons.north_east,
                    color: r.amount >= 0 ? Colors.green : Colors.red),
                title: Text('${r.kindLabel} ${faDigits(r.refNo)} · ${money(r.amount)}'),
                subtitle: Text('${r.accountTitle} · ${jalaliDateTime(DateTime.parse(r.createdAt))}'
                    '${r.userName.isEmpty ? '' : ' · ${r.userName}'}${r.note.isEmpty ? '' : ' · ${r.note}'}'),
              ),
          ]),
        ),
    ]);
  }
}
