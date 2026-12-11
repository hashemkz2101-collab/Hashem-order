import 'package:flutter_test/flutter_test.dart';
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

  test('model builds sleeve from fixed and variable codes', () {
    final p = ModelPreset(modelId: 'm');
    final rows = p.buildSleeveRows(['300', '301', '302', '55']);
    expect(rows.map((r) => r.code).toList(), ['0', '300', '0', '900', '211', '301', '211', '302', '55']);
    expect(FixedToolCatalog.defaults().kindOf('900'), FixedToolKind.tanab);
  });

  test('pendol polygon inset', () {
    final engine = LayoutEngine((k, c) => null);
    final poly = engine.pendolPolygon(25, 100, 20, 40, 13);
    final inner = LayoutEngine.insetPolygon(poly, 1)!;
    expect(inner[0].dx, closeTo(16, 1e-9));
    expect(inner[0].dy, closeTo(99, 1e-9));
  });
}
