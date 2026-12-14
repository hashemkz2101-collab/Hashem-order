// قواعد اندازه — استخراج‌شده از PartSizeRange، automaticJigWidthFor و NeckOpening.frontDepth برنامهٔ قبلی
import 'design_models.dart';

/// رنج اندازهٔ پیش‌فرض بخش‌ها بر اساس طول بدن
class PartSizeRange {
  PartSizeRange({
    required this.minBodyLengthCm,
    required this.maxBodyLengthCm,
    required this.sleeveWidthCm,
    required this.sleeveLengthCm,
    required this.pantsWidthCm,
    required this.pantsLengthCm,
    required this.takWidthCm,
    required this.takLengthCm,
    this.jigLengthCm = 48,
    required this.collarWidthCm,
    required this.collarLengthCm,
  });

  double minBodyLengthCm;
  double maxBodyLengthCm;
  double sleeveWidthCm;
  double sleeveLengthCm;
  double pantsWidthCm;
  double pantsLengthCm;
  double takWidthCm;
  double takLengthCm;
  double jigLengthCm;
  double collarWidthCm;
  double collarLengthCm;

  Map<String, dynamic> toJson() => {
        'minBodyLengthCm': minBodyLengthCm,
        'maxBodyLengthCm': maxBodyLengthCm,
        'sleeveWidthCm': sleeveWidthCm,
        'sleeveLengthCm': sleeveLengthCm,
        'pantsWidthCm': pantsWidthCm,
        'pantsLengthCm': pantsLengthCm,
        'takWidthCm': takWidthCm,
        'takLengthCm': takLengthCm,
        'jigLengthCm': jigLengthCm,
        'collarWidthCm': collarWidthCm,
        'collarLengthCm': collarLengthCm,
      };

  factory PartSizeRange.fromJson(Map<String, dynamic> j) => PartSizeRange(
        minBodyLengthCm: dd(j['minBodyLengthCm']),
        maxBodyLengthCm: dd(j['maxBodyLengthCm'], 70),
        sleeveWidthCm: dd(j['sleeveWidthCm'], 40),
        sleeveLengthCm: dd(j['sleeveLengthCm'], 40),
        pantsWidthCm: dd(j['pantsWidthCm'], 40),
        pantsLengthCm: dd(j['pantsLengthCm'], 40),
        takWidthCm: dd(j['takWidthCm'], 40),
        takLengthCm: dd(j['takLengthCm'], 40),
        jigLengthCm: dd(j['jigLengthCm'], 48),
        collarWidthCm: dd(j['collarWidthCm'], 12),
        collarLengthCm: dd(j['collarLengthCm'], 8.5),
      );

  /// مقادیر پیش‌فرض برنامهٔ قبلی
  static List<PartSizeRange> defaults() => [
        PartSizeRange(
            minBodyLengthCm: 0, maxBodyLengthCm: 70,
            sleeveWidthCm: 40, sleeveLengthCm: 40, pantsWidthCm: 40, pantsLengthCm: 40,
            takWidthCm: 40, takLengthCm: 40, collarWidthCm: 12, collarLengthCm: 8.5),
        PartSizeRange(
            minBodyLengthCm: 70, maxBodyLengthCm: 100,
            sleeveWidthCm: 50, sleeveLengthCm: 50, pantsWidthCm: 50, pantsLengthCm: 50,
            takWidthCm: 50, takLengthCm: 50, collarWidthCm: 14, collarLengthCm: 10),
        PartSizeRange(
            minBodyLengthCm: 100, maxBodyLengthCm: 150,
            sleeveWidthCm: 60, sleeveLengthCm: 60, pantsWidthCm: 60, pantsLengthCm: 60,
            takWidthCm: 60, takLengthCm: 60, collarWidthCm: 16, collarLengthCm: 11),
      ];
}

class SizeRules {
  static const double maxBodyWidthCm = 150;
  static const double minBodyLengthCm = 20;
  static const double maxBodyLengthCm = 180;

  /// فاصلهٔ بالای جیگ از لبهٔ بالای بدن
  static const double jigTopMarginCm = 1;

  /// عمق پیش‌فرض یقهٔ پشت
  static const double backCollarDepthDefaultCm = 5;

  /// رنج مناسب طول بدن؛ اگر در هیچ رنجی نبود نزدیک‌ترین
  static PartSizeRange rangeFor(List<PartSizeRange> ranges, double bodyLengthCm) {
    final list = ranges.isEmpty ? PartSizeRange.defaults() : ranges;
    for (var i = 0; i < list.length; i++) {
      final r = list[i];
      final last = i == list.length - 1;
      if (bodyLengthCm >= r.minBodyLengthCm &&
          (bodyLengthCm < r.maxBodyLengthCm || (last && bodyLengthCm <= r.maxBodyLengthCm))) {
        return r;
      }
    }
    PartSizeRange best = list.first;
    var bestDist = double.infinity;
    for (final r in list) {
      final dist = bodyLengthCm < r.minBodyLengthCm
          ? r.minBodyLengthCm - bodyLengthCm
          : (bodyLengthCm - r.maxBodyLengthCm).abs();
      if (dist < bestDist) {
        bestDist = dist;
        best = r;
      }
    }
    return best;
  }

