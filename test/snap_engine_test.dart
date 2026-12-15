import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:hashem_order/designer/asset_library.dart';
import 'package:hashem_order/designer/design_models.dart';
import 'package:hashem_order/designer/layout_engine.dart';
import 'package:hashem_order/designer/snap_engine.dart';

void main() {
  final jig = Rect.fromLTWH(0, 0, 40, 30);
  const t = ToolInset(1.0, 1.5);

  test('گوشهٔ هندسی ابزار با شناسهٔ پایدار', () {
    expect(SnapEngine.cornerPoint(jig, t, ToolCorner.brIn), const Offset(38.5, 28.5));
    expect(SnapEngine.cornerPoint(jig, t, ToolCorner.brOut), const Offset(39, 29));
    expect(SnapEngine.cornerPoint(jig, t, ToolCorner.trIn), const Offset(38.5, 1.5));
    expect(ToolCorner.fromId('tr_out', ToolCorner.brIn), ToolCorner.trOut);
    expect(ToolCorner.fromId('???', ToolCorner.brIn), ToolCorner.brIn);
  });

  test('کودوک: چهار گوشه و چهار ضلع از لنگر', () {
    final k = SnapEngine.pieceAt(jig, t, ToolCorner.brIn, 5);
    expect(k.corner(0), const Offset(38.5, 28.5));
    expect(k.corner(1), const Offset(33.5, 28.5));
    expect(k.corner(2), const Offset(33.5, 23.5));
    expect(k.corner(3), const Offset(38.5, 23.5));
    expect(SnapEngine.fits(k, jig), isTrue);
    final m = k.mirroredX(20);
    expect(m.corner(0), const Offset(1.5, 28.5));
    expect(m.corner(2), const Offset(6.5, 23.5));
  });

  List<Offset> basePath(double d) => [
        Offset(20, 30 - d),
        Offset(40 - d, 30 - d),
        Offset(40 - d, d),
        Offset(25, d),
      ];

  bool continuous(List<Offset> p) {
    for (var i = 0; i + 1 < p.length; i++) {
      final a = p[i], b = p[i + 1];
      if ((a - b).distance < 1e-9) return false;
      // فقط پاره‌خط‌های افقی یا عمودی
      if ((a.dx - b.dx).abs() > 1e-9 && (a.dy - b.dy).abs() > 1e-9) return false;
    }
    return true;
  }

  test('ابزار بعدی دو ضلع آزاد کودوک پایین را دنبال می‌کند و به مسیر اصلی برمی‌گردد', () {
    final k = SnapEngine.pieceAt(jig, t, ToolCorner.brIn, 5);
    final r = SnapEngine.wrapPath(basePath(1.5), k);
    expect(r.snapped, isTrue);
    expect(r.rejoined, isTrue);
    expect(r.path.first, const Offset(20, 28.5));
    expect(r.path.contains(k.corner(2)), isTrue);
    expect(r.path.contains(k.corner(1)), isTrue);
    expect(r.path.contains(k.corner(3)), isTrue);
    expect(continuous(r.path), isTrue);
    expect(r.path.last, const Offset(25, 1.5));
  });

  test('کودوک بالا (قرینهٔ عمودی) و گوشهٔ بیرونی', () {
    final k = SnapEngine.pieceAt(jig, t, ToolCorner.trIn, 5);
    final r = SnapEngine.wrapPath(basePath(1.5), k);
    expect(r.snapped, isTrue);
    expect(r.path.contains(k.corner(2)), isTrue);
    expect(continuous(r.path), isTrue);
    expect(r.path.first, const Offset(20, 28.5));
  });

  test('تغییر اندازه یا ضخامت ابزار مسیر را دوباره محاسبه می‌کند', () {
    final a = SnapEngine.wrapPath(basePath(1.5), SnapEngine.pieceAt(jig, t, ToolCorner.brIn, 5));
    final b = SnapEngine.wrapPath(basePath(1.5), SnapEngine.pieceAt(jig, t, ToolCorner.brIn, 8));
    expect(a.path.contains(const Offset(33.5, 23.5)), isTrue);
    expect(b.path.contains(const Offset(30.5, 20.5)), isTrue);
    const t2 = ToolInset(2.0, 3.0);
    final c = SnapEngine.wrapPath(basePath(3.0), SnapEngine.pieceAt(jig, t2, ToolCorner.brIn, 5));
    expect(c.path.contains(const Offset(32, 22)), isTrue);
    expect(continuous(c.path), isTrue);
  });

  test('ابزار دوم هم‌مرکز بیرون ابزار اول می‌پیچد (بدون فاصله)', () {
    final k = SnapEngine.pieceAt(jig, t, ToolCorner.brIn, 5);
    // ابزار بعدی به ضخامت ۱ سانتی: مسیرش یک سانت بیرون‌تر از ضلع‌های آزاد
    final big = KodokPiece(anchor: k.anchor, u: k.u, v: k.v, size: 6);
    final r = SnapEngine.wrapPath(basePath(2.5), big);
    expect(r.rejoined, isTrue);
    expect(r.path.contains(big.corner(2)), isTrue);
    expect(continuous(r.path), isTrue);
  });

  test('مسیری که به کودوک نمی‌رسد بدون تغییر می‌ماند', () {
    final k = SnapEngine.pieceAt(jig, t, ToolCorner.brIn, 5);
    final p = [const Offset(0, 5), const Offset(10, 5)];
    final r = SnapEngine.wrapPath(p, k);
    expect(r.snapped, isFalse);
    expect(r.path, p);
  });

  test('ذخیره و بازکردن: رابطهٔ کودوک در JSON می‌ماند', () {
    final j = JigConfig()
      ..kodokEnabled = true
      ..kodokLowerRef = 'abc'
      ..kodokLowerCorner = 'br_out'
      ..kodokUpperRef = 'def'
      ..kodokUpperCorner = 'tr_out'
      ..kodokWrapCount = 2;
    final back = JigConfig.fromJson(j.toJson());
    expect(back.kodokLowerRef, 'abc');
    expect(back.kodokLowerCorner, 'br_out');
    expect(back.kodokUpperRef, 'def');
    expect(back.kodokUpperCorner, 'tr_out');
    expect(back.kodokWrapCount, 2);
  });

  test('چیدمان: کودوک با ابزار انتخابی ساخته می‌شود و ابزار بعد از مرجع دورش می‌پیچد', () {
    final engine = LayoutEngine((k, c) => ImageMetrics(1, 1));
    GarmentDesign make(String toolCode) {
      final d = GarmentDesign(garmentId: 'g')
        ..sizes = (SizesStage()
          ..bodyWidthCm = 60
          ..bodyLengthCm = 100
          ..jigWidthCm = 50
          ..jigLengthCm = 48
          ..collarWidthCm = 16
          ..collarLengthCm = 10);
      d.jig.edgeRows.addAll([for (var i = 0; i < 3; i++) DecorationRow(code: '211', gapMm: 0)]);
      d.jig.kodokEnabled = true;
      d.jig.kodokLower = true;
      d.jig.kodokLowerMm = 60;
      d.jig.kodokLowerRef = d.jig.edgeRows[1].id; // بعد از ابزار ۲
      d.jig.kodokWrapCount = 1;
      d.jig.kodokToolCode = toolCode;
      return d;
    }

    final none = CanvasLayout(widthCm: 60, heightCm: 100, title: '');
    engine.jig(none, make(''));
    final withTool = CanvasLayout(widthCm: 60, heightCm: 100, title: '');
    engine.jig(withTool, make('777'));
    // ابزار انتخابی واقعاً نوار تولید می‌کند (۳ حلقهٔ ۱ سانتی در مربع ۶ سانتی، ۴ ضلع، دو نیمه)
    final built = withTool.bands.where((b) => b.code == '777').length;
    expect(built, 3 * 4 * 2);
    expect(none.bands.where((b) => b.code == '777'), isEmpty);
    // ابزار ۳ دور کودوک می‌پیچد: بیش از ۴ پاره‌نوار در هر نیمه (خم‌ها)
    expect(withTool.bands.length, greaterThan(none.bands.length));
  });

  test('ابزار ۲ (مرجع کودوک پایین) دور ضلع چپ و بالای کودوک می‌پیچد و در گوشهٔ پایین‌چپ قطع می‌شود', () {
    final engine = LayoutEngine((k, c) => ImageMetrics(1, 1));
    final d = GarmentDesign(garmentId: 'g')
      ..sizes = (SizesStage()
        ..bodyWidthCm = 60
        ..bodyLengthCm = 100
        ..jigWidthCm = 50
        ..jigLengthCm = 48
        ..collarWidthCm = 16
        ..collarLengthCm = 10);
    d.jig.edgeRows.addAll([for (var i = 0; i < 3; i++) DecorationRow(code: '211', gapMm: 0)]);
    d.jig.kodokEnabled = true;
    d.jig.kodokLower = true;
    d.jig.kodokLowerMm = 60;
    d.jig.kodokLowerRef = d.jig.edgeRows[1].id;
    d.jig.kodokWrapCount = 1;
    final out = CanvasLayout(widthCm: 60, heightCm: 100, title: '');
    engine.jig(out, d);

    final r = engine.jigRect(d.sizes);
    // ابزار ۲: ضخامت ۱، لبهٔ داخلی ۲ سانتی؛ کودوک روی گوشهٔ داخلی (۲ از لبه‌ها) و ضلع ۶
    final right = r.right - 2, bottom = r.bottom - 2;
    final bands = out.bands.where((b) => b.tag == d.jig.edgeRows[1].id).toList();
    final rightHalf = bands.where((b) => b.a.dx > 30 && b.b.dx > 30).toList();
    // هر نیمه: بالا، ضلع راست، پایین (زیر کودوک)، چپ و بالای کودوک = ۵ پاره‌نوار؛ دو نیمه ۱۰ تا
    expect(bands.length, 10);
    bool near(double a, double b) => (a - b).abs() < 1e-6;
    // پاره‌نوار پایین کودوک تا گوشهٔ پایین-چپ کودوک (x = right - 6) می‌رود و جلوتر نمی‌رود
    final minX = rightHalf.where((b) => near(b.a.dy, bottom) && near(b.b.dy, bottom)).map((b) => math.min(b.a.dx, b.b.dx)).reduce(math.min);
    expect(minX, lessThan(right - 6 + 1.0));
    expect(minX, greaterThan(right - 6 - 1.5));
    // ضلع چپ کودوک: پاره‌نوار عمودی روی x = right - 6
    expect(rightHalf.any((b) => near(b.a.dx, right - 6) && near(b.b.dx, right - 6)), isTrue);
    // ضلع بالای کودوک: افقی روی y = bottom - 6
    expect(rightHalf.any((b) => near(b.a.dy, bottom - 6) && near(b.b.dy, bottom - 6)), isTrue);
  });

  test('کودوک بالا قرینهٔ کودوک پایین است و فاصلهٔ ابزار بعدی در کودوک اعمال می‌شود', () {
    final engine = LayoutEngine((k, c) => ImageMetrics(1, 1));
    GarmentDesign make({required double gapMm, required bool upper}) {
      final d = GarmentDesign(garmentId: 'g')
        ..sizes = (SizesStage()
          ..bodyWidthCm = 60
          ..bodyLengthCm = 100
          ..jigWidthCm = 50
          ..jigLengthCm = 48
          ..collarWidthCm = 16
          ..collarLengthCm = 10);
      d.jig.edgeRows.addAll([for (var i = 0; i < 3; i++) DecorationRow(code: '211', gapMm: i == 2 ? gapMm : 0)]);
      d.jig.kodokEnabled = true;
      d.jig.kodokLower = true;
      d.jig.kodokLowerMm = 60;
      d.jig.kodokLowerRef = d.jig.edgeRows[1].id;
      d.jig.kodokUpper = upper;
      d.jig.kodokUpperMm = 60;
      d.jig.kodokUpperRef = d.jig.edgeRows[1].id;
      d.jig.kodokWrapCount = 1;
      return d;
    }

    bool near(double a, double b) => (a - b).abs() < 1e-6;
    // فاصله ۲ میلی‌متر: ضلع چپ کودوک حلقه (ابزار ۲) به‌اندازهٔ فاصله به سمت داخل کودوک می‌رود، پس کودوک کوچک‌تر نمی‌شود؛ حلقه بزرگ‌تر می‌شود
    final out0 = CanvasLayout(widthCm: 60, heightCm: 100, title: '');
    final d0 = make(gapMm: 0, upper: true);
    engine.jig(out0, d0);
    final out1 = CanvasLayout(widthCm: 60, heightCm: 100, title: '');
    final d1 = make(gapMm: 20, upper: true);
    engine.jig(out1, d1);
    final r = engine.jigRect(d0.sizes);
    final right = r.right - 2, top = r.top + 2;
    final b0 = out0.bands.where((b) => b.tag == d0.jig.edgeRows[1].id).toList();
    final b1 = out1.bands.where((b) => b.tag == d1.jig.edgeRows[1].id).toList();
    expect(b0.length, b1.length);
    // کودوک بالا: پاره‌نوار افقی روی y = top + 6 و عمودی روی x = right - 6 (فاصلهٔ صفر)
    expect(b0.any((b) => near(b.a.dy, top + 6) && near(b.b.dy, top + 6)), isTrue);
    expect(b0.any((b) => near(b.a.dx, right - 6) && near(b.b.dx, right - 6)), isTrue);
    // فاصلهٔ ۲ سانتی‌متر: همان ضلع‌ها ۲ سانتی‌متر دورتر از کودوک (به سمت داخل زیح) می‌روند
    expect(b1.any((b) => near(b.a.dy, top + 6 + 2) && near(b.b.dy, top + 6 + 2)), isTrue);
    expect(b1.any((b) => near(b.a.dx, right - 6 - 2) && near(b.b.dx, right - 6 - 2)), isTrue);
  });
}
