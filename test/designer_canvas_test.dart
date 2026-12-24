import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:hashem_order/designer/design_models.dart';
import 'package:hashem_order/designer/layout_engine.dart';

void main() {
  test('پاک‌کن قرینه ذخیره و بازیابی می‌شود', () {
    final e = EraseStroke(canvas: 'c', layer: 'jig', round: false, sizeCm: 2, pts: [const Offset(1, 2)], mirror: true);
    final b = EraseStroke.fromJson(e.toJson())!;
    expect(b.mirror, isTrue);
    expect(EraseStroke.fromJson({...e.toJson()}..remove('mir'))!.mirror, isFalse);
  });

  test('PNG: زمینهٔ سفید ذخیره می‌شود و کپی با شناسهٔ تازه ساخته می‌شود', () {
    final g = PngItem(id: 'a', canvas: 'c', b64: 'x', x: 3, y: 4, rotationDeg: 45, whiteBg: true);
    final b = PngItem.fromJson(g.toJson())!;
    expect(b.whiteBg, isTrue);
    final c = g.copyWithId('b');
    expect(c.id, 'b');
    expect(c.x, 3);
    expect(c.whiteBg, isTrue);
  });

  test('لایهٔ رکب پشت دامن می‌رود', () {
    final l = CanvasLayout(widthCm: 10, heightCm: 10, title: 't');
    l.layerOrder.addAll(['daman', 'rekab', 'jig']);
    l.moveLayerBefore('rekab', 'daman');
    expect(l.layerOrder, ['rekab', 'daman', 'jig']);
  });
}
