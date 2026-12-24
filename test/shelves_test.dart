import 'package:flutter_test/flutter_test.dart';
import 'package:hashem_order/core/shelves.dart';
import 'package:hashem_order/models/models.dart';

void main() {
  test('کد خانه: عدد-عدد، حرف-عدد، عدد-حرف و پیشوند نام', () {
    expect(ShelfUnit(rows: 2, cols: 3).code(0, 2), '1-3');
    expect(ShelfUnit(rows: 2, cols: 3, letters: ShelfUnit.lettersRows).code(1, 0), 'B-1');
    expect(ShelfUnit(rows: 2, cols: 3, letters: ShelfUnit.lettersCols).code(0, 2), '1-C');
    expect(ShelfUnit(name: 'بالا', rows: 1, cols: 1).code(0, 0), 'بالا:1-1');
    expect(ShelfUnit(rows: 2, cols: 3).allCodes.length, 6);
  });

  test('اعتبارسنجی حداکثر حروف', () {
    expect(ShelfUnit(rows: 27, cols: 2, letters: ShelfUnit.lettersRows).validate(), isNotNull);
    expect(ShelfUnit(rows: 26, cols: 2, letters: ShelfUnit.lettersRows).validate(), isNull);
    expect(ShelfUnit(rows: 0, cols: 2).validate(), isNotNull);
  });

  test('تنظیمات قدیمی بدون shelves یک قفسهٔ عددی می‌سازد و کدها سازگارند', () {
    final s = BranchSettings.fromJson({'shelfRows': 5, 'shelfColumns': 10});
    expect(s.shelves, isEmpty);
    expect(s.shelfUnits.length, 1);
    expect(s.shelfUnits.first.code(1, 2), '2-3');
    final back = BranchSettings.fromJson(BranchSettings(shelves: [ShelfUnit(name: 'A', rows: 3, cols: 4)]).toJson());
    expect(back.shelfUnits.first.name, 'A');
    expect(back.shelfUnits.first.rows, 3);
  });

  test('تاریخ آماده شدن لباس ذخیره می‌شود', () {
    final g = Garment(id: 'g', readyAt: '2026-01-01T00:00:00Z', deliveredAt: '2026-01-02T00:00:00Z');
    final b = Garment.fromJson(g.toJson());
    expect(b.readyAt, '2026-01-01T00:00:00Z');
    expect(b.deliveredAt, '2026-01-02T00:00:00Z');
  });
}
