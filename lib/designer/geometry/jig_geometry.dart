// هندسهٔ جیگ جلوی لباس — بازسازی‌شده از برنامهٔ قبلی (JigGeometry).
// همهٔ اندازه‌ها به سانتی‌متر است. فرمول‌ها دقیقاً مطابق کد ماشینِ برنامهٔ قبلی نوشته شده‌اند.
//
// جیگ مستطیلی است از x = sideMargin تا bodyWidth − sideMargin و از y = topMargin تا topMargin + jigHeight.
// ابزارها در سه «مسیر» (باند) هم‌مرکز داخل این مستطیل چیده می‌شوند و یقه دو طرف دهانهٔ گردن است.
// «تهی» ناحیهٔ خالی وسط جیگ است که از ۱۱ سانتی‌متر پایین‌تر از بالای جیگ شروع می‌شود.

/// فاصله‌هایی که در برنامهٔ قبلی برای هر مدل/فاکتور به میلی‌متر تنظیم می‌شد.
/// در برنامهٔ قبلی این‌ها متغیرهای سراسری بودند (applyInvoiceToolSpacing: میلی‌متر ÷ ۱۰).
class JigSpacing {
  const JigSpacing({
    this.firstBandNextGapMm = 0,
    this.secondBandNextGapMm = 0,
    this.thirdBandNextGapMm = 0,
    this.tahiBottomGapMm = 0,
    this.collarBendMm = 0,
    this.collarTahiGapMm = 0,
    this.collarBottomGapMm = 0,
    this.secondCollarBendMm = 0,
    this.secondCollarGapMm = 0,
    this.collarUpperTurnMm = 0,
  });

  final double firstBandNextGapMm; // فاصله باند اول تا دوم
  final double secondBandNextGapMm; // فاصله باند دوم تا سوم
  final double thirdBandNextGapMm;
  final double tahiBottomGapMm; // فاصله پایین تهی از پایین جیگ
  final double collarBendMm; // اصلاح خم یقه
  final double collarTahiGapMm; // فاصله ابزارهای یقه از تهی
  final double collarBottomGapMm;
  final double secondCollarBendMm;
  final double secondCollarGapMm;
  final double collarUpperTurnMm;

  double get firstGapCm => firstBandNextGapMm / 10;
  double get secondGapCm => secondBandNextGapMm / 10;
  double get tahiBottomGapCm => tahiBottomGapMm / 10;
  double get collarTahiGapCm => collarTahiGapMm / 10;
  double get collarUpperTurnCm => collarUpperTurnMm / 10;

  Map<String, dynamic> toJson() => {
        'firstBandNextGapMm': firstBandNextGapMm,
        'secondBandNextGapMm': secondBandNextGapMm,
        'thirdBandNextGapMm': thirdBandNextGapMm,
        'tahiBottomGapMm': tahiBottomGapMm,
        'collarBendMm': collarBendMm,
        'collarTahiGapMm': collarTahiGapMm,
        'collarBottomGapMm': collarBottomGapMm,
        'secondCollarBendMm': secondCollarBendMm,
        'secondCollarGapMm': secondCollarGapMm,
        'collarUpperTurnMm': collarUpperTurnMm,
      };

  factory JigSpacing.fromJson(Map<String, dynamic> j) {
    double d(String k) => (j[k] as num?)?.toDouble() ?? 0;
    return JigSpacing(
      firstBandNextGapMm: d('firstBandNextGapMm'),
      secondBandNextGapMm: d('secondBandNextGapMm'),
      thirdBandNextGapMm: d('thirdBandNextGapMm'),
      tahiBottomGapMm: d('tahiBottomGapMm'),
      collarBendMm: d('collarBendMm'),
      collarTahiGapMm: d('collarTahiGapMm'),
      collarBottomGapMm: d('collarBottomGapMm'),
      secondCollarBendMm: d('secondCollarBendMm'),
      secondCollarGapMm: d('secondCollarGapMm'),
      collarUpperTurnMm: d('collarUpperTurnMm'),
    );
  }
}

class JigGeometryException implements Exception {
  JigGeometryException(this.message);
  final String message;
  @override
  String toString() => message;
}

class JigGeometry {
  /// مقادیر پیش‌فرض از سازندهٔ برنامهٔ قبلی
  JigGeometry(
    this.bodyWidthCm,
    this.bodyHeightCm, {
    this.sideMarginCm = 3,
    this.topMarginCm = 1,
    this.jigHeightCm = 48,
    this.neckWidthCm = 16,
    this.spacing = const JigSpacing(),
  }) {
    if (!(bodyWidthCm > sideMarginCm * 2)) {
      throw JigGeometryException('عرض بدن باید از دو برابر حاشیهٔ کنار بیشتر باشد.');
    }
    if (bodyHeightCm < topMarginCm + jigHeightCm) {
      throw JigGeometryException('طول بدن از ارتفاع جیگ کمتر است.');
    }
    if (!(neckWidthCm < bodyWidthCm - sideMarginCm * 2)) {
      throw JigGeometryException('عرض جیگ باید از عرض یقه بیشتر باشد.');
    }
  }

  final double bodyWidthCm; // +0x07
  final double bodyHeightCm; // +0x0f
  final double sideMarginCm; // +0x17
  final double topMarginCm; // +0x1f
  final double jigHeightCm; // +0x27
  final double neckWidthCm; // +0x2f
  final JigSpacing spacing;

