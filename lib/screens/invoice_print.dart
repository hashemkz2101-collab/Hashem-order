// پیش‌نمایش و چاپ فاکتور: برای هر لباس یک برگ A4 (تپه، جان‌تک/ول، مدل، آستین، …)
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/invoice_sheet.dart';
import '../designer/design_models.dart';
import '../models/models.dart';
import '../widgets/ui.dart';

/// اندازهٔ منطقی برگ A4 (۹۶ نقطه در اینچ)
const double _pageW = 794;
const double _pageH = 1123;


const _ink = Color(0xFF111111);
const _grey = Color(0xFFD9D9D9);

Widget _cellBox(String text, {double? width, bool bold = false, bool fill = false, double size = 20, bool center = false}) {
  return Container(
    width: width,
    alignment: center ? Alignment.center : AlignmentDirectional.centerStart,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(color: fill ? _grey : Colors.white, border: Border.all(color: _ink, width: 1.2)),
    child: Text(text, style: TextStyle(fontSize: size, fontWeight: bold ? FontWeight.bold : FontWeight.w500, color: _ink)),
  );
}

Widget _logoBox(String path, String complexName, String branchName) {
  Widget text() => Text(complexName.isNotEmpty ? complexName : branchName,
      textAlign: TextAlign.center, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: _ink));
  if (path.isNotEmpty && File(path).existsSync()) {
    return SizedBox(height: 84, child: Image.file(File(path), fit: BoxFit.contain, errorBuilder: (_, __, ___) => text()));
  }
  return text();
}

/// سرصفحهٔ مشترک برگ لباس و فاکتور مشتری: راست = مشتری، وسط = لوگو و شماره، چپ = شعبه/تاریخ/کاربر
Widget _headerBox({
  required String logoPath,
  required String complexName,
  required String branchName,
  required String invoiceNo,
  required String subCode,
  required String customerName,
  required String customerPhone,
  required String printLine,
  required String date,
  required String userName,
  required String orderLine,
}) {
  const b20 = TextStyle(fontSize: 20, fontWeight: FontWeight.bold);
  const b17 = TextStyle(fontSize: 17, fontWeight: FontWeight.bold);
  return Container(
    decoration: BoxDecoration(border: Border.all(color: _ink, width: 1.6)),
    padding: const EdgeInsets.all(12),
    child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Expanded(
        flex: 3,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('نام: $customerName', style: b20),
          const SizedBox(height: 8),
          Text('همراه: ${faDigits(customerPhone)}', style: b20),
          if (printLine.isNotEmpty) ...[const SizedBox(height: 8), Text(printLine, style: b20)],
        ]),
      ),
      Expanded(
        flex: 3,
        child: Column(children: [
          _logoBox(logoPath, complexName, branchName),
          const SizedBox(height: 6),
          Text('شماره: ${faDigits(invoiceNo)}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          if (subCode.isNotEmpty) Text(subCode, style: const TextStyle(fontSize: 14)),
        ]),
      ),
      Expanded(
        flex: 3,
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(branchName.isEmpty ? '' : 'شعبه $branchName', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text('تاریخ: $date', style: b17),
          Text('نام کاربر: $userName', style: b17),
          if (orderLine.isNotEmpty) Text(orderLine, style: b17),
        ]),
      ),
    ]),
  );
}

