import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../models/models.dart';
import '../widgets/ui.dart';

/// فاکتورهای موقت (ذخیره‌شده ولی هنوز دائم‌نشده)
class DraftsScreen extends StatefulWidget {
  const DraftsScreen({super.key, required this.state, required this.onOpen});
  final AppState state;
  final Future<void> Function(Invoice?) onOpen;

  @override
  State<DraftsScreen> createState() => _DraftsScreenState();
}

class _DraftsScreenState extends State<DraftsScreen> {
  final _search = TextEditingController();
  List<Invoice> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rows = await widget.state.db.invoices(statuses: const [InvoiceStatus.draft], query: _search.text, limit: 200);
    if (!mounted) return;
    setState(() {
      _items = rows;
      _loading = false;
    });
  }

  Future<void> _delete(Invoice inv) async {
    final ok = await confirm(context, 'حذف فاکتور موقت', 'فاکتور موقت «${inv.customer.name}» حذف شود؟', ok: 'حذف');
    if (!ok || !mounted) return;
    await guard(context, () => widget.state.db.deleteDraft(inv.id), success: 'فاکتور موقت حذف شد.');
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(16),
        child: TextField(
          controller: _search,
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'جست‌وجوی مشتری یا همراه'),
          onSubmitted: (_) => _load(),
        ),
      ),
      Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _items.isEmpty
                ? const EmptyState('فاکتور موقتی وجود ندارد.')
                : ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (final inv in _items)
                        Card(
                          child: ListTile(
                            onTap: () => widget.onOpen(inv),
                            leading: const Icon(Icons.edit_note),
                            title: Text(inv.customer.name.isEmpty ? 'بدون نام' : inv.customer.name),
                            subtitle: Text('${faDigits(inv.garments.length)} لباس · ${money(inv.payable)}'
                                ' · ${jalaliFromIso(inv.updatedAt)}'),
                            trailing: IconButton(
                              tooltip: 'حذف فاکتور موقت',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _delete(inv),
                            ),
                          ),
                        ),
                    ],
                  ),
      ),
    ]);
  }
}
