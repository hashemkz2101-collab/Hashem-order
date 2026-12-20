import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:hashem_order/designer/asset_library.dart';
import 'package:hashem_order/designer/design_models.dart';
import 'package:hashem_order/designer/designer_logic.dart';
import 'package:hashem_order/designer/layout_engine.dart';
import 'package:hashem_order/designer/model_catalog.dart';
import 'package:hashem_order/designer/size_rules.dart';

void main() {
  tahiSideTests();
  kindLockTests();
  pendolOrderTests();
  rekabTests();
  test('size ranges and automatic jig/collar', () {
    final ranges = PartSizeRange.defaults();
    expect(SizeRules.rangeFor(ranges, 65).sleeveWidthCm, 40);
    expect(SizeRules.rangeFor(ranges, 85).collarWidthCm, 14);
    expect(SizeRules.rangeFor(ranges, 150).collarLengthCm, 11);
    expect(SizeRules.rangeFor(ranges, 170).sleeveWidthCm, 60);
    expect(SizeRules.automaticJigWidth(30), 26);
    expect(SizeRules.automaticJigWidth(39), 34);
    expect(SizeRules.automaticJigWidth(45), 39);
    expect(SizeRules.automaticJigWidth(50), 42);
    expect(SizeRules.collarDepthFor(12), closeTo(8.5, 1e-9));
    expect(SizeRules.collarDepthFor(13), closeTo(9.25, 1e-9));
    expect(SizeRules.collarDepthFor(16), closeTo(11, 1e-9));
  });

  test('sleeve stacks bottom-up, negative gap overlaps', () {
    final engine = LayoutEngine((k, c) => null); // هر ردیف ۱ سانتی
    final out = CanvasLayout(widthCm: 40, heightCm: 40, title: '');
    final top = engine.stackRows(out, [
      DecorationRow(code: '0', gapMm: 20),
      DecorationRow(code: '211', gapMm: -5),
    ], left: 0, right: 40, bottom: 40);
    expect(out.bands.first.a.dy, closeTo(38, 1e-9));
    expect(out.bands.last.a.dy, closeTo(37.5, 1e-9));
    expect(top, closeTo(36.5, 1e-9));
  });

  test('jig: tahi band is centred and the two jig halves are symmetric', () {
    final engine = LayoutEngine((k, c) => c == 'TAHI' ? ImageMetrics(5, 3) : ImageMetrics(1, 1));
    final d = GarmentDesign(garmentId: 'g')
      ..sizes = (SizesStage()
        ..bodyWidthCm = 60
        ..bodyLengthCm = 100
        ..jigWidthCm = 50
        ..jigLengthCm = 48
        ..collarWidthCm = 16
        ..collarLengthCm = 10);
    d.jig.centerCode = 'CTR';
    d.jig.tahiCode = 'TAHI';
    d.jig.tahiSideRows.addAll([DecorationRow(code: '0', gapMm: 0), DecorationRow(code: '900', gapMm: 0)]);
    d.jig.edgeRows.addAll([for (var i = 0; i < 5; i++) DecorationRow(code: '211', gapMm: 0)]); // بیش از ۳ ابزار
    final out = CanvasLayout(widthCm: 60, heightCm: 100, title: '');
    engine.jig(out, d);
    final tahi = out.bands.firstWhere((b) => b.tag == 'tahi');
    expect(tahi.a.dx + tahi.thickness / 2, closeTo(30, 1e-9)); // وسط بدن
    expect(out.fillPaths.length, 2);
    final b0 = out.fillPaths[0].path.getBounds(), b1 = out.fillPaths[1].path.getBounds();
    expect(b0.width, closeTo(b1.width, 1e-9));
    expect(b0.left + b1.right, closeTo(60, 1e-9)); // قرینه نسبت به وسط
  });

  test('pendol is one house-shaped frame: roof height 13 above the rectangle', () {
    final engine = LayoutEngine((k, c) => null);
    final d = GarmentDesign(garmentId: 'g')
      ..sizes = (SizesStage()
        ..bodyWidthCm = 40
        ..bodyLengthCm = 100
        ..pocketWidthCm = 20
        ..pocketLengthCm = 30);
    d.pendol.triangleHeightCm = 13;
    d.pendol.floorCm = 5;
    final out = CanvasLayout(widthCm: 40, heightCm: 100, title: '');
    engine.pendol(out, d);
    final b = out.guides.first.getBounds();
    expect(b.bottom, closeTo(95, 1e-6));
    expect(b.height, closeTo(30, 1e-6)); // مستطیل ۱۷ + سقف ۱۳
    expect(b.width, closeTo(20, 1e-6));
  });

  test('model builds sleeve from fixed and variable codes', () {
    final p = ModelPreset(modelId: 'm');
    final rows = p.buildSleeveRows(['300', '301', '55']);
    expect(rows.map((r) => r.code).toList(), ['0', '300', '0', '900', '211', '301', '211', '55']);
    expect(FixedToolCatalog.defaults().kindOf('900'), FixedToolKind.tanab);
  });

  test('model inputs follow counts: 3 fixed, 3 bonook, rodok, cap', () {
    final p = ModelPreset(modelId: 'm')
      ..bonookCount = 3
      ..hasRodok = true;
    p.syncSlots();
    expect(p.variableRefs, ['B1', 'R', 'B2', 'B3', 'CAP']);
    expect(p.fixedDefs.length, 3);
    // رودک حذف شود: ورودی آن هم برمی‌گردد
    p.hasRodok = false;
    expect(p.variableRefs, ['B1', 'B2', 'B3', 'CAP']);
    // کم کردن بنوک
    p.bonookCount = 1;
    p.syncSlots();
    expect(p.variableRefs, ['B1', 'CAP']);
    // ذخیره و بازیابی
    final q = ModelPreset.fromJson(p.toJson());
    expect(q.variableRefs, ['B1', 'CAP']);
    expect(q.fixedDefs.map((e) => e.code).toList(), ['0', '900', '211']);
  });

  test('legacy preset json migrates to refs', () {
    final q = ModelPreset.fromJson({
      'modelId': 'x',
      'sleeveSlots': [
        {'code': '0', 'fixed': true, 'label': 'زه', 'gapMm': 20, 'source': 'tools'},
        {'code': '248', 'label': 'بنوک اول', 'source': 'tools'},
        {'code': '24', 'label': 'کپ', 'source': 'tappe'},
      ],
      'fixedCodes': {'زه': '00'},
    });
    expect(q.fixedDefs.single.code, '00');
    expect(q.buildSleeveRows(['7']).map((r) => r.code).toList(), ['00', '7', '24']);
  });

  test('kajkol is placed right behind every tanab in all sections', () {
    final d = GarmentDesign(garmentId: 'g');
    final p = ModelPreset(modelId: 'm')..kajkolCode = '221';
    d.kajkol = true;
    d.kajkolCode = '221';
    d.sleeve.rows
      ..clear()
      ..addAll(p.buildSleeveRows(['300', '301', '55']));
    d.pants.rows.addAll([DecorationRow(code: '900')]);
    DesignerLogic.syncKajkol(d);
    expect(d.sleeve.rows.map((r) => r.code).toList(), ['0', '300', '0', '900', '221', '211', '301', '211', '55']);
    expect(d.sleeve.rows[4].gapMm, 0);
    expect(d.pants.rows.map((r) => r.code).toList(), ['900', '221']);
    d.kajkol = false;
    DesignerLogic.syncKajkol(d);
    expect(d.sleeve.rows.length, 8);
    expect(d.pants.rows.length, 1);
  });

  test('cap code is tappe code + k and follows tappe changes', () {
    final d = GarmentDesign(garmentId: 'g');
    final p = ModelPreset(modelId: 'm');
    d.tappe.code = '120';
    DesignerLogic.applyModel(d, p);
    expect(d.sleeve.rows.last.code, '120k');
    expect(d.frontTrim.daman.last.code, '120k');
    expect(d.frontTrim.rekab.capCode, '120k');
    d.frontTrim.daman.last.code = '777'; // تغییر دستی کاربر
    d.tappe.code = '130';
    DesignerLogic.onTappeCodeChanged(d, '120');
    expect(d.sleeve.rows.last.code, '130k');
    expect(d.frontTrim.daman.last.code, '777');
    expect(d.frontTrim.rekab.capCode, '130k');
  });

  test('ring corners are cut at 45 degrees for 90 degree corners', () {
    final engine = LayoutEngine((k, c) => null); // هر ردیف ۱ سانتی ضخامت
    final out = CanvasLayout(widthCm: 40, heightCm: 40, title: '');
    engine.ringRows(out, [DecorationRow(code: '900', gapMm: 0)], const Rect.fromLTWH(0, 0, 20, 20), 'top');
    expect(out.bands.length, 3); // راست، پایین، چپ
    final bottom = out.bands[1];
    expect(bottom.farStartCut.abs(), closeTo(1, 1e-9));
    expect(bottom.farEndCut.abs(), closeTo(1, 1e-9));
    final right = out.bands[0];
    expect(right.farStartCut + right.farEndCut, closeTo(1, 1e-9)); // فقط سر پایینی بریده است
  });
}

