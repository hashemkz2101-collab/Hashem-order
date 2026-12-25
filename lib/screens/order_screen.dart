import '../core/ui_colors.dart';
import 'invoice_print.dart';
import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../models/models.dart';
import '../widgets/ui.dart';
import '../data/catalog.dart';
import '../designer/design_models.dart';
import '../designer/designer_screen.dart';
import 'garment_dialog.dart';

/// ثبت سفارش: مشتری، لباس‌ها، تخفیف و پرداخت
class OrderScreen extends StatefulWidget {
  const OrderScreen({super.key, required this.state, this.invoice});
  final AppState state;
  final Invoice? invoice;

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  late Invoice _inv;
  final _name = TextEditingController();
  final _nameFocus = FocusNode();
  final _phone = TextEditingController();
  final _note = TextEditingController();
  final _delivery = TextEditingController();
  final _discount = TextEditingController();
  final _payment = TextEditingController();
  int _newPayment = 0;
  MoneyAccount? _account;
  bool _busy = false;
  bool _dirty = false;

  Catalog? _catalog;
  Map<String, String> _designs = {};

  @override
  void initState() {
    super.initState();
    _inv = widget.invoice?.copy() ?? Invoice(id: newId());
    _name.text = _inv.customer.name;
    _phone.text = _inv.customer.phone;
    _note.text = _inv.note;
    _delivery.text = _inv.deliveryDate;
    _discount.text = _inv.discount == 0 ? '' : money(_inv.discount, withUnit: false);
    _loadCatalog();
  }

  Future<void> _loadDesigns() async {
    final m = await widget.state.db.designStatuses(_inv.id);
    if (mounted) setState(() => _designs = m);
  }

