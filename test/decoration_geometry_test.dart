import 'package:flutter_test/flutter_test.dart';
import 'package:hashem_order/designer/back_auto_layout.dart';
import 'package:hashem_order/designer/geometry/decoration_geometry.dart';

void main() {
  test('row metrics follow the old app rules', () {
    const tool = DecorationImageMetrics(8, 84, DecorationSource.tools);
    expect(tool.rowHeightCm, closeTo(2.199, 1e-9));
    expect(tool.repeatCm, closeTo(0.1968, 1e-9));
    const pattern = DecorationImageMetrics(96, 96, DecorationSource.patterns);
    expect(pattern.rowHeightCm, closeTo(2.54, 1e-9));
  });

  test('daman rows stack upward from the floor clearance', () {
    const m = DecorationImageMetrics(8, 84, DecorationSource.tools); // 2.199cm
    final rows = DecorationGeometry.damanLayout([(metrics: m, gapMm: 10), (metrics: m, gapMm: 5)], 110, 2);
    expect(rows[0].endCm, closeTo(107, 1e-9));
    expect(rows[0].startCm, closeTo(104.801, 1e-9));
    expect(rows[1].endCm, closeTo(104.301, 1e-9));
    expect(rows[1].startCm, closeTo(102.102, 1e-9));
  });

  test('cap centres: one cap or gap on the centre line', () {
    final one = DecorationGeometry.capCentersCm(CapCenterMode.capCentered, 10, 1, 2);
    expect(one, contains(5.0));
    final two = DecorationGeometry.capCentersCm(CapCenterMode.gapCentered, 10, 1, 2);
    expect(two, contains(3.5));
    expect(two, contains(6.5));
    expect(two, isNot(contains(5.0)));
    expect(DecorationGeometry.capCentersCm(CapCenterMode.capCentered, 0, 1, 2), isEmpty);
  });

  test('tiling keeps whole tiles only', () {
    expect(tileCenters(0, 10, 3), [2.0, 5.0, 8.0]);
    expect(tileCenters(0, 10, 3, phaseCm: 1), [2.5, 5.5, 8.5]);
    expect(tileCenters(0, 2, 3), isEmpty);
  });
}
