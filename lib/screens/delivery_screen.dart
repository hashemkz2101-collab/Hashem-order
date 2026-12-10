import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../data/catalog.dart';
import '../data/database.dart';
import '../models/models.dart';
import '../widgets/ui.dart';

/// بایگانی لباس آماده در قفسه، و پرداخت و تحویل به مشتری
class DeliveryScreen extends StatefulWidget {
  const DeliveryScreen({super.key, required this.state});
  final AppState state;

  @override
  State<DeliveryScreen> createState() => _DeliveryScreenState();
}

class _DeliveryScreenState extends State<DeliveryScreen> {
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  final _payment = TextEditingController();
  Invoice? _inv;
  Map<String, String> _shelf = {};
  final Set<String> _selected = {};
  Catalog? _catalog;
  MoneyAccount? _account;
  String _workerId = '';

  LocalDatabase get db => widget.state.db;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final c = await Catalog.load(db);
    final shelf = await db.shelfMap();
    Invoice? inv;
    if (_inv != null) inv = await db.invoiceById(_inv!.id);
    if (!mounted) return;
    setState(() {
      _catalog = c;
      _shelf = shelf;
      _inv = inv;
      _account ??= c.accounts.firstOrNull;
    });
  }

  Future<void> _find([String? code]) async {
    final value = code ?? _code.text;
    final inv = await db.invoiceByAnyCode(value);
    if (!mounted) return;
    if (inv == null || inv.isDraft) {
      showMessage(context, 'فاکتور یا لباسی با این شماره پیدا نشد.', error: true);
      return;
    }
    setState(() {
      _inv = inv;
      _selected
        ..clear()
        ..addAll(inv.garments.where((g) => g.status == GarmentStatus.ready).map((g) => g.id));
      _payment.clear();
    });
    _codeFocus.requestFocus();
    _code.selection = TextSelection(baseOffset: 0, extentOffset: _code.text.length);
  }

  Future<void> _store(Garment g) async {
    final inv = _inv!;
    final settings = widget.state.settings;
    final free = g.shelfCode.isNotEmpty ? g.shelfCode : await db.firstFreeShelf(settings);
    if (!mounted) return;
    if (free == null) {
      showMessage(context, 'قفسهٔ خالی وجود ندارد. تعداد خانه‌ها را در تنظیمات بیشتر کنید.', error: true);
      return;
    }
    final shelfCtrl = TextEditingController(text: free);
    String worker = _workerId;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setLocal) => AlertDialog(
          title: Text('بایگانی لباس ${faDigits(g.code)}'),
          content: SizedBox(
            width: 380,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: shelfCtrl,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(labelText: 'خانهٔ قفسه (ردیف-ستون)', hintText: '1-3'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: worker.isEmpty ? '' : worker,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'نیروی دستی هنگام بایگانی (اختیاری)'),
                items: [
                  const DropdownMenuItem(value: '', child: Text('بدون نیرو')),
                  for (final w in _catalog!.workers) DropdownMenuItem(value: w.id, child: Text(w.name)),
                ],
                onChanged: (v) => setLocal(() => worker = v ?? ''),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('انصراف')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('قرار دادن در قفسه')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final code = enDigits(shelfCtrl.text.trim());
    if (!RegExp(r'^\d+-\d+$').hasMatch(code)) {
      showMessage(context, 'خانهٔ قفسه را به شکل ردیف-ستون وارد کنید؛ مثلاً 2-5', error: true);
      return;
    }
    _workerId = worker;
    final r = await guard(context, () => db.storeOnShelf(inv, g.id, code, workerId: worker),
        success: 'لباس داخل قفسه ${faDigits(code)} قرار گرفت.');
    if (r != null) {
      _selected.add(g.id);
      await _reload();
    }
  }

  Future<void> _deliver() async {
    final inv = _inv!;
    final pay = parseInt(_payment.text) ?? 0;
    final ok = await confirm(context, 'پرداخت و تحویل',
        '${faDigits(_selected.length)} لباس انتخاب‌شده تحویل شود؟${pay > 0 ? '\nدریافت ${money(pay)} در «${_account?.title ?? ''}»' : ''}');
    if (!ok || !mounted) return;
    final r = await guard(
        context, () => db.deliver(inv, Set.of(_selected), payment: pay, account: _account, userName: widget.state.userName),
        success: 'تحویل ثبت شد.');
    if (r != null) {
      _selected.clear();
      _payment.clear();
      await _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_catalog == null) return const Center(child: CircularProgressIndicator());
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        flex: 3,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [
            Expanded(
              child: TextField(
                controller: _code,
                focusNode: _codeFocus,
                autofocus: true,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.qr_code_scanner),
                  labelText: 'شماره فاکتور یا بارکد لباس + Enter',
                ),
                onSubmitted: (_) => _find(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: () => _find(), child: const Text('جست‌وجو')),
          ]),
          const SizedBox(height: 16),
          if (_inv == null)
            const EmptyState('کد لباس را اسکن یا دستی وارد کنید.', icon: Icons.qr_code_2)
          else
            _invoicePanel(_inv!),
        ]),
      ),
      const VerticalDivider(width: 1),
      Expanded(flex: 2, child: _shelfGrid()),
    ]);
  }

  Widget _invoicePanel(Invoice inv) {
    final selectedTotal = inv.garments.where((g) => _selected.contains(g.id)).fold<int>(0, (a, g) => a + g.total);
    final canDeliver = inv.status != InvoiceStatus.returned;
    return SectionCard(
      title: 'فاکتور ${faDigits(inv.invoiceNo)} — ${inv.customer.name}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final g in inv.garments)
          CheckboxListTile(
            value: _selected.contains(g.id),
            onChanged: g.status == GarmentStatus.delivered || g.status == GarmentStatus.returned || !canDeliver
                ? null
                : (v) => setState(() => v == true ? _selected.add(g.id) : _selected.remove(g.id)),
            title: Row(children: [
              Expanded(child: Text('لباس ${faDigits(g.code)} — ${g.modelName}')),
              StatusChip(
                g.status == GarmentStatus.ready
                    ? 'آماده تحویل • قفسه ${faDigits(g.shelfCode)}'
                    : GarmentStatus.label(g.status),
                color: garmentStatusColor(g.status),
              ),
            ]),
            subtitle: Text(money(g.total)),
            secondary: g.status == GarmentStatus.registered || g.status == GarmentStatus.ready
                ? IconButton(
                    tooltip: 'قرار دادن در قفسه',
                    icon: const Icon(Icons.move_to_inbox),
                    onPressed: () => _store(g),
                  )
                : null,
          ),
        const Divider(),
        KeyValue('مبلغ فاکتور', money(inv.payable)),
        KeyValue('پرداخت‌شده', money(inv.paidAmount)),
        KeyValue('مانده', money(inv.remaining), bold: true, color: inv.remaining > 0 ? Colors.red.shade700 : null),
        KeyValue('جمع لباس‌های انتخابی', money(selectedTotal)),
        const SizedBox(height: 12),
        if (canDeliver) ...[
          Row(children: [
            Expanded(child: MoneyField(controller: _payment, label: 'دریافت اکنون')),
            const SizedBox(width: 8),
            Expanded(
              child: AccountPicker(
                  accounts: _catalog!.accounts, value: _account, onChanged: (a) => setState(() => _account = a)),
            ),
          ]),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _selected.isEmpty ? null : _deliver,
            icon: const Icon(Icons.local_shipping_outlined),
            label: Text('پرداخت و تحویل ${faDigits(_selected.length)} لباس'),
          ),
        ],
      ]),
    );
  }

  Widget _shelfGrid() {
    final s = widget.state.settings;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('قفسه‌ها: ${faDigits(s.shelfRows)} ردیف × ${faDigits(s.shelfColumns)} ستون — '
          '${faDigits(_shelf.length)} خانهٔ پر'),
      const SizedBox(height: 12),
      for (var r = 0; r < s.shelfRows; r++)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(children: [
            for (var c = 0; c < s.shelfColumns; c++)
              Expanded(child: _cell(LocalDatabase.shelfCode(r, c))),
          ]),
        ),
    ]);
  }

  Widget _cell(String code) {
    final garment = _shelf[code];
    final full = garment != null;
    return Tooltip(
      message: full ? 'خانه ${faDigits(code)}، پر، لباس ${faDigits(garment)}' : 'خانه ${faDigits(code)}، خالی',
      child: InkWell(
        onTap: full
            ? () {
                _code.text = garment!;
                _find(garment);
              }
            : null,
        child: Container(
          margin: const EdgeInsets.all(2),
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: full ? Colors.green.shade100 : Colors.white,
            border: Border.all(color: full ? Colors.green.shade400 : Colors.grey.shade300),
            borderRadius: BorderRadius.circular(6),
          ),
          child: FittedBox(
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Text(faDigits(full ? garment : code),
                  style: TextStyle(fontSize: 11, color: full ? Colors.green.shade900 : Colors.grey)),
            ),
          ),
        ),
      ),
    );
  }
}