void rekabTests() {
  test('رکب: بدون کپ، بدون زمینهٔ سفید، قرینهٔ چپ از بالا شروع می‌شود و جلو بدن داخل جیگ پنهان است', () {
    final engine = LayoutEngine((k, c) => ImageMetrics(1, 1));
    final d = GarmentDesign(garmentId: 'g')
      ..sizes = (SizesStage()
        ..bodyWidthCm = 60
        ..bodyLengthCm = 100
        ..jigWidthCm = 40
        ..jigLengthCm = 48
        ..collarWidthCm = 16
        ..collarLengthCm = 10);
    d.frontTrim.rekab.rows.add(DecorationRow(code: '5', gapMm: 0));
    d.frontTrim.rekab.capCode = 'CAP';
    final out = engine.front(d);
    expect(out.sprites.where((s) => s.tag == 'rekabCap'), isEmpty);
    final rk = out.bands.where((b) => b.code == '5').toList();
    expect(rk.length, 2);
    expect(rk.every((b) => b.noWhite && b.hide != null), isTrue);
    expect(rk.where((b) => b.anchorEnd).length, 1); // نوار چپ از بالا (انتهای مسیر) کاشی می‌شود
  });
}

void pendolOrderTests() {
  test('جیب: مثلث زیر مربع، ضلع پایین مربع بسته، تپهٔ وسط کودوک با اندازهٔ واقعی و ماسک', () {
    final engine = LayoutEngine((k, c) => c == 'BIG' ? ImageMetrics(30, 30) : ImageMetrics(1, 1));
    final d = GarmentDesign(garmentId: 'g')
      ..sizes = (SizesStage()
        ..bodyWidthCm = 40
        ..bodyLengthCm = 100
        ..pocketWidthCm = 20
        ..pocketLengthCm = 30);
    d.pendol.triangleHeightCm = 10;
    d.pendol.floorCm = 5;
    d.pendol.rows.add(DecorationRow(code: '211', gapMm: 0));
    d.pendol.kodokCount = 1;
    d.pendol.kodokCode = 'BIG';
    final out = CanvasLayout(widthCm: 40, heightCm: 100, title: '');
    engine.pendol(out, d);
    // اولین ابزار مثلث است (دو ضلع شیب‌دار)، سپس مربع؛ ضلع پایین مربع هم نوار دارد
    expect(out.bands.first.a.dy != out.bands.first.b.dy, isTrue);
    final bottomY = 95.0;
    expect(out.bands.any((b) => (b.a.dy - b.b.dy).abs() < 1e-9 && (b.a.dy - bottomY).abs() < 1.01 && b.length > 18), isTrue);
    final sp = out.sprites.firstWhere((s) => s.tag == 'kodok');
    expect(sp.rect.width, closeTo(30, 1e-9)); // اندازهٔ واقعی
    expect(sp.clip, isNotNull);
    expect(sp.clip!.getBounds().width, lessThan(30));
  });
}

