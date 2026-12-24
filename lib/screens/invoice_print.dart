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
  await showDialog<void>(context: context, builder: (_) => _InvoicePrintDialog(sheets: sheets, invoiceNo: invoice.invoiceNo));
}

class _InvoicePrintDialog extends StatefulWidget {
  const _InvoicePrintDialog({required this.sheets, required this.invoiceNo});
  final List<InvoiceSheet> sheets;
  final String invoiceNo;

  @override
  State<_InvoicePrintDialog> createState() => _InvoicePrintDialogState();
}

class _InvoicePrintDialogState extends State<_InvoicePrintDialog> {
  late final List<GlobalKey> _keys = [for (final _ in widget.sheets) GlobalKey()];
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
              Text('چاپ فاکتور ${faDigits(widget.invoiceNo)} (${faDigits(widget.sheets.length)} برگ)',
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
                  for (var i = 0; i < widget.sheets.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: AspectRatio(
                        aspectRatio: _pageW / _pageH,
                        child: FittedBox(
                          child: RepaintBoundary(
                            key: _keys[i],
                            child: InvoiceSheetView(sheet: widget.sheets[i]),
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

  BoxDecoration get _box => BoxDecoration(border: Border.all(color: _ink, width: 1.6));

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

  Widget _logo() {
    final p = sheet.logoPath;
    if (p.isNotEmpty && File(p).existsSync()) {
      return SizedBox(height: 84, child: Image.file(File(p), fit: BoxFit.contain, errorBuilder: (_, __, ___) => _logoText()));
    }
    return _logoText();
  }

  Widget _logoText() => Text(
        sheet.complexName.isNotEmpty ? sheet.complexName : sheet.branchName,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: _ink),
      );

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
            // سرصفحه: راست = مشتری، وسط = لوگو و شماره، چپ = شعبه/تاریخ/کاربر
            Container(
              decoration: _box,
              padding: const EdgeInsets.all(12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Expanded(
                  flex: 3,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('نام: ${sheet.customerName}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text('همراه: ${faDigits(sheet.customerPhone)}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text('نوع چاپ: ${sheet.printType}${sheet.urgent ? ' (فوری)' : ' (عادی)'}',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  ]),
                ),
                Expanded(
                  flex: 3,
                  child: Column(children: [
                    _logo(),
                    const SizedBox(height: 6),
                    Text('شماره: ${faDigits(sheet.invoiceNo)}',
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                    if (sheet.garmentCode.isNotEmpty)
                      Text('لباس: ${faDigits(sheet.garmentCode)}', style: const TextStyle(fontSize: 14)),
                  ]),
                ),
                Expanded(
                  flex: 3,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(sheet.branchName.isEmpty ? '' : 'شعبه ${sheet.branchName}',
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 4),
                    Text('تاریخ: ${sheet.date}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                    Text('نام کاربر: ${sheet.userName}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                    Text('سفارش: ${faDigits(sheet.pageNo)} از ${faDigits(sheet.pageCount)}',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  ]),
                ),
              ]),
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
