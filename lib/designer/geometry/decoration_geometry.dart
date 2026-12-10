// هندسهٔ تزئینات (رکب، دامن، کپ) — بازسازی‌شده از برنامهٔ قبلی (DecorationGeometry).
// همهٔ اندازه‌ها به سانتی‌متر است، مگر جایی که پسوند Mm دارد.
import 'dart:math' as math;

/// منبع تصویر یک ردیف: پوشهٔ ابزارها یا پوشهٔ نقش‌ها (مدل‌های رکب)
enum DecorationSource {
  tools('tools'),
  patterns('patterns');

  const DecorationSource(this.key);
  final String key;

  static DecorationSource fromKey(String k) =>
      DecorationSource.values.firstWhere((e) => e.key == k, orElse: () => DecorationSource.tools);
}

/// چیدمان کپ‌ها روی ردیف: یک کپ دقیقاً وسط، یا وسطِ دو کپ روی خط وسط
enum CapCenterMode {
  capCentered('capCentered', 'یک کپ وسط'),
  gapCentered('gapCentered', 'دو کپ');

  const CapCenterMode(this.key, this.label);
  final String key;
  final String label;

  static CapCenterMode fromKey(String k) =>
      CapCenterMode.values.firstWhere((e) => e.key == k, orElse: () => CapCenterMode.capCentered);
}

/// ۹۶ نقطه در اینچ ← پیکسل در هر سانتی‌متر
const double decorationPxPerCm = 96 / 2.54;

/// اندازهٔ واقعی یک تصویر ردیف (DecorationImageMetrics)
class DecorationImageMetrics {
  const DecorationImageMetrics(this.widthPx, this.heightPx, this.source);
  final int widthPx;
  final int heightPx;
  final DecorationSource source;

  /// ارتفاع ردیف: ابزار ۸۴px = ۲٫۱۹۹cm، نقش با ۹۶ DPI
  double get rowHeightCm =>
      source == DecorationSource.tools ? heightPx * 2.199 / 84 : heightPx / decorationPxPerCm;

  /// طول تکرار در امتداد ردیف: ابزار ۸px = ۰٫۱۹۶۸cm، نقش با ۹۶ DPI
  double get repeatCm => source == DecorationSource.tools ? widthPx * 0.1968 / 8 : widthPx / decorationPxPerCm;
}

/// جای یک ردیف در راستای عمود بر ردیف: [startCm, endCm]
class DecorationRowLayout {
  const DecorationRowLayout(this.startCm, this.endCm);
  final double startCm;
  final double endCm;
  double get centerCm => (startCm + endCm) / 2;
  double get sizeCm => endCm - startCm;
}

class DecorationGeometry {
  DecorationGeometry._();

  /// ردیف‌های دامن از پایین بدن (منهای فاصله از کف) رو به بالا روی هم چیده می‌شوند.
  /// هر ردیف: پایین = بالای ردیف قبلی − فاصله، بالا = پایین − ارتفاع ردیف.
  /// خروجی: startCm = بالای ردیف، endCm = پایین ردیف.
  static List<DecorationRowLayout> damanLayout(
    List<({DecorationImageMetrics metrics, double gapMm})> rows,
    double bodyHeightCm,
    double bottomClearanceCm,
  ) {
    final out = <DecorationRowLayout>[];
    var y = bodyHeightCm - bottomClearanceCm;
    for (final r in rows) {
      final gap = r.gapMm.clamp(-1000.0, 1000.0) / 10;
      final bottom = y - gap;
      final top = bottom - r.metrics.rowHeightCm;
      out.add(DecorationRowLayout(top, bottom));
      y = top;
    }
    return out;
  }

  /// ردیف‌هایی که از یک لبه به سمت داخل روی هم چیده می‌شوند (مثل رکب پشت).
  /// startCm و endCm فاصله از لبه است.
  static List<DecorationRowLayout> inwardLayout(
    List<({DecorationImageMetrics metrics, double gapMm})> rows,
    double edgeGapCm,
  ) {
    final out = <DecorationRowLayout>[];
    var x = edgeGapCm;
    for (final r in rows) {
      final start = x + r.gapMm.clamp(-1000.0, 1000.0) / 10;
      final end = start + r.metrics.rowHeightCm;
      out.add(DecorationRowLayout(start, end));
      x = end;
    }
    return out;
  }

  /// مرکز کپ‌ها روی ردیفی به طول [lengthCm] (capCentersCm).
  /// گام = عرض کپ + فاصله؛ در حالت «یک کپ وسط» یک کپ روی خط وسط است،
  /// در حالت «دو کپ» خط وسط بین دو کپ می‌افتد. کپ‌هایی که کاملاً بیرون‌اند حذف می‌شوند.
  static List<double> capCentersCm(CapCenterMode mode, double lengthCm, double gapCm, double capWidthCm) {
    if (!(lengthCm > 0) || !(capWidthCm > 0)) return const [];
    final pitch = gapCm + capWidthCm;
    if (!(pitch > 0)) return const [];
    final half = lengthCm / 2;
    final offset = mode == CapCenterMode.capCentered ? 0.0 : pitch / 2;
    final n = math.min((lengthCm / pitch).ceil() + 2, 5000);
    final halfCap = capWidthCm / 2;
    final out = <double>[];
    for (var i = -n; i <= n; i++) {
      final c = i * pitch + half + offset;
      if (c + halfCap > 0 && c - halfCap < lengthCm) out.add(c);
    }
    return out;
  }

  /// پایان رکب: مرجع منهای فاصله (rekabEndCm)
  static double rekabEndCm(double referenceCm, double offsetCm) => referenceCm - offsetCm;
}