  Future<void> _openDesigner(Garment g) async {
    if (_inv.isDraft || g.code.isEmpty) {
      showMessage(context, 'ابتدا فاکتور را ثبت دائم کنید تا لباس شماره بگیرد.', error: true);
      return;
    }
    if (_dirty) {
      showMessage(context, 'ابتدا تغییرات فاکتور را ثبت کنید.', error: true);
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => DesignerScreen(state: widget.state, invoice: _inv, garment: g),
    ));
    _loadDesigns();
  }

  Future<void> _loadCatalog() async {
    _loadDesigns();
    final c = await Catalog.load(widget.state.db);
    if (!mounted) return;
    setState(() {
      _catalog = c;
      if (c.accounts.isNotEmpty) _account = c.accounts.first;
    });
  }

  void _syncFields() {
    _inv.customer.name = _name.text.trim();
    _inv.customer.phone = enDigits(_phone.text.trim());
    _inv.note = _note.text.trim();
    _inv.deliveryDate = _delivery.text.trim();
    _inv.discount = parseInt(_discount.text) ?? 0;
  }

  void _changed() => setState(() => _dirty = true);

  Future<void> _editGarment([Garment? g]) async {
    final c = _catalog;
    if (c == null) return;
    if (c.models.isEmpty) {
      showMessage(context, 'هنوز هیچ مدلی تعریف نشده است. از تنظیمات › مدل‌ها مدل اضافه کنید.', error: true);
      return;
    }
    if (g != null && (g.status == GarmentStatus.delivered || g.status == GarmentStatus.returned)) {
      showMessage(context, 'لباس تحویل‌شده یا برگشتی قابل ویرایش نیست.', error: true);
      return;
    }
    final result = await showDialog<Garment>(
      context: context,
      builder: (_) => GarmentDialog(
        catalog: c,
        settings: widget.state.settings,
        garment: g?.copy() ?? Garment(id: newId()),
      ),
    );
    if (result == null) return;
    setState(() {
      final i = _inv.garments.indexWhere((x) => x.id == result.id);
      if (i >= 0) {
        _inv.garments[i] = result;
      } else {
        _inv.garments.add(result);
      }
      _dirty = true;
    });
  }

  Future<void> _removeGarment(Garment g) async {
    if (g.status != GarmentStatus.registered) {
      showMessage(context, 'فقط لباسی که هنوز آماده یا تحویل نشده قابل حذف است.', error: true);
      return;
    }
    final ok = await confirm(context, 'حذف لباس', 'لباس ${g.code.isEmpty ? g.modelName : faDigits(g.code)} حذف شود؟',
        ok: 'حذف');
    if (!ok) return;
    setState(() {
      _inv.garments.removeWhere((x) => x.id == g.id);
      _dirty = true;
    });
  }

  Future<void> _saveDraft() async {
    _syncFields();
    setState(() => _busy = true);
    final ok = await guard(context, () async {
      await widget.state.db.saveDraft(_inv);
      return true;
    }, success: 'فاکتور موقت ذخیره شد.');
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok == true) _dirty = false;
    });
  }

  Future<void> _finalize() async {
    _syncFields();
    if (_newPayment > _inv.remaining && _inv.remaining >= 0) {
      final go = await confirm(context, 'مبلغ بیشتر از مانده',
          'مبلغ پرداخت از ماندهٔ فاکتور بیشتر است و مشتری بستانکار می‌شود. ادامه می‌دهید؟');
      if (!go) return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    final wasDraft = _inv.isDraft;
    final r = await guard(
      context,
      () => widget.state.db.finalizeInvoice(
        _inv,
        branchCode: widget.state.settings.branchCode,
        userName: widget.state.userName,
        newPayment: _newPayment,
        account: _account,
      ),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r != null) {
        _inv = r;
        _dirty = false;
        _newPayment = 0;
        _payment.clear();
      }
    });
    if (r != null) {
      showMessage(context,
          wasDraft ? 'فاکتور ${faDigits(r.invoiceNo)} ثبت دائم شد.' : 'تغییرات فاکتور ${faDigits(r.invoiceNo)} ثبت شد.');
    }
  }

  Future<bool> _confirmLeave() async {
    if (!_dirty) return true;
    return confirm(context, 'تغییرات ذخیره نشده', 'تغییرات این فاکتور ذخیره نشده است. خارج می‌شوید؟', ok: 'خروج');
  }

  @override
  Widget build(BuildContext context) {
    final title = _inv.invoiceNo.isEmpty ? 'فاکتور جدید' : 'فاکتور ${faDigits(_inv.invoiceNo)}';
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _confirmLeave()) {
          _dirty = false;
          nav.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Row(children: [
            Text(title),
            const SizedBox(width: 12),
            StatusChip(InvoiceStatus.label(_inv.status)),
          ]),
        ),
        body: _catalog == null
            ? const Center(child: CircularProgressIndicator())
            : LayoutBuilder(builder: (context, box) {
                final wide = box.maxWidth > 1000;
                final left = _buildMain();
                final right = _buildSummary();
                if (wide) {
                  return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(flex: 3, child: left),
                    SizedBox(width: 380, child: right),
                  ]);
                }
                return ListView(children: [left, right]);
              }),
      ),
    );
  }

  Widget _buildMain() {
    final returned = _inv.status == InvoiceStatus.returned;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionCard(
          title: 'مشتری',
          child: Wrap(spacing: 12, runSpacing: 12, children: [
            SizedBox(width: 320, child: _customerNameField()),
            SizedBox(
              width: 220,
              child: TextField(
                controller: _phone,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(labelText: 'شماره همراه'),
                onChanged: (_) => _changed(),
              ),
            ),
            SizedBox(
              width: 220,
              child: TextField(
                controller: _delivery,
                decoration: const InputDecoration(labelText: 'تاریخ تحویل', hintText: '۱۴۰۵/۱۰/۱۵'),
                onChanged: (_) => _changed(),
              ),
            ),
          ]),
        ),
        SectionCard(
          title: 'لباس‌های فاکتور (${faDigits(_inv.garments.length)})',
          actions: [
            if (!returned)
              FilledButton.tonalIcon(
                onPressed: () => _editGarment(),
                icon: const Icon(Icons.add),
                label: const Text('افزودن لباس'),
              ),
          ],
          child: _inv.garments.isEmpty
              ? const EmptyState('هنوز لباسی اضافه نشده است.', icon: Icons.checkroom)
              : Column(children: [for (final g in _inv.garments) _garmentTile(g)]),
        ),
        SectionCard(
          title: 'توضیحات',
          child: TextField(
            controller: _note,
            maxLines: 3,
            decoration: const InputDecoration(hintText: 'توضیحات فاکتور'),
            onChanged: (_) => _changed(),
          ),
        ),
      ]),
    );
  }

  Widget _customerNameField() {
    return RawAutocomplete<Customer>(
      textEditingController: _name,
      focusNode: _nameFocus,
      displayStringForOption: (c) => c.name,
      optionsBuilder: (v) => widget.state.db.findCustomers(v.text),
      onSelected: (c) {
        _phone.text = c.phone;
        _changed();
      },
      fieldViewBuilder: (context, controller, focus, onSubmit) => TextField(
        controller: controller,
        focusNode: focus,
        decoration: const InputDecoration(
          labelText: 'نام و نام خانوادگی *',
          helperText: 'پیشنهادها از مشتری‌های ذخیره‌شده این دستگاه است.',
        ),
        onChanged: (_) => _changed(),
      ),
      optionsViewBuilder: (context, onSelected, options) => Align(
        alignment: Alignment.topRight,
        child: Material(
          elevation: 4,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320, maxHeight: 260),
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final c in options)
                  ListTile(
                    dense: true,
                    title: Text(c.name),
                    subtitle: Text(faDigits(c.phone)),
                    onTap: () => onSelected(c),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _printCustomerInvoice() {
    if (_inv.invoiceNo.isEmpty) {
      showMessage(context, 'ابتدا فاکتور را ثبت دائم کنید تا شماره بگیرد.', error: true);
      return;
    }
    showCustomerInvoicePrint(context, widget.state, _inv);
  }

  void _printInvoice(Garment? g) {
    if (_inv.invoiceNo.isEmpty) {
      showMessage(context, 'ابتدا فاکتور را ثبت دائم کنید تا شماره بگیرد.', error: true);
      return;
    }
    showInvoicePrint(context, widget.state, _inv, onlyGarmentId: g?.id);
  }

  Widget _garmentTile(Garment g) {
    final details = <String>[
      if (g.categoryName.isNotEmpty) g.categoryName,
      if (g.printTypeName.isNotEmpty) g.printTypeName,
      g.urgent ? 'فوری' : 'عادی',
      if (g.copies > 1) '${faDigits(g.copies)} کپی',
      if (g.mainCode.isNotEmpty) 'تپه: ${faDigits(g.mainCode)}',
      if (g.scarf) 'روسری',
      if (g.jantak) 'جان‌تک',
      if (g.cutting) 'برش',
      if (g.shelfCode.isNotEmpty) 'قفسه ${faDigits(g.shelfCode)}',
    ];
    final editable = g.status == GarmentStatus.registered || g.status == GarmentStatus.ready;
    return Card(
      color: Ui.dark ? null : Colors.white,
      child: ListTile(
        leading: CircleAvatar(child: Text(faDigits(g.code.isEmpty ? '-' : g.code.split('-').last))),
        title: Row(children: [
          Expanded(
            child: Text('${g.modelName}${g.modelCode.isEmpty ? '' : ' (${faDigits(g.modelCode)})'}'
                '${g.code.isEmpty ? '' : ' · لباس ${faDigits(g.code)}'}'),
          ),
          StatusChip(GarmentStatus.label(g.status), color: garmentStatusColor(g.status)),
        ]),
        subtitle: Text('${details.join(' · ')}${g.note.isEmpty ? '' : '\n${g.note}'}'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(money(g.total), style: const TextStyle(fontWeight: FontWeight.bold)),
          if (editable)
            IconButton(tooltip: 'ویرایش', icon: const Icon(Icons.edit), onPressed: () => _editGarment(g)),
          if (g.status != GarmentStatus.returned)
            IconButton(tooltip: 'چاپ برگهٔ این لباس', icon: const Icon(Icons.print_outlined), onPressed: () => _printInvoice(g)),
          if (g.status != GarmentStatus.returned)
            TextButton.icon(
              onPressed: () => _openDesigner(g),
              icon: Icon(Icons.brush_outlined,
                  color: _designs[g.id] == DesignStatus.approved ? Colors.green.shade700 : null),
              label: Text(_designs[g.id] == null ? 'طراحی' : DesignStatus.label(_designs[g.id]!)),
            ),
          if (g.status == GarmentStatus.registered)
            IconButton(
                tooltip: 'حذف', icon: const Icon(Icons.delete_outline), onPressed: () => _removeGarment(g)),
        ]),
      ),
    );
  }

  Widget _buildSummary() {
    _inv.discount = parseInt(_discount.text) ?? 0;
    final remainingAfter = _inv.remaining - _newPayment;
    final returned = _inv.status == InvoiceStatus.returned;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
      child: SectionCard(
        title: 'جمع فاکتور',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          KeyValue('جمع قبل از تخفیف', money(_inv.subtotal)),
          const SizedBox(height: 8),
          MoneyField(controller: _discount, label: 'تخفیف (تومان)', onChanged: (_) => _changed()),
          const SizedBox(height: 8),
          KeyValue('مبلغ قابل پرداخت', money(_inv.payable), bold: true),
          KeyValue('پرداخت‌شده تا کنون', money(_inv.paidAmount)),
          const Divider(height: 24),
          if (!returned) ...[
            MoneyField(
              controller: _payment,
              label: 'مبلغ پرداخت‌شده (تومان)',
              onChanged: (v) => setState(() => _newPayment = v),
            ),
            const SizedBox(height: 8),
            AccountPicker(
              accounts: _catalog!.accounts,
              value: _account,
              onChanged: (a) => setState(() => _account = a),
            ),
            const SizedBox(height: 8),
          ],
          KeyValue(
            remainingAfter >= 0 ? 'مانده مشتری' : 'بستانکاری مشتری',
            money(remainingAfter.abs()),
            bold: true,
            color: remainingAfter > 0 ? Colors.red.shade700 : Colors.green.shade700,
          ),
          const SizedBox(height: 16),
          if (_inv.isDraft)
            OutlinedButton.icon(
              onPressed: _busy ? null : _saveDraft,
              icon: const Icon(Icons.save_outlined),
              label: const Text('ذخیره موقت'),
            ),
          const SizedBox(height: 8),
          if (!returned)
            FilledButton.icon(
              onPressed: _busy ? null : _finalize,
              icon: const Icon(Icons.check_circle_outline),
              label: Text(_inv.isDraft ? 'ثبت دائم فاکتور' : 'ثبت تغییرات و پرداخت'),
            ),
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            onPressed: _busy ? null : _printCustomerInvoice,
            icon: const Icon(Icons.receipt_long),
            label: const Text('چاپ فاکتور مشتری'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _printInvoice(null),
            icon: const Icon(Icons.print),
            label: const Text('چاپ برگهٔ همهٔ لباس‌ها'),
          ),
          if (_inv.registeredBy.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('ثبت‌کننده: ${_inv.registeredBy} · ${jalaliFromIso(_inv.finalizedAt)}',
                style: const TextStyle(color: Colors.grey, fontSize: 12)),
          ],
          if (returned && _inv.returnReason.isNotEmpty)
            Text('دلیل برگشت: ${_inv.returnReason}', style: TextStyle(color: Colors.red.shade700)),
        ]),
      ),
    );
  }
}
