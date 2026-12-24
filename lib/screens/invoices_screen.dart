import 'invoice_print.dart';
import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../models/models.dart';
import '../widgets/ui.dart';
import 'invoice_dialogs.dart';

/// فهرست فاکتورهای ثبت‌شده با جست‌وجو، دریافت وجه و برگشت
class InvoicesScreen extends StatefulWidget {
  const InvoicesScreen({super.key, required this.state, required this.onOpen});
  final AppState state;
  final Future<void> Function(Invoice?) onOpen;

  @override
  State<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends State<InvoicesScreen> {
  static const _pageSize = 40;
  final _search = TextEditingController();
  List<Invoice> _items = [];
  int _page = 0;
  bool _loading = true;
  bool _hasMore = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final rows = await widget.state.db.invoices(
      query: _search.text,
      limit: _pageSize + 1,
      offset: _page * _pageSize,
    );
    if (!mounted) return;
    setState(() {
      _hasMore = rows.length > _pageSize;
      _items = rows.take(_pageSize).toList();
      _loading = false;
    });
  }

  Future<void> _openForEdit(Invoice inv) async {
    if (inv.status == InvoiceStatus.returned) {
      await widget.onOpen(inv);
      return;
    }
    final ok = await confirm(context, 'ویرایش فاکتور',
        'فاکتور \u2066${faDigits(inv.invoiceNo)}\u2069 برای ویرایش باز شود؟',
        ok: 'باز کردن');
    if (ok) await widget.onOpen(inv);
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _search,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: 'جست‌وجو با شماره فاکتور، شماره لباس، مشتری یا همراه',
              ),
              onSubmitted: (_) {
                _page = 0;
                _load();
              },
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(
            tooltip: 'به‌روزرسانی',
            onPressed: () {
              _page = 0;
              _load();
            },
            icon: const Icon(Icons.refresh),
          ),
        ]),
      ),
      Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _items.isEmpty
                ? const EmptyState('فاکتوری پیدا نشد.')
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _items.length,
                    itemBuilder: (_, i) => _tile(_items[i]),
                  ),
      ),
      if (_page > 0 || _hasMore)
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(
              onPressed: _page > 0
                  ? () {
                      _page--;
                      _load();
                    }
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
            Text('صفحه ${faDigits(_page + 1)}'),
            IconButton(
              onPressed: _hasMore
                  ? () {
                      _page++;
                      _load();
                    }
                  : null,
              icon: const Icon(Icons.chevron_left),
            ),
          ]),
        ),
    ]);
  }

  Widget _tile(Invoice inv) {
    final ready = inv.garments.where((g) => g.status == GarmentStatus.ready).length;
    final delivered = inv.garments.where((g) => g.status == GarmentStatus.delivered).length;
    final returned = inv.status == InvoiceStatus.returned;
    return Card(
      child: ListTile(
        onTap: () => _openForEdit(inv),
        title: Row(children: [
          Text('فاکتور ${faDigits(inv.invoiceNo)}', style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(width: 8),
          Expanded(child: Text(inv.customer.name, overflow: TextOverflow.ellipsis)),
          if (returned)
            StatusChip('برگشت‌خورده', color: Colors.red.shade700)
          else
            StatusChip(inv.paymentLabel,
                color: inv.remaining <= 0 ? Colors.green.shade700 : Colors.orange.shade800),
        ]),
        subtitle: Text(
          '${faDigits(inv.garments.length)} لباس · آماده ${faDigits(ready)} · تحویل ${faDigits(delivered)}'
          ' · ${jalaliFromIso(inv.createdAt)}'
          '${inv.customer.phone.isEmpty ? '' : ' · ${faDigits(inv.customer.phone)}'}\n'
          'مبلغ ${money(inv.payable)} · پرداخت ${money(inv.paidAmount)} · مانده ${money(inv.remaining)}',
        ),
        isThreeLine: true,
        trailing: returned
            ? null
            : PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'print') {
                    await showCustomerInvoicePrint(context, widget.state, inv);
                    return;
                  }
                  if (v == 'printAll') {
                    await showInvoicePrint(context, widget.state, inv);
                    return;
                  }
                  final changed = v == 'pay'
                      ? await showPaymentDialog(context, widget.state, inv)
                      : await showReturnDialog(context, widget.state, inv);
                  if (changed) _load();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'print', child: Text('چاپ فاکتور مشتری')),
                  PopupMenuItem(value: 'printAll', child: Text('چاپ برگهٔ لباس‌ها')),
                  PopupMenuItem(value: 'pay', child: Text('دریافت وجه')),
                  PopupMenuItem(value: 'return', child: Text('برگشت و بازپرداخت')),
                ],
              ),
      ),
    );
  }
}
