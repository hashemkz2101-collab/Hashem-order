// محتوای متنی یک برگ فاکتور (برای هر لباس یک برگ). منطق خالص، بدون UI، قابل تست.
import '../designer/design_models.dart';
import '../models/models.dart';
import 'format.dart';

/// یک ردیف جدول فاکتور: عنوان سمت راست و مقدار (یا دو جفت عنوان/مقدار برای ردیف نیم‌شده)
class SheetRow {
  const SheetRow(this.label, this.value, {this.label2 = '', this.value2 = '', this.split = false});
  final String label;
  final String value;
  final String label2;
  final String value2;

  /// ردیف از وسط نصف شده (جان‌تک و ول هر دو)
  final bool split;
}

class InvoiceSheet {
  InvoiceSheet({
    required this.branchName,
    required this.complexName,
    required this.logoPath,
    required this.address,
    required this.phone,
    required this.footer,
    required this.invoiceNo,
    required this.garmentCode,
    required this.pageNo,
    required this.pageCount,
    required this.printType,
    required this.urgent,
    required this.customerName,
    required this.customerPhone,
    required this.date,
    required this.userName,
    required this.rows,
    required this.sizes,
    required this.total,
    required this.orderAmount,
    required this.deposit,
    required this.remaining,
  });

  final String branchName;
  final String complexName;
  final String logoPath;
  final String address;
  final String phone;
  final String footer;
  final String invoiceNo;
  final String garmentCode;
  final int pageNo;
  final int pageCount;
  final String printType;
  final bool urgent;
  final String customerName;
  final String customerPhone;
  final String date;
  final String userName;
  final List<SheetRow> rows;

  /// چهار عدد: عرض زیح، طول زیح، عرض جیب، طول جیب (از بالا به پایین)
  final List<String> sizes;
  final String total;
  final String orderAmount;
  final String deposit;
  final String remaining;

  /// یک برگ برای هر لباس. [designs] کلیدش شناسهٔ لباس است (نبود طرح یعنی طراحی نشده).
  static List<InvoiceSheet> build({
    required Invoice invoice,
    required BranchSettings settings,
    required Map<String, GarmentDesign> designs,
    String userName = '',
    String? onlyGarmentId,
  }) {
    final list = invoice.garments.where((g) => g.status != GarmentStatus.returned).toList();
    final out = <InvoiceSheet>[];
    for (var i = 0; i < list.length; i++) {
      final g = list[i];
      final d = designs[g.id];
      if (onlyGarmentId != null && g.id != onlyGarmentId) continue;
      out.add(InvoiceSheet(
        branchName: settings.branchName,
        complexName: settings.complexName,
        logoPath: settings.logoPath,
        address: settings.address,
        phone: settings.phone,
        footer: settings.invoiceFooter,
        invoiceNo: invoice.invoiceNo,
        garmentCode: g.code,
        pageNo: i + 1,
        pageCount: list.length,
        printType: g.printTypeName.isNotEmpty ? g.printTypeName : (d?.sizes.printTypeName ?? ''),
        urgent: g.urgent,
        customerName: invoice.customer.name,
        customerPhone: invoice.customer.phone,
        date: jalaliFromIso(invoice.createdAt.isEmpty ? nowIso() : invoice.createdAt),
        userName: invoice.registeredBy.isNotEmpty ? invoice.registeredBy : userName,
        rows: buildRows(g, d),
        sizes: d == null
            ? const ['', '', '', '']
            : [
                cm(d.sizes.jigWidthCm),
                cm(d.sizes.jigLengthCm),
                cm(d.sizes.pocketWidthCm),
                cm(d.sizes.pocketLengthCm),
              ],
        total: money(invoice.payable, withUnit: false),
        orderAmount: money(g.total, withUnit: false),
        deposit: money(invoice.paidAmount, withUnit: false),
        remaining: money(invoice.remaining, withUnit: false),
      ));
    }
    return out;
  }