  /// عرض خودکار جیگ = عرض بدن − حاشیه (۴/۵/۶/۸)، حداقل ۱
  static double automaticJigWidth(double bodyWidthCm) {
    final double margin;
    if (bodyWidthCm <= 30) {
      margin = 4;
    } else if (bodyWidthCm <= 39) {
      margin = 5;
    } else if (bodyWidthCm <= 45) {
      margin = 6;
    } else {
      margin = 8;
    }
    final w = bodyWidthCm - margin;
    return w < 1 ? 1 : w;
  }

  /// عمق (طول) یقه از روی عرض آن
  static double collarDepthFor(double widthCm) {
    final w = widthCm;
    if (w <= 12) return w * 8.5 / 12;
    if (w <= 14) return 8.5 + (w - 12) * 0.75;
    if (w <= 16) return 10 + (w - 14) * 0.5;
    return w * 11 / 16;
  }

  /// طول خودکار زیح از روی طول بدن (قاعدهٔ برنامهٔ قبلی طبق توضیح کاربر):
  /// تا ۵۲ → ۲۲؛ از ۵۳ تا ۱۰۶ هر ۳ سانت ۱ سانت؛ بعد از ۱۰۶ هر ۸ سانت ۲ سانت؛ سقف ۴۸.
  /// [rangeJigLengthCm] فقط سقف است (پیش‌فرض ۴۸). همیشه زیر حاشیهٔ بالا جا می‌شود.
  static double automaticJigLength(double bodyLengthCm, double rangeJigLengthCm) {
    final l = bodyLengthCm;
    double v;
    if (l <= 52) {
      v = 22.0;
    } else if (l <= 106) {
      v = 22.0 + ((l - 52) / 3).floor();
    } else {
      v = 22.0 + ((106 - 52) / 3).floor() + ((l - 106) / 8).floor() * 2;
    }
    final double cap = rangeJigLengthCm > 0 && rangeJigLengthCm < 48 ? rangeJigLengthCm : 48.0;
    if (v > cap) v = cap;
    final maxFit = bodyLengthCm - jigTopMarginCm;
    if (maxFit < 1) return 1;
    return v < maxFit ? v : maxFit;
  }

  /// محاسبهٔ خودکار اندازه‌های وابسته
  static void applyAutomatic(SizesStage s, List<PartSizeRange> ranges) {
    if (!s.hasBody) return;
    final r = rangeFor(ranges, s.bodyLengthCm);
    if (s.autoJig) {
      s.jigWidthCm = round1(automaticJigWidth(s.bodyWidthCm));
      s.jigLengthCm = round1(automaticJigLength(s.bodyLengthCm, r.jigLengthCm));
    }
    if (s.autoCollar) {
      s.collarWidthCm = r.collarWidthCm;
      s.collarLengthCm = r.collarLengthCm;
      s.backCollarWidthCm = r.collarWidthCm;
      s.backCollarLengthCm = backCollarDepthDefaultCm;
    }
  }

  static double round1(double v) => (v * 10).roundToDouble() / 10;

  /// بررسی اندازه‌ها؛ فهرست خطاها
  static List<String> validate(SizesStage s) {
    final e = <String>[];
    if (!(s.bodyWidthCm > 0 && s.bodyWidthCm <= maxBodyWidthCm)) {
      e.add('عرض بدن باید بیشتر از صفر و حداکثر ۱۵۰ سانتی‌متر باشد.');
    }
    if (s.bodyLengthCm < minBodyLengthCm || s.bodyLengthCm > maxBodyLengthCm) {
      e.add('طول بدن باید بین ۲۰ تا ۱۸۰ سانتی‌متر باشد.');
    }
    if (!s.computerPrint || e.isNotEmpty) return e;
    if (s.jigWidthCm > s.bodyWidthCm) e.add('عرض جیگ نباید از عرض بدن بیشتر باشد.');
    if (s.collarWidthCm >= s.jigWidthCm) e.add('عرض گردن باید از عرض جیگ کمتر باشد.');
    if (s.collarLengthCm >= s.collarWidthCm) e.add('عمق یقه باید از عرض آن کمتر باشد.');
    if (s.jigLengthCm + jigTopMarginCm > s.bodyLengthCm) {
      e.add('ارتفاع لباس برای جیگ ${s.jigLengthCm.toStringAsFixed(0)} سانتی‌متر کافی نیست.');
    }
    if (s.pocketWidthCm > 0 && s.pocketWidthCm >= s.bodyWidthCm) e.add('عرض جیب (پندول) باید از عرض بدن کمتر باشد.');
    return e;
  }
}
