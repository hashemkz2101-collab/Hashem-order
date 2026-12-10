import 'package:flutter_test/flutter_test.dart';
import 'package:hashem_order/designer/geometry/jig_geometry.dart';

void main() {
  test('first and second path centres', () {
    final g = JigGeometry(60, 110, spacing: const JigSpacing(firstBandNextGapMm: 5));
    expect(g.firstTopPathCenterCm(2), 2);
    expect(g.firstRightPathCenterCm(2), 56);
    expect(g.secondTopPathCenterCm(2, 2), closeTo(4.5, 1e-9));
    expect(g.tahiTopCm, 12);
    expect(JigGeometry.toolBandWidthCmForHeight(84), closeTo(2.199, 1e-9));
  });

  test('invalid jig throws', () {
    expect(() => JigGeometry(20, 30), throwsA(isA<JigGeometryException>()));
  });
}
