import '../core/ui_colors.dart';
import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/shelves.dart';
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
  List<Invoice> _results = [];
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
    final list = await db.findInvoices(value, widget.state.settings.branchCode);
    if (!mounted) return;
    if (list.isEmpty) {
      showMessage(context, 'فاکتور یا لباسی با این شماره پیدا نشد.', error: true);
      return;
    }
    if (list.length == 1) {
      _open(list.first);
    } else {
      setState(() {
        _inv = null;
        _results = list;
      });
    }
    _codeFocus.requestFocus();
    _code.selection = TextSelection(baseOffset: 0, extentOffset: _code.text.length);
  }

  void _open(Invoice inv) {
    setState(() {
      _inv = inv;
      _results = [];
      _selected
        ..clear()
        ..addAll(inv.garments.where((g) => g.status == GarmentStatus.ready).map((g) => g.id));
      _payment.clear();
    });
  }

  String _when(String iso) {
    final d = DateTime.tryParse(iso);
    return d == null ? '' : jalaliDateTime(d);
  }

  Future<void> _store(Garment g) async {
    final inv = _inv!;
    final settings = widget.state.settings;
    final freeList = await db.freeShelves(settings);
    if (!mounted) return;
    if (g.shelfCode.isNotEmpty && !freeList.contains(g.shelfCode)) freeList.insert(0, g.shelfCode);
    if (freeList.isEmpty) {
      showMessage(context, 'قفسهٔ خالی وجود ندارد. تعداد خانه‌ها را در تنظیمات بیشتر کنید.', error: true);
      return;
    }
    // اولویت: خانهٔ فعلی لباس، وگرنه اولین خانهٔ خالی
    String shelf = g.shelfCode.isNotEmpty ? g.shelfCode : freeList.first;
    String worker = _workerId;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setLocal) => AlertDialog(
          title: Text('قرار دادن لباس ${faDigits(g.code)} در قفسه'),
          content: SizedBox(
            width: 380,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('خانهٔ خالی پیشنهادی انتخاب شد؛ در صورت نیاز خانهٔ دیگری را برگزینید.',
                  style:  TextStyle(color: Ui.muted)),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: shelf,
                isExpanded: true,
                menuMaxHeight: 320,
                decoration: const InputDecoration(labelText: 'خانهٔ قفسه'),
                items: [for (final f in freeList) DropdownMenuItem(value: f, child: Text(faDigits(f)))],
                onChanged: (v) => setLocal(() => shelf = v ?? shelf),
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
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('تأیید و قرار دادن در قفسه')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final code = shelf;
    _workerId = worker;
    final r = await guard(context, () => db.storeOnShelf(inv, g.id, code, workerId: worker),
        success: 'لباس داخل قفسه ${faDigits(code)} قرار گرفت.');
    if (r != null) {
      _selected.remove(g.id);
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
                  labelText: 'شمارهٔ فاکتور (بدون کد شعبه) یا بارکد لباس + Enter',
                ),
                onSubmitted: (_) => _find(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: () => _find(), child: const Text('جست‌وجو')),
          ]),
          const SizedBox(height: 16),
          if (_inv == null && _results.isNotEmpty)
            SectionCard(
              title: 'فاکتورهای پیدا شده (${faDigits(_results.length)})',
              child: Column(children: [
                for (final r in _results)
                  ListTile(
                    onTap: () => _open(r),
                    title: Text('فاکتور ${faDigits(r.invoiceNo)} — ${r.customer.name}'),
                    subtitle: Text(
                        '${faDigits(r.garments.length)} لباس · ${faDigits(r.garments.where((g) => g.status == GarmentStatus.ready).length)} داخل قفسه'
                        ' · ${jalaliFromIso(r.createdAt)}'),
                    trailing: const Icon(Icons.chevron_left),
                  ),
              ]),
            )
          else if (_inv == null)
            const EmptyState('شمارهٔ فاکتور را بدون کد شعبه وارد کنید (یا بارکد لباس را اسکن کنید).', icon: Icons.qr_code_2)
          else
            _invoicePanel(_inv!),
        ]),
      ),
      const VerticalDivider(width: 1),
      Expanded(flex: 2, child: _shelfGrid()),
    ]);
  }

  Widget _garmentRow(Garment g, bool canDeliver) {
    final inShelf = g.status == GarmentStatus.ready;
    final working = g.status == GarmentStatus.registered;
    final closed = g.status == GarmentStatus.delivered || g.status == GarmentStatus.returned;
    final history = [
      if (g.readyAt.isNotEmpty) 'آماده تحویل: ${_when(g.readyAt)}',
      if (g.deliveredAt.isNotEmpty) 'خروج از قفسه و تحویل: ${_when(g.deliveredAt)}',
    ];
    return CheckboxListTile(
      // لباس در حال کار: تیک = قرار دادن در قفسه؛ لباس داخل قفسه: تیک = انتخاب برای تحویل
      value: _selected.contains(g.id),
      onChanged: closed || !canDeliver
          ? null
          : (v) {
              if (working && v == true && !_selected.contains(g.id)) {
                _store(g);
              } else {
                setState(() => v == true ? _selected.add(g.id) : _selected.remove(g.id));
              }
            },
      title: Row(children: [
        Expanded(child: Text('لباس ${faDigits(g.code)} — ${g.modelName}')),
        StatusChip(
          inShelf ? 'آماده تحویل • قفسه ${faDigits(g.shelfCode)}' : GarmentStatus.label(g.status),
          color: garmentStatusColor(g.status),
        ),
      ]),
      subtitle: Text('${money(g.total)}${history.isEmpty ? '' : '\n${history.join('\n')}'}'),
      isThreeLine: history.isNotEmpty,
      secondary: working || inShelf
          ? IconButton(
              tooltip: inShelf ? 'تغییر جای قفسه' : 'قرار دادن در قفسه',
              icon: const Icon(Icons.move_to_inbox),
              onPressed: () => _store(g),
            )
          : null,
    );
  }

  Widget _invoicePanel(Invoice inv) {
    final selectedTotal = inv.garments.where((g) => _selected.contains(g.id)).fold<int>(0, (a, g) => a + g.total);
    final canDeliver = inv.status != InvoiceStatus.returned;
    return SectionCard(
      title: 'فاکتور ${faDigits(inv.invoiceNo)} — ${inv.customer.name}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
         Padding(
          padding: EdgeInsets.only(bottom: 6),
          child: Text(
            'لباس «در حال کار» را که آماده شد تیک بزنید تا در قفسه قرار بگیرد. لباس‌های داخل قفسه برای تحویل انتخاب می‌شوند.',
            style: TextStyle(color: Ui.muted, fontSize: 12),
          ),
        ),
        for (final g in inv.garments) _garmentRow(g, canDeliver),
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
    final units = widget.state.settings.shelfUnits;
    final known = {for (final u in units) ...u.allCodes};
    final orphans = _shelf.keys.where((k) => !known.contains(k)).toList()..sort();
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('${faDigits(_shelf.length)} خانهٔ پر'),
      for (final u in units) ...[
        const SizedBox(height: 14),
        Text(u.name.isEmpty ? 'قفسه' : u.name, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        _unitGrid(u),
      ],
      if (orphans.isNotEmpty) ...[
        const SizedBox(height: 14),
        const Text('خانه‌های پر بیرون از قفسه‌های فعلی (تنظیمات تغییر کرده)',
            style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Wrap(children: [for (final k in orphans) SizedBox(width: 70, child: _cell(k))]),
      ],
    ]);
  }

  Widget _unitGrid(ShelfUnit u) {
    Widget hdr(String t) => Expanded(
        child: Center(child: Text(faDigits(t), style:  TextStyle(fontSize: 11, color: Ui.muted))));
    return Column(children: [
      Row(children: [
        const SizedBox(width: 22),
        for (var c = 0; c < u.cols; c++) hdr(u.colLabel(c)),
      ]),
      for (var r = 0; r < u.rows; r++)
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Row(children: [
            SizedBox(width: 22, child: Center(child: Text(faDigits(u.rowLabel(r)), style:  TextStyle(fontSize: 11, color: Ui.muted)))),
            for (var c = 0; c < u.cols; c++) Expanded(child: _cell(u.code(r, c))),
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
                _code.text = garment;
                _find(garment);
              }
            : null,
        child: Container(
          margin: const EdgeInsets.all(2),
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: full ? Colors.green.shade100 : (Ui.dark ? Ui.blue : Colors.white),
            border: Border.all(color: full ? Colors.green.shade400 : (Ui.dark ? Ui.gold : Colors.grey.shade300)),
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
