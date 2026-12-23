import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:hashem_order/designer/design_models.dart';
import 'package:hashem_order/designer/designer_logic.dart';
import 'package:hashem_order/designer/layout_engine.dart';
import 'package:hashem_order/designer/model_catalog.dart';

void main() {
  test('لایه‌ها: آستین هر ردیف یک لایه و پشت بدن رکب قبل از یقه', () {
    final d = GarmentDesign(garmentId: 'g')
      ..sizes = (SizesStage()
        ..bodyWidthCm = 60
        ..bodyLengthCm = 100);
    DesignerLogic.applyModel(d, ModelPreset(modelId: 'm'));
    final e = LayoutEngine((k, c) => null);
    final s = e.stackSection(d.sleeve, 'آستین');
    expect(s.bands.every((b) => b.layer.isNotEmpty), true);
    expect(s.layerOrder.toSet().length, s.layerOrder.length);
    final b = e.back(d);
    final ci = b.layerOrder.indexOf('back.collar');
    final ri = b.layerOrder.indexOf('rekab');
    if (ci >= 0 && ri >= 0) expect(ri < ci, true);
  });

  test('پاک‌کن و PNG به JSON برمی‌گردند', () {
    final d = GarmentDesign(garmentId: 'g');
    d.erasures.add(EraseStroke(canvas: 'جلو بدن', layer: 'rekab', round: false, sizeCm: 2, pts: const [Offset(1, 2)]));
    d.pngs.add(PngItem(id: '1', canvas: 'جلو بدن', b64: 'AA==', rotationDeg: 45, flipH: true));
    final r = GarmentDesign.decode('g', d.encode());
    expect(r.erasures.single.round, false);
    expect(r.pngs.single.rotationDeg, 45);
    expect(r.pngs.single.flipH, true);
  });
}
