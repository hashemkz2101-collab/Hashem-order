import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:hashem_order/designer/design_models.dart';
import 'package:hashem_order/designer/layout_engine.dart';
import 'package:hashem_order/designer/print_export.dart';

CanvasLayout _l(String t, double w, double h) {
  final l = CanvasLayout(widthCm: w, heightCm: h, title: t);
  l.sprites.add(Sprite(kind: AssetKind.tools, code: '1', rect: ui.Rect.fromLTWH(0, 0, 1, 1)));
  return l;
}

void main() {
  test('چیدمان رول: کنار هم تا جا هست، بعد ردیف بعدی با ۵ سانتی‌متر فاصله', () {
    final sleeve = _l('آستین', 30, 40);
    final items = [
      ExportItem('آستین', sleeve),
      ExportItem('آستین', sleeve),
      ExportItem('آستین', sleeve),
    ];
    final a = PrintExport.arrange(items, 70);
    // دو آستین در ردیف اول (30+5+30=65)، سومی ردیف دوم
    expect(a.placed.length, 3);
    expect(a.placed[1].$2.dx, 35);
    expect(a.placed[2].$2.dx, 0);
    expect(a.placed[2].$2.dy, 45);
    expect(a.heightCm, 85);
  });

  test('جیب: فقط ناحیهٔ بریده‌شده اندازهٔ قطعه است نه کل بوم بدن', () {
    final body = _l('جیب', 60, 100);
    final item = ExportItem('جیب', body, crop: const ui.Rect.fromLTWH(15, 60, 30, 35));
    expect(item.widthCm, 30);
    expect(item.heightCm, 35);
    final a = PrintExport.arrange([ExportItem('جلو بدن', _l('جلو', 60, 100)), item], 100);
    expect(a.placed[1].$2.dx, 65);
    expect(a.heightCm, 100);
  });

  test('بدون قطعه یا بدون عرض کاغذ خطا می‌دهد', () {
    expect(() => PrintExport.arrange([], 70), throwsException);
    expect(() => PrintExport.arrange([ExportItem('x', _l('x', 10, 10))], 0), throwsException);
  });
}
