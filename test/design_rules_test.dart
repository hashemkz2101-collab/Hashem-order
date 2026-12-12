import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:hashem_order/designer/asset_library.dart';
import 'package:hashem_order/designer/design_models.dart';
import 'package:hashem_order/designer/layout_engine.dart';
import 'package:hashem_order/designer/model_catalog.dart';
import 'package:hashem_order/designer/size_rules.dart';

void main() {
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

  test('jig center band sits exactly between two symmetric tahi halves', () {
    final engine = LayoutEngine((k, c) => c == 'CTR' ? ImageMetrics(2, 1) : ImageMetrics(1, 1));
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
    final out = CanvasLayout(widthCm: 60, heightCm: 100, title: '');
    engine.jig(out, d);
    final center = out.bands.firstWhere((b) => b.tag == 'jigCenter');
    expect(center.a.dx, closeTo(30, 1e-9)); // دقیقاً وسط بدن
    expect(center.thickness, closeTo(2, 1e-9));
    final fills = out.fills.where((f) => f.tag == 'tahiL' || f.tag == 'tahiR').toList();
    expect(fills.length, 2);
    // دو نیمه باید قرینهٔ هم و بدون همپوشانی با نوار وسط باشند
    final left = fills.firstWhere((f) => f.tag == 'tahiL');
    final right = fills.firstWhere((f) => f.tag == 'tahiR');
    expect(left.rect.right, lessThanOrEqualTo(30 - 1 + 1e-9));
    expect(right.rect.left, greaterThanOrEqualTo(30 + 1 - 1e-9));
    expect(right.rect.width, closeTo(left.rect.width, 1e-9));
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
    final rows = p.buildSleeveRows(['300', '301', '302', '55']);
    expect(rows.map((r) => r.code).toList(), ['0', '300', '0', '900', '211', '301', '211', '302', '55']);
    expect(FixedToolCatalog.defaults().kindOf('900'), FixedToolKind.tanab);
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
