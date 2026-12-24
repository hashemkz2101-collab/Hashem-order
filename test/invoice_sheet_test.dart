import 'package:flutter_test/flutter_test.dart';
import 'package:hashem_order/core/invoice_sheet.dart';
import 'package:hashem_order/designer/design_models.dart';
import 'package:hashem_order/models/models.dart';

void main() {
  GarmentDesign design() {
    final d = GarmentDesign(garmentId: 'g1');
    d.tappe.code = '2058';
    d.notes['tappe'] = 'تپه‌ی ویژه';
    d.tappe.janTak = true;
    d.tappe.janTakCode = '55';
    d.tappe.vol = true;
    d.tappe.volCode = '77';
    d.sleeve.rows.addAll([
      DecorationRow(code: '11', fixed: true),
      DecorationRow(code: '4زه'),
      DecorationRow(code: '9', kajkol: true),
      DecorationRow(code: '5', kind: AssetKind.tappe),
    ]);
    d.pants.rows.addAll([DecorationRow(code: '1', fixed: true), DecorationRow(code: '2'), DecorationRow(code: '3', enabled: false)]);
    d.jig.tahiCode = '2058';
    d.jig.kodokEnabled = true;
    d.jig.kodokLower = true;
    d.jig.kodokUpper = true;
    d.jig.note = 'یادداشت';
    d.frontTrim.rekab.rows.add(DecorationRow(code: '4زه'));
    d.frontTrim.rekab.capCode = '8';
    d.frontTrim.daman.addAll([DecorationRow(code: '4زه'), DecorationRow(code: '6', kind: AssetKind.tappe)]);
    d.pendol.ending = PendolEnding.kodokSkirt;
    d.scarfFlowerCount = 3;
    d.scarfNote = 'کوچک';
    d.sizes.jigWidthCm = 34;
    d.sizes.jigLengthCm = 83.5;
    return d;
  }

  test('ردیف‌های فاکتور مطابق شرح', () {
    final g = Garment(id: 'g1', scarf: true, categoryName: 'دست‌دوج', modelCode: '52', modelName: 'کوچکول');
    final rows = InvoiceSheet.buildRows(g, design());
    final by = {for (final r in rows) r.label: r};
    expect(rows.first.label, 'تپه');
    expect(by['تپه']!.value, '۲۰۵۸ (تپه‌ی ویژه)');
    expect(by['جان‌تک']!.split, true);
    expect(by['جان‌تک']!.value2, '۷۷');
    expect(by['آستین']!.value, '۴زه + کپ'); // ثابت و کجکول حذف، کپ در آخر
    expect(by['شلوار']!.value, '۱ + ۲');
    expect(by['جیگ']!.value, 'با کودوک پایین و بالا - ۲۰۵۸ (یادداشت)');
    expect(by['رکب']!.value, '۴زه + کپ');
    expect(by['دامن']!.value, '۴زه + کپ');
    expect(by['پندول']!.value, 'کودوک دمنی');
    expect(by['روسری']!.value, '۳ گل (کوچک)');
    expect(rows.indexWhere((r) => r.label == 'مدل'), 2);
  });

  test('جیگ فقط پایین و بدون کودوک', () {
    final j = JigConfig(tahiCode: '12', kodokEnabled: true, kodokLower: true, kodokUpper: false);
    expect(InvoiceSheet.jigText(j), 'با کودوک پایین - ۱۲');
    expect(InvoiceSheet.jigText(JigConfig(tahiCode: '12')), '۱۲');
  });

  test('اندازه‌ها و مبالغ', () {
    final inv = Invoice(id: 'i', invoiceNo: '100', garments: [
      Garment(id: 'g1', unitPrice: 600000),
    ], paidAmount: 100000);
    final s = InvoiceSheet.build(invoice: inv, settings: BranchSettings(branchName: 'ایرانشهر'), designs: {'g1': design()});
    expect(s.length, 1);
    expect(s[0].sizes, ['۳۴', '۸۳٫۵', '', '']);
    expect(s[0].orderAmount, '۶۰۰٬۰۰۰');
    expect(s[0].remaining, '۵۰۰٬۰۰۰');
  });

  test('نوع چاپ، فوری و چاپ تک‌لباس', () {
    final inv = Invoice(id: 'i', invoiceNo: '100', garments: [
      Garment(id: 'a', printTypeName: 'چاپ کامپیوتری', urgent: true),
      Garment(id: 'b', printTypeName: 'چاپ دستی'),
    ]);
    final all = InvoiceSheet.build(invoice: inv, settings: BranchSettings(), designs: {});
    expect(all.length, 2);
    expect(all[0].urgent, true);
    final one = InvoiceSheet.build(invoice: inv, settings: BranchSettings(), designs: {}, onlyGarmentId: 'b');
    expect(one.length, 1);
    expect(one[0].printType, 'چاپ دستی');
    expect(one[0].pageNo, 2);
    expect(one[0].pageCount, 2);
  });

  test('فاکتور مشتری: شرح و مبلغ هر لباس، تخفیف', () {
    final inv = Invoice(id: 'i', invoiceNo: '100', discount: 50000, paidAmount: 100000, garments: [
      Garment(id: 'a', categoryName: 'دست‌دوج', modelName: 'کوچکول', printTypeName: 'چاپ کامپیوتری', urgent: true, mainCode: '2058', unitPrice: 600000),
      Garment(id: 'b', categoryName: 'دست‌دوج', modelName: 'شیرگدار', printTypeName: 'چاپ دستی', mainCode: '77', unitPrice: 400000, copies: 2),
    ]);
    final c = CustomerInvoice.build(invoice: inv, settings: BranchSettings(), designs: {});
    expect(c.lines[0].text, 'دست‌دوج - کوچکول - چاپ کامپیوتری (فوری) - ۲۰۵۸');
    expect(c.lines[0].amount, '۶۰۰٬۰۰۰');
    expect(c.lines[1].text, 'دست‌دوج - شیرگدار - چاپ دستی (عادی) - ۷۷ × ۲');
    expect(c.lines[1].amount, '۸۰۰٬۰۰۰');
    expect(c.subtotal, '۱٬۴۰۰٬۰۰۰');
    expect(c.discount, '۵۰٬۰۰۰');
    expect(c.payable, '۱٬۳۵۰٬۰۰۰');
    expect(c.remaining, '۱٬۲۵۰٬۰۰۰');
  });
}
