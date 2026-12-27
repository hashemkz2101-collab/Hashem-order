import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:hashem_order/designer/design_models.dart';
import 'package:hashem_order/designer/designer_logic.dart';
import 'package:hashem_order/designer/layout_engine.dart';
import 'package:hashem_order/designer/model_catalog.dart';

void main() {
  test('لایه‌ها: پندول بعد از همهٔ لایه‌های جیگ رسم می‌شود (روی جیگ)', () {
    final engine = LayoutEngine((k, c) => null);
    final d = GarmentDesign(garmentId: 'g')
      ..sizes = (SizesStage()
        ..bodyWidthCm = 60
        ..bodyLengthCm = 100
        ..jigWidthCm = 30
        ..jigLengthCm = 30
        ..collarWidthCm = 16
        ..collarLengthCm = 10
        ..pocketWidthCm = 20
        ..pocketLengthCm = 30);
    DesignerLogic.applyModel(d, ModelPreset(modelId: 'm'));
    d.pendol
      ..triangleHeightCm = 6
      ..floorCm = 5;
    d.jig.tahiCode = '12';
    final out = engine.front(d);
    final order = out.layerOrder;
    final pend = order.where((l) => l.startsWith('pendol')).map(order.indexOf).toList();
    final jig = order.where((l) => l.startsWith('jig')).map(order.indexOf).toList();
    expect(pend, isNotEmpty, reason: order.toString());
    expect(jig, isNotEmpty, reason: order.toString());
    expect(pend.reduce(math.min), greaterThan(jig.reduce(math.max)));
  });

  test('بخش ردیفی: contentTop بالای آخرین ردیف است و جان‌تک بالاتر می‌نشیند', () {
    final engine = LayoutEngine((k, c) => null);
    final sec = StackSection(widthCm: 30, heightCm: 60)
      ..rows.add(DecorationRow(code: '221', kind: AssetKind.tools));
    final l = engine.stackSection(sec, 'آستین');
    expect(l.contentTop, lessThanOrEqualTo(l.heightCm));
    expect(l.contentTop, greaterThanOrEqualTo(0));
  });
}
