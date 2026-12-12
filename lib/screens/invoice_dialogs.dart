import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../models/models.dart';
import '../widgets/ui.dart';

/// دریافت وجه برای فاکتور دائم
Future<bool> showPaymentDialog(BuildContext context, AppState state, Invoice inv) async {
  final accounts = await state.db.accounts(onlyActive: true);
  if (!context.mounted) return false;
  final amount = TextEditingController(text: inv.remaining > 0 ? money(inv.remaining, withUnit: false) : '');
  MoneyAccount? account = accounts.firstOrNull;
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) => AlertDialog(
        title: Text('دریافت وجه — فاکتور ${faDigits(inv.invoiceNo)}'),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            KeyValue('مبلغ قابل پرداخت', money(inv.payable)),
            KeyValue('پرداخت‌شده', money(inv.paidAmount)),
            KeyValue('مانده', money(inv.remaining), bold: true),
            const SizedBox(height: 12),
            MoneyField(controller: amount, label: 'مبلغ دریافتی'),
            const SizedBox(height: 12),
            AccountPicker(accounts: accounts, value: account, onChanged: (a) => setState(() => account = a)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('انصراف')),
          FilledButton(
            onPressed: () async {
              final v = parseInt(amount.text) ?? 0;
              if (account == null) {
                showMessage(c, 'حساب دریافت وجه را انتخاب کنید.', error: true);
                return;
              }
              final ok = await guard(c, () => state.db.addPayment(inv, v, account!, state.userName));
              if (ok != null && c.mounted) Navigator.pop(c, true);
            },
            child: const Text('ثبت دریافت'),
          ),
        ],
      ),
    ),
  );
  if (r == true) state.dataChanged();
  return r ?? false;
}

/// برگشت کل فاکتور یا بازپرداخت/برگشت لباس
Future<bool> showReturnDialog(BuildContext context, AppState state, Invoice inv) async {
  final accounts = await state.db.accounts(onlyActive: true);
  if (!context.mounted) return false;
  final refund = TextEditingController();
  final reason = TextEditingController();
  MoneyAccount? account = accounts.firstOrNull;
  bool whole = false;
  final selected = <String>{};
  final candidates = inv.garments.where((g) => g.status != GarmentStatus.returned).toList();

  final r = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) => AlertDialog(
        title: Text('برگشت و بازپرداخت — فاکتور ${faDigits(inv.invoiceNo)}'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('کل دریافتی: ${money(inv.paidAmount + inv.refundedAmount)}'
                  ' · بازپرداخت‌شده: ${money(inv.refundedAmount)}'),
              Text('ماندهٔ قابل بازپرداخت: ${money(inv.paidAmount)}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('برگشت کل فاکتور'),
                subtitle: const Text('سفارش لغو می‌شود و همهٔ لباس‌ها برگشتی ثبت می‌شوند.'),
                value: whole,
                onChanged: (v) => setState(() => whole = v),
              ),
              if (!whole) ...[
                const Text('لباس‌هایی که برگشت داده می‌شوند:'),
                for (final g in candidates)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: selected.contains(g.id),
                    title: Text('لباس ${faDigits(g.code)} — ${g.modelName}'),
                    subtitle: Text('${GarmentStatus.label(g.status)} · ${money(g.total)}'),
                    onChanged: (v) => setState(() => v == true ? selected.add(g.id) : selected.remove(g.id)),
                  ),
              ],
              const SizedBox(height: 8),
              MoneyField(controller: refund, label: 'مبلغی که اکنون به مشتری برگردانده‌اید'),
              const SizedBox(height: 8),
              AccountPicker(
                  accounts: accounts,
                  value: account,
                  label: 'حساب پرداخت وجه',
                  onChanged: (a) => setState(() => account = a)),
              const SizedBox(height: 8),
              TextField(controller: reason, decoration: const InputDecoration(labelText: 'دلیل برگشت *')),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('انصراف')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () async {
              final amount = parseInt(refund.text) ?? 0;
              if (!whole && selected.isEmpty && amount == 0) {
                showMessage(c, 'مبلغ بازپرداخت یا برگشت لباس را ثبت کنید.', error: true);
                return;
              }
              final ok = await guard(
                c,
                () => state.db.registerReturn(
                  inv,
                  garmentIds: selected,
                  wholeInvoice: whole,
                  refund: amount,
                  account: account,
                  reason: reason.text,
                  userName: state.userName,
                ),
              );
              if (ok != null && c.mounted) Navigator.pop(c, true);
            },
            child: Text(whole ? 'ثبت برگشت فاکتور' : 'ثبت بازپرداخت / برگشت لباس'),
          ),
        ],
      ),
    ),
  );
  if (r == true) state.dataChanged();
  return r ?? false;
}