  /// پهنای باند ابزار از روی ارتفاع تصویر (پیکسل): ۸۴ پیکسل = ۲٫۱۹۹ سانتی‌متر
  static double toolBandWidthCmForHeight(int heightPx) => heightPx * 2.199 / 84;

  /// طول تکرار ابزار در امتداد مسیر از روی عرض تصویر (پیکسل)
  static double toolRepeatCmForWidth(int widthPx) => widthPx * 0.1968 / 8;

  int get bodyWidthPx => (bodyWidthCm * 37.7953).truncate();

  double get jigLeft => sideMarginCm;
  double get jigRight => bodyWidthCm - sideMarginCm;
  double get jigTop => topMarginCm;
  double get jigBottom => topMarginCm + jigHeightCm;
  double get centerX => bodyWidthCm / 2;

  // ---------------------------------------------------------------- تهی
  double get tahiCenterXCm => bodyWidthCm / 2;
  double get tahiTopCm => topMarginCm + 11;
  double get tahiBottomCm => topMarginCm + jigHeightCm - spacing.tahiBottomGapCm;

  // ---------------------------------------------------------------- یقه
  double get collarTopStartCm => topMarginCm;
  double get collarUpperTurnCenterCm => topMarginCm + spacing.collarUpperTurnCm;

  /// مرکز باند یقهٔ بیرونی (چسبیده به دهانهٔ گردن)
  double collarOuterRightCenterCm(double bandCm) => bodyWidthCm / 2 + neckWidthCm / 2 + bandCm / 2;
  double collarOuterLeftCenterCm(double bandCm) => bodyWidthCm / 2 - neckWidthCm / 2 - bandCm / 2;

  /// مرکز باند یقهٔ داخلی، با فاصلهٔ «یقه از تهی»
  double collarInnerRightCenterCm(double bandCm, double tahiWidthCm) =>
      bodyWidthCm / 2 + tahiWidthCm / 2 + spacing.collarTahiGapCm + bandCm / 2;
  double collarInnerLeftCenterCm(double bandCm, double tahiWidthCm) =>
      bodyWidthCm / 2 - tahiWidthCm / 2 - spacing.collarTahiGapCm - bandCm / 2;

  /// برش یقه در محل کودوک‌ها: [شروع، پایان]
  List<double> collarCutAtKodoks(double kodokCm, double overlapMm, double startCm, double endCm) =>
      [startCm + kodokCm / 2 - overlapMm / 10, endCm - kodokCm / 2 + overlapMm / 10];

  // ---------------------------------------------------------------- مسیر اول (بیرونی‌ترین باند)
  double firstTopPathCenterCm(double bandCm) => topMarginCm + bandCm / 2;
  double firstBottomPathCenterCm(double bandCm) => topMarginCm + jigHeightCm - bandCm / 2;
  double firstLeftPathCenterCm(double bandCm) => sideMarginCm + bandCm / 2;
  double firstRightPathCenterCm(double bandCm) => bodyWidthCm - sideMarginCm - bandCm / 2;

  // ---------------------------------------------------------------- مسیر دوم
  double _secondInset(double firstBand, double secondBand) => firstBand / 2 + spacing.firstGapCm + secondBand / 2;

  double secondTopPathCenterCm(double firstBand, double secondBand) =>
      firstTopPathCenterCm(firstBand) + _secondInset(firstBand, secondBand);
  double secondBottomPathCenterCm(double firstBand, double secondBand) =>
      firstBottomPathCenterCm(firstBand) - _secondInset(firstBand, secondBand);
  double secondLeftPathCenterCm(double firstBand, double secondBand) =>
      firstLeftPathCenterCm(firstBand) + _secondInset(firstBand, secondBand);
  double secondRightPathCenterCm(double firstBand, double secondBand) =>
      firstRightPathCenterCm(firstBand) - _secondInset(firstBand, secondBand);

  // ---------------------------------------------------------------- مسیر سوم
  double _thirdInset(double secondBand, double thirdBand) => secondBand / 2 + spacing.secondGapCm + thirdBand / 2;

  double thirdTopPathCenterForBandsCm(double first, double second, double third) =>
      secondTopPathCenterCm(first, second) + _thirdInset(second, third);
  double thirdLeftPathCenterForBandsCm(double first, double second, double third) =>
      secondLeftPathCenterCm(first, second) + _thirdInset(second, third);
  double thirdBottomPathCenterForBandsCm(double first, double second, double third) =>
      secondBottomPathCenterCm(first, second) - _thirdInset(second, third);
  double thirdRightPathCenterForBandsCm(double first, double second, double third) =>
      secondRightPathCenterCm(first, second) - _thirdInset(second, third);

  /// مرکز مسیر سوم بعد از یک باند موازی
  double thirdPathCenterAfterParallelBandCm(double parallelCenter, double parallelBand, double thirdBand) =>
      parallelCenter + parallelBand / 2 + spacing.secondGapCm + thirdBand / 2;
  double thirdPathCenterBeforeParallelBandCm(double parallelCenter, double parallelBand, double thirdBand) =>
      parallelCenter - parallelBand / 2 - spacing.secondGapCm - thirdBand / 2;
}

/// مرکز یقه بالای شیرگ (collar_layout.collarCenterAboveShirag)
double collarCenterAboveShirag(double collarBandCm, double shiragTopCm, double shiragHeightCm) =>
    shiragTopCm - shiragHeightCm / 2 - collarBandCm / 2;