  /// عدد سانتی‌متر بدون صفر اضافه (۳۴ یا ۸۳٫۵)
  static String cm(double v) {
    if (v <= 0) return '';
    final r = (v * 10).round() / 10;
    final s = r == r.roundToDouble() ? r.round().toString() : r.toString().replaceAll('.', '٫');
    return faDigits(s);
  }

  static String _paren(String text) => text.trim().isEmpty ? '' : ' (${text.trim()})';

  static String _join(Iterable<String> parts) => parts.where((e) => e.trim().isNotEmpty).join(' + ');

  /// کدهای ردیف‌ها با «+» و در پایان «کپ» اگر ردیف کپ داشت
  static String toolsText(List<DecorationRow> rows, {bool variableOnly = false}) {
    final codes = <String>[];
    var cap = false;
    for (final r in rows) {
      if (!r.enabled) continue;
      if (variableOnly && (r.fixed || r.kajkol)) continue;
      if (r.isCap) {
        cap = true;
      } else if (r.code.trim().isNotEmpty) {
        codes.add(faDigits(r.code.trim()));
      }
    }
    return _join([...codes, if (cap) 'کپ']);
  }

  static List<SheetRow> buildRows(Garment g, GarmentDesign? d) {
    final rows = <SheetRow>[];
    if (d == null) {
      rows.add(SheetRow('تپه', faDigits(g.mainCode) + _paren(g.note)));
      rows.add(SheetRow('مدل', _modelText(g, null)));
      return rows;
    }
    // ۱. تپه
    final t = d.tappe;
    rows.add(SheetRow('تپه', faDigits(t.code) + _paren(d.notes['tappe'] ?? '')));
    // ۲. جان‌تک و ول
    if (t.janTak && t.vol) {
      rows.add(SheetRow('جان‌تک', faDigits(t.janTakCode) + _paren(t.janTakNote),
          label2: 'ول', value2: faDigits(t.volCode), split: true));
    } else if (t.janTak) {
      rows.add(SheetRow('جان‌تک', faDigits(t.janTakCode) + _paren(t.janTakNote)));
    } else if (t.vol) {
      rows.add(SheetRow('ول', faDigits(t.volCode)));
    }
    // ۳. مدل
    rows.add(SheetRow('مدل', _modelText(g, d) + _paren(d.notes['model'] ?? '')));
    // ۴. آستین: فقط ابزارهای متغیر
    rows.add(SheetRow('آستین', toolsText(d.sleeve.rows, variableOnly: true) + _paren(d.sleeve.note)));
    // ۵. شلوار: همهٔ ابزارها
    rows.add(SheetRow('شلوار', toolsText(d.pants.rows) + _paren(d.pants.note)));
    // ۶. جیگ
    rows.add(SheetRow('جیگ', jigText(d.jig)));
    // ۷ و ۸. رکب و دامن (جلو)
    final rk = d.frontTrim.rekab;
    final rkTools = _join([toolsText(rk.rows), if (rk.capCode.trim().isNotEmpty) 'کپ']);
    rows.add(SheetRow('رکب', rkTools + _paren(d.notes['rekab'] ?? '')));
    rows.add(SheetRow('دامن', toolsText(d.frontTrim.daman) + _paren(d.notes['daman'] ?? '')));
    // ۹. پندول (جیب)
    if (d.pendol.enabled) {
      rows.add(SheetRow('پندول', d.pendol.ending.label + _paren(d.pendol.note)));
    }
    // ۱۱. روسری
    if (g.scarf) {
      final n = d.scarfFlowerCount > 0 ? '${faDigits(d.scarfFlowerCount)} گل' : '';
      rows.add(SheetRow('روسری', n + _paren(d.scarfNote)));
    }
    return rows;
  }

  static String _modelText(Garment g, GarmentDesign? d) {
    final name = (d?.modelName.isNotEmpty ?? false) ? d!.modelName : g.modelName;
    final code = (d?.modelCode.isNotEmpty ?? false) ? d!.modelCode : g.modelCode;
    return [g.categoryName, faDigits(code), name].where((e) => e.trim().isNotEmpty).join(' - ');
  }