void kindLockTests() {
  test('پوشهٔ منبع دستی با ساخت دوبارهٔ ردیف‌ها از مدل حفظ می‌شود', () {
    final p = ModelPreset(modelId: 'm');
    final d = GarmentDesign(garmentId: 'g')..modelId = 'm';
    DesignerLogic.applyModel(d, p);
    final i = d.sleeve.rows.indexWhere((r) => !r.isCap && r.fixed);
    d.sleeve.rows[i].kind = AssetKind.tappe;
    d.sleeve.rows[i].kindLocked = true;
    DesignerLogic.applyModel(d, p);
    expect(d.sleeve.rows[i].kind, AssetKind.tappe);
    final back = DecorationRow.fromJson(d.sleeve.rows[i].toJson());
    expect(back.kindLocked, isTrue);
    expect(back.kind, AssetKind.tappe);
  });
}

void tahiSideTests() {
  test('ابزارهای کنار تویی از ابزارهای ثابت اول و دوم مدل با فاصلهٔ آستین ساخته می‌شود', () {
    final p = ModelPreset(modelId: 'm'); // ثابت‌ها: زه ۰، طناب ۹۰۰، شیرگ ۲۱۱؛ در آستین F1 بعد F2 بعد F3
    final d = GarmentDesign(garmentId: 'g')..modelId = 'm';
    DesignerLogic.applyModel(d, p);
    expect(d.jig.tahiSideRows.map((r) => r.code).toList(), ['0', '900']);
    expect(d.jig.tahiSideRows.first.gapMm, 0);
    // فاصلهٔ طناب از زه همان فاصلهٔ ردیف طناب بعد از زه در آستین است
    final slots = [for (final s in p.sleeveSlots) if (p.slotActive(s)) s];
    var at = 1;
    for (var i = 1; i < slots.length; i++) {
      if (slots[i].ref == 'F2' && slots[i - 1].ref == 'F1') {
        at = i;
        break;
      }
    }
    final sleeve = d.sleeve.rows.where((r) => !r.kajkol).toList();
    expect(d.jig.tahiSideRows[1].gapMm, sleeve[at].gapMm);
  });
}