Widget _footerBox(List<String> lines) => Column(children: [
      Container(height: 3, color: _ink),
      const SizedBox(height: 8),
      for (final l in lines)
        Text(l, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
    ]);

/// قاب یک برگ A4
Widget _pageFrame(List<Widget> children) => Directionality(
      textDirection: TextDirection.rtl,
      child: DefaultTextStyle(
        style: const TextStyle(fontFamily: 'Vazirmatn', color: _ink),
        child: Container(
          width: _pageW,
          height: _pageH,
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(44, 40, 44, 36),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ),
    );

Future<void> showInvoicePrint(BuildContext context, AppState state, Invoice invoice, {String? onlyGarmentId}) async {
  final designs = <String, GarmentDesign>{};
  for (final g in invoice.garments) {
    final json = await state.db.loadDesignJson(g.id);
    if (json != null) designs[g.id] = GarmentDesign.decode(g.id, json);
  }
  final sheets = InvoiceSheet.build(
    invoice: invoice,
    settings: state.settings,
    designs: designs,
    userName: state.user?.displayName ?? '',
    onlyGarmentId: onlyGarmentId,
  );
  if (!context.mounted) return;
  if (sheets.isEmpty) {
    showMessage(context, 'این فاکتور لباسی برای چاپ ندارد.', error: true);
    return;
  }
  await showDialog<void>(
      context: context,
      builder: (_) => _InvoicePrintDialog(
          pages: [for (final s in sheets) InvoiceSheetView(sheet: s)], invoiceNo: invoice.invoiceNo));
}

class _InvoicePrintDialog extends StatefulWidget {
  const _InvoicePrintDialog({required this.pages, required this.invoiceNo});
  final List<Widget> pages;
  final String invoiceNo;

  @override
  State<_InvoicePrintDialog> createState() => _InvoicePrintDialogState();
}

class _InvoicePrintDialogState extends State<_InvoicePrintDialog> {
  late final List<GlobalKey> _keys = [for (final _ in widget.pages) GlobalKey()];
  bool _busy = false;

  Future<Uint8List> _capture(GlobalKey key) async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.5);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }

  Future<void> _print() async {
    setState(() => _busy = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final doc = pw.Document();
      for (final k in _keys) {
        final png = await _capture(k);
        final img = pw.MemoryImage(png);
        doc.addPage(pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.FullPage(ignoreMargins: true, child: pw.Image(img, fit: pw.BoxFit.fill)),
        ));
      }
      final bytes = await doc.save();
      await Printing.layoutPdf(
        name: 'فاکتور ${widget.invoiceNo}',
        format: PdfPageFormat.a4,
        onLayout: (_) async => bytes,
      );
    } catch (e) {
      if (mounted) showMessage(context, 'چاپ انجام نشد: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 900),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Text('چاپ فاکتور ${faDigits(widget.invoiceNo)} (${faDigits(widget.pages.length)} برگ)',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const Spacer(),
              FilledButton.icon(
                onPressed: _busy ? null : _print,
                icon: const Icon(Icons.print),
                label: Text(_busy ? 'در حال آماده‌سازی…' : 'چاپ'),
              ),
              const SizedBox(width: 8),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('بستن')),
            ]),
          ),
          const Divider(height: 1),
          Expanded(
            child: Container(
              color: Colors.grey.shade300,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Column(children: [
                  for (var i = 0; i < widget.pages.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: AspectRatio(
                        aspectRatio: _pageW / _pageH,
                        child: FittedBox(
                          child: RepaintBoundary(
                            key: _keys[i],
                            child: widget.pages[i],
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// برگ فاکتور با اندازهٔ ثابت A4
class InvoiceSheetView extends StatelessWidget {
  const InvoiceSheetView({super.key, required this.sheet});
  final InvoiceSheet sheet;

  static const _ink = Color(0xFF111111);
  static const _grey = Color(0xFFD9D9D9);

  Widget _cell(String text, {double? width, bool bold = false, bool fill = false, double size = 20, TextAlign align = TextAlign.start}) {
    return Container(
      width: width,
      alignment: AlignmentDirectional.centerStart,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: fill ? _grey : Colors.white, border: Border.all(color: _ink, width: 1.2)),
      child: Text(text,
          textAlign: align,
          style: TextStyle(fontSize: size, fontWeight: bold ? FontWeight.bold : FontWeight.w500, color: _ink)),
    );
  }

  Widget _row(SheetRow r) {
    const h = 58.0;
    if (r.split) {
      return SizedBox(
        height: h,
        child: Row(children: [
          _cell(r.label, width: 110, bold: true, fill: true),
          Expanded(child: _cell(r.value)),
          _cell(r.label2, width: 90, bold: true, fill: true),
          Expanded(child: _cell(r.value2)),
        ]),
      );
    }
    return SizedBox(
      height: h,
      child: Row(children: [
        _cell(r.label, width: 110, bold: true, fill: true),
        Expanded(child: _cell(r.value)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final footerLines = [
      if (sheet.address.isNotEmpty) 'آدرس: ${sheet.address}',
      if (sheet.phone.isNotEmpty) 'تلفن: ${faDigits(sheet.phone)}',
      if (sheet.footer.isNotEmpty) sheet.footer,
    ];
    return Directionality(
      textDirection: TextDirection.rtl,
      child: DefaultTextStyle(
        style: const TextStyle(fontFamily: 'Vazirmatn', color: _ink),
        child: Container(
          width: _pageW,
          height: _pageH,
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(44, 40, 44, 36),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _headerBox(
              logoPath: sheet.logoPath,
              complexName: sheet.complexName,
              branchName: sheet.branchName,
              invoiceNo: sheet.invoiceNo,
              subCode: sheet.garmentCode.isEmpty ? '' : 'لباس: ${faDigits(sheet.garmentCode)}',
              customerName: sheet.customerName,
              customerPhone: sheet.customerPhone,
              printLine: 'نوع چاپ: ${sheet.printType}${sheet.urgent ? ' (فوری)' : ' (عادی)'}',
              date: sheet.date,
              userName: sheet.userName,
              orderLine: 'سفارش: ${faDigits(sheet.pageNo)} از ${faDigits(sheet.pageCount)}',
            ),
            const SizedBox(height: 10),
            for (final r in sheet.rows) _row(r),
            const SizedBox(height: 14),
            // پایین: راست = جدول اندازه‌ها، چپ = مبالغ
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 150,
                child: Column(children: [
                  for (final s in sheet.sizes) SizedBox(height: 50, child: _cell(s, size: 22, bold: true)),
                ]),
              ),
              const Spacer(),
              SizedBox(
                width: 330,
                child: Column(children: [
                  for (final e in [
                    ('جمع کل فاکتور', sheet.total),
                    ('مبلغ سفارش', sheet.orderAmount),
                    ('بیعانه', sheet.deposit),
                    ('باقیمانده', sheet.remaining),
                  ])
                    SizedBox(
                      height: 48,
                      child: Row(children: [
                        _cell(e.$1, width: 150, bold: true, fill: true, size: 18),
                        Expanded(child: _cell(e.$2, size: 20, bold: true)),
                      ]),
                    ),
                ]),
              ),
            ]),
            const Spacer(),
            Container(height: 3, color: _ink),
            const SizedBox(height: 8),
            for (final l in footerLines)
              Text(l, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }
}

/// فاکتور مشتری: هر لباس یک ردیف (شرح و مبلغ)، پایین جمع مبالغ، تخفیف، بیعانه و باقیمانده
class CustomerInvoiceView extends StatelessWidget {
  const CustomerInvoiceView({super.key, required this.invoice, required this.lines, required this.showTotals});
  final CustomerInvoice invoice;
  final List<CustomerLine> lines;
  final bool showTotals;

  @override
  Widget build(BuildContext context) {
    final inv = invoice;
    final footerLines = [
      if (inv.address.isNotEmpty) 'آدرس: ${inv.address}',
      if (inv.phone.isNotEmpty) 'تلفن: ${faDigits(inv.phone)}',
      if (inv.footer.isNotEmpty) inv.footer,
    ];
    return _pageFrame([
      _headerBox(
        logoPath: inv.logoPath,
        complexName: inv.complexName,
        branchName: inv.branchName,
        invoiceNo: inv.invoiceNo,
        subCode: '',
        customerName: inv.customerName,
        customerPhone: inv.customerPhone,
        printLine: '',
        date: inv.date,
        userName: inv.userName,
        orderLine: '',
      ),
      const SizedBox(height: 10),
      SizedBox(
        height: 46,
        child: Row(children: [
          _cellBox('ردیف', width: 70, bold: true, fill: true, center: true),
          Expanded(child: _cellBox('شرح (دسته - مدل - نوع چاپ - کد تپه)', bold: true, fill: true, size: 18)),
          _cellBox('مبلغ (تومان)', width: 190, bold: true, fill: true, size: 18),
        ]),
      ),
      for (final l in lines)
        SizedBox(
          height: 62,
          child: Row(children: [
            _cellBox(faDigits(l.no), width: 70, center: true),
            Expanded(child: _cellBox(l.text, size: 18)),
            _cellBox(l.amount, width: 190, bold: true),
          ]),
        ),
      const Spacer(),
      if (showTotals)
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: SizedBox(
            width: 380,
            child: Column(children: [
              for (final e in [
                ('جمع مبالغ', inv.subtotal),
                ('تخفیف', inv.discount),
                ('جمع کل فاکتور', inv.payable),
                ('بیعانه', inv.deposit),
                ('باقیمانده', inv.remaining),
              ])
                SizedBox(
                  height: 48,
                  child: Row(children: [
                    _cellBox(e.$1, width: 160, bold: true, fill: true, size: 18),
                    Expanded(child: _cellBox(e.$2, size: 20, bold: true)),
                  ]),
                ),
            ]),
          ),
        )
      else
        const Text('ادامه در برگ بعد', textAlign: TextAlign.center, style: TextStyle(fontSize: 14)),
      const SizedBox(height: 14),
      _footerBox(footerLines),
    ]);
  }
}

Future<void> showCustomerInvoicePrint(BuildContext context, AppState state, Invoice invoice) async {
  final designs = <String, GarmentDesign>{};
  for (final g in invoice.garments) {
    final json = await state.db.loadDesignJson(g.id);
    if (json != null) designs[g.id] = GarmentDesign.decode(g.id, json);
  }
  final ci = CustomerInvoice.build(
    invoice: invoice,
    settings: state.settings,
    designs: designs,
    userName: state.user?.displayName ?? '',
  );
  if (!context.mounted) return;
  if (ci.lines.isEmpty) {
    showMessage(context, 'این فاکتور لباسی برای چاپ ندارد.', error: true);
    return;
  }
  const perPage = 11;
  final pages = <Widget>[];
  for (var i = 0; i < ci.lines.length; i += perPage) {
    final end = (i + perPage).clamp(0, ci.lines.length);
    pages.add(CustomerInvoiceView(invoice: ci, lines: ci.lines.sublist(i, end), showTotals: end >= ci.lines.length));
  }
  await showDialog<void>(context: context, builder: (_) => _InvoicePrintDialog(pages: pages, invoiceNo: invoice.invoiceNo));
}