  /// «با کودوک پایین و بالا - ۲۰۵۸ (توضیحات)»
  static String jigText(JigConfig j) {
    final code = faDigits(j.tahiCode);
    String kodok = '';
    if (j.kodokEnabled) {
      if (j.kodokLower && j.kodokUpper) {
        kodok = 'با کودوک پایین و بالا';
      } else if (j.kodokLower) {
        kodok = 'با کودوک پایین';
      } else if (j.kodokUpper) {
        kodok = 'با کودوک بالا';
      } else {
        kodok = 'با کودوک';
      }
    }
    final main = [kodok, code].where((e) => e.isNotEmpty).join(' - ');
    return main + _paren(j.note);
  }
}

/// یک ردیف فاکتور مشتری: یک لباس
class CustomerLine {
  const CustomerLine(this.no, this.text, this.amount);
  final int no;
  final String text;
  final String amount;
}

/// فاکتور مشتری (همهٔ لباس‌ها در یک جدول)
class CustomerInvoice {
  CustomerInvoice({
    required this.branchName,
    required this.complexName,
    required this.logoPath,
    required this.address,
    required this.phone,
    required this.footer,
    required this.invoiceNo,
    required this.customerName,
    required this.customerPhone,
    required this.date,
    required this.userName,
    required this.lines,
    required this.subtotal,
    required this.discount,
    required this.payable,
    required this.deposit,
    required this.remaining,
  });

  final String branchName, complexName, logoPath, address, phone, footer;
  final String invoiceNo, customerName, customerPhone, date, userName;
  final List<CustomerLine> lines;
  final String subtotal, discount, payable, deposit, remaining;

  /// «دسته - مدل - نوع چاپ (عادی/فوری) - کد تپه»
  static String describe(Garment g, GarmentDesign? d) {
    final model = (d?.modelName.isNotEmpty ?? false) ? d!.modelName : g.modelName;
    final printType = g.printTypeName.isNotEmpty ? g.printTypeName : (d?.sizes.printTypeName ?? '');
    final tappe = (d?.tappe.code.isNotEmpty ?? false) ? d!.tappe.code : g.mainCode;
    final parts = [
      g.categoryName,
      model,
      '$printType (${g.urgent ? 'فوری' : 'عادی'})'.trim(),
      faDigits(tappe),
    ].where((e) => e.trim().isNotEmpty).join(' - ');
    return g.copies > 1 ? '$parts × ${faDigits(g.copies)}' : parts;
  }

  static CustomerInvoice build({
    required Invoice invoice,
    required BranchSettings settings,
    required Map<String, GarmentDesign> designs,
    String userName = '',
  }) {
    final list = invoice.garments.where((g) => g.status != GarmentStatus.returned).toList();
    return CustomerInvoice(
      branchName: settings.branchName,
      complexName: settings.complexName,
      logoPath: settings.logoPath,
      address: settings.address,
      phone: settings.phone,
      footer: settings.invoiceFooter,
      invoiceNo: invoice.invoiceNo,
      customerName: invoice.customer.name,
      customerPhone: invoice.customer.phone,
      date: jalaliFromIso(invoice.createdAt.isEmpty ? nowIso() : invoice.createdAt),
      userName: invoice.registeredBy.isNotEmpty ? invoice.registeredBy : userName,
      lines: [
        for (var i = 0; i < list.length; i++)
          CustomerLine(i + 1, describe(list[i], designs[list[i].id]), money(list[i].total, withUnit: false)),
      ],
      subtotal: money(invoice.subtotal, withUnit: false),
      discount: money(invoice.discount, withUnit: false),
      payable: money(invoice.payable, withUnit: false),
      deposit: money(invoice.paidAmount, withUnit: false),
      remaining: money(invoice.remaining, withUnit: false),
    );
  }
}
