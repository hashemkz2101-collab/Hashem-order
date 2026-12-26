import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:hashem_order/designer/design_models.dart';
import 'package:hashem_order/designer/designer_logic.dart';
import 'package:hashem_order/designer/layout_engine.dart';
import 'package:hashem_order/designer/model_catalog.dart';

GarmentDesign _design({int kodoks = 3}) {
  final d = GarmentDesign(garmentId: 'g')
    ..sizes = (SizesStage()
      ..bodyWidthCm = 60
      ..bodyLengthCm = 100
      ..pocketWidthCm = 20
      ..pocketLengthCm = 30);
  final p = ModelPreset(modelId: 'm');
  DesignerLogic.applyModel(d, p);
  d.pendol
    ..triangleHeightCm = 6
    ..floorCm = 5
    ..kodokCount = kodoks
    ..kodokToolCode = '221'
    ..kodokCode = '';
  return d;
}

void main() {
  test('جیب: ترتیب از مدل، کد از ابزارهای مدل و فاصله از آستین', () {
    final d = GarmentDesign(garmentId: 'g');
    final p = ModelPreset(modelId: 'm');
    DesignerLogic.applyModel(d, p);
    expect(d.pendol.rows.map((r) => r.code).toList(), ['0', '900', '211', '248']);
    expect(d.pendol.rows.first.gapMm, 0);
    // فاصلهٔ اولین شیرگ آستین عوض شود؛ جیب پیروی می‌کند
    final i = d.sleeve.rows.indexWhere((r) => r.code == '211');
    d.sleeve.rows[i].gapMm = 7;
    DesignerLogic.pendolFromModel(d, p);
    expect(d.pendol.rows[2].gapMm, 7);
    // شناسهٔ ردیف‌ها با به‌روزرسانی عوض نمی‌شود
    final ids = d.pendol.rows.map((r) => r.id).toList();
    DesignerLogic.pendolFromModel(d, p);
    expect(d.pendol.rows.map((r) => r.id).toList(), ids);
  });

  test('جیب: ذخیرهٔ ترتیب و ابزار کودوک در مدل', () {
    final p = ModelPreset(modelId: 'm')
      ..pendolSlots.clear()
      ..pendolSlots.addAll([PresetSlot(ref: 'F3'), PresetSlot(ref: 'F1')])
      ..pendolKodokToolRef = 'F3'
      ..pendolKodokCode = '555';
    final back = ModelPreset.fromJson(p.toJson());
    expect(back.pendolSlots.map((e) => e.ref).toList(), ['F3', 'F1']);
    expect(back.pendolKodokToolRef, 'F3');
    expect(back.pendolKodokCode, '555');
    // مدل قدیمی بدون این فیلدها پیش‌فرض می‌گیرد
    final legacy = ModelPreset.fromJson({'modelId': 'x'});
    expect(legacy.pendolSlots.map((e) => e.ref).toList(), ['F1', 'F2', 'F3', 'B2']);
  });

  test('جیب: سه مدل جیب (کودوک، گل، کودوک دمنی) هرکدام روشن/خاموش با ابزار و ترتیب خودش', () {
    final p = ModelPreset(modelId: 'm');
    p.styleOf(PendolEnding.flower)
      ..enabled = true
      ..slots.clear()
      ..slots.addAll([PresetSlot(ref: 'F3'), PresetSlot(ref: 'F1')])
      ..kodokCode = '777';
    expect(p.styleOf(PendolEnding.kodokSkirt).enabled, isFalse);
    final back = ModelPreset.fromJson(p.toJson());
    expect(back.styleOf(PendolEnding.flower).enabled, isTrue);
    expect(back.styleOf(PendolEnding.flower).slots.map((e) => e.ref).toList(), ['F3', 'F1']);
    expect(back.styleOf(PendolEnding.kodok).slots.map((e) => e.ref).toList(), ['F1', 'F2', 'F3', 'B2']);
    // ورود ابزارها با ترتیب مدل جیب گل
    final d = _design();
    DesignerLogic.pendolFromModel(d, back, kodokDefaults: true, ending: PendolEnding.flower);
    expect(d.pendol.rows.length, 2);
    expect(d.pendol.kodokCode, '777');
    DesignerLogic.pendolFromModel(d, back, kodokDefaults: true, ending: PendolEnding.kodok);
    expect(d.pendol.rows.length, 4);
  });

  test('جیب: بین n کودوک، n-1 خط افقی از ابزار قبل از کودوک ساخته می‌شود', () {
    final engine = LayoutEngine((k, c) => null); // هر ردیف ۱ سانتی
    List<Band> seps(GarmentDesign d) {
      final out = CanvasLayout(widthCm: 60, heightCm: 100, title: '');
      engine.pendol(out, d);
      final last = d.pendol.rows.last.id;
      return out.bands.where((b) => b.tag == last && (b.a.dy - b.b.dy).abs() < 1e-9).toList();
    }

    final d3 = _design(kodoks: 3);
    final s3 = seps(d3);
    expect(s3.length, 2);
    // از ابتدا تا انتهای کودوک: عرض داخلی جیب = ۲۰ منهای دو برابر ضخامت و فاصله‌ها (۴ ابزار، سه فاصلهٔ ۰٫۲)
    for (final b in s3) {
      expect((b.b.dx - b.a.dx).abs(), closeTo(20 - 2 * (4 + 0.6), 1e-6));
    }
    expect(seps(_design(kodoks: 1)), isEmpty);
    expect(seps(_design(kodoks: 5)).length, 4);
  });

  test('جیب: فاصلهٔ کودوک‌ها و ابزار انتخابی برای ساخت کودوک', () {
    final engine = LayoutEngine((k, c) => null);
    final d = _design(kodoks: 2);
    d.pendol.kodokGapMm = 30;
    d.pendol.kodokToolCount = 2;
    final out = CanvasLayout(widthCm: 60, heightCm: 100, title: '');
    engine.pendol(out, d);
    // هر کودوک ۲ حلقه از ابزار ۲۲۱ (هر حلقه ۴ ضلع)
    expect(out.bands.where((b) => b.code == '221').length, 2 * 2 * 4);
    final last = d.pendol.rows.last.id;
    final sep = out.bands.firstWhere((b) => b.tag == last && (b.a.dy - b.b.dy).abs() < 1e-9);
    // خط افقی بین دو کودوک است: بالای آن و پایین آن ۳ میلی‌متر فاصله تا کودوک‌ها
    final cellsTop = out.bands.where((b) => b.code == '221').map((b) => math.min(b.a.dy, b.b.dy)).toList()..sort();
    expect(cellsTop.isNotEmpty, isTrue);
    expect(sep.a.dy, greaterThan(cellsTop.first));
  });

  test('جیب: مثلث قطعهٔ جدا از مربع است و همان ابزارها دورش می‌چرخد', () {
    final engine = LayoutEngine((k, c) => null);
    final d = _design(kodoks: 1);
    final out = CanvasLayout(widthCm: 60, heightCm: 100, title: '');
    engine.pendol(out, d);
    final first = d.pendol.rows.first.id;
    final bands = out.bands.where((b) => b.tag == first).toList();
    // مربع: چپ، بالا، راست؛ مثلث: دو ضلع شیب‌دار (ضلع پایین هر دو باز)
    expect(bands.length, 5);
    final eaveY = 100 - 5 - (30 - 6);
    // هیچ ابزار مربع از لبهٔ بالای مربع بالاتر نمی‌رود و ابزار مثلث هم زیر آن نمی‌آید
    final sloped = bands.where((b) => (b.a.dy - b.b.dy).abs() > 1e-6 && (b.a.dx - b.b.dx).abs() > 1e-6);
    expect(sloped.length, 2);
    for (final b in sloped) {
      expect(math.max(b.a.dy, b.b.dy), lessThanOrEqualTo(eaveY + 1e-6));
    }
  });

  test('جیب: گزینهٔ بدون کودوک، کودوک و خط جداکننده را حذف می‌کند', () {
    final engine = LayoutEngine((k, c) => null);
    final d = _design(kodoks: 3);
    d.pendol.noKodok = true;
    final out = CanvasLayout(widthCm: 60, heightCm: 100, title: '');
    engine.pendol(out, d);
    expect(out.bands.where((b) => b.code == '221').isEmpty, isTrue);
    final last = d.pendol.rows.last.id;
    expect(out.bands.where((b) => b.tag == last && (b.a.dy - b.b.dy).abs() < 1e-9), isEmpty);
    expect(out.sprites.where((e) => e.tag == 'kodok'), isEmpty);
  });

  test('رکب: شروع نقش جابه‌جا می‌شود ولی بالای لبهٔ پایین جیگ دیده نمی‌شود', () {
    final engine = LayoutEngine((k, c) => null);
    GarmentDesign make(double off) {
      final d = GarmentDesign(garmentId: 'g')
        ..sizes = (SizesStage()
          ..bodyWidthCm = 60
          ..bodyLengthCm = 100
          ..jigWidthCm = 30
          ..jigLengthCm = 30
          ..collarWidthCm = 16
          ..collarLengthCm = 10);
      d.frontTrim.rekab.rows.add(DecorationRow(code: '0', gapMm: 0));
      d.frontTrim.rekab.topOffsetMm = off;
      return d;
    }

    List<Band> rk(GarmentDesign d) {
      final ids = d.frontTrim.rekab.rows.map((r) => r.id).toSet();
      return engine.front(d, withPendol: false).bands.where((b) => ids.contains(b.tag)).toList();
    }

    final a = rk(make(0)), b = rk(make(100));
    expect(a, isNotEmpty);
    // ۱۰ سانتی‌متر پایین‌تر: شروع نقش واقعاً جابه‌جا شده
    expect(math.min(b.first.a.dy, b.first.b.dy) - math.min(a.first.a.dy, a.first.b.dy), closeTo(10, 1e-9));
    final jr = engine.jigRect(make(0).sizes);
    for (final x in a) {
      expect(x.hide, isNotNull);
      expect(x.hide!.bottom, closeTo(jr.bottom, 1e-9));
    }
  });

  test('لایه‌ها: پندول بعد از همهٔ لایه‌های جیگ رسم می‌شود (روی جیگ)', () {
    final engine = LayoutEngine((k, c) => null);
    final d = _design(kodoks: 1)
      ..sizes = (SizesStage()
        ..bodyWidthCm = 60
        ..bodyLengthCm = 100
        ..jigWidthCm = 30
        ..jigLengthCm = 30
        ..collarWidthCm = 16
        ..collarLengthCm = 10);
    d.jig.tahiCode = '12';
    final out = engine.front(d);
    final order = out.layerOrder;
    final pend = order.where((l) => l.startsWith('pendol')).map(order.indexOf).toList();
    final jig = order.where((l) => l.startsWith('jig')).map(order.indexOf).toList();
    expect(pend, isNotEmpty);
    expect(jig, isNotEmpty);
    expect(pend.reduce(math.min), greaterThan(jig.reduce(math.max)));
  });
}
