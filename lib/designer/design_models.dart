// مدل دادهٔ طراحی لباس — ۱۲ مرحله، مطابق منطق برنامهٔ قبلی.
// همهٔ طول‌ها به سانتی‌متر است مگر نامشان با Mm تمام شود (میلی‌متر).
import 'dart:convert';
import 'dart:ui' show Offset;

import '../core/format.dart';

double dd(Object? v, [double def = 0]) => v is num ? v.toDouble() : double.tryParse('$v') ?? def;
int ii(Object? v, [int def = 0]) => v is num ? v.toInt() : int.tryParse('$v') ?? def;
String ss(Object? v) => v?.toString() ?? '';
bool bb(Object? v, [bool def = false]) => v is bool ? v : (v == null ? def : v == 1 || v == '1' || v == 'true');
Map<String, dynamic> mm(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<dynamic> ll(Object? v) => v is List ? v : const [];

/// ۹۶ نقطه در اینچ ← پیکسل در هر سانتی‌متر
const double pxPerCmAt96Dpi = 37.7953;

/// پوشهٔ خروجی چاپ (جدا از پوشه‌های تصاویر)
const String printOutputFolderKey = 'print_output';

/// نوع پوشهٔ تصاویر
enum AssetKind {
  tools('tools', 'ابزارها'),
  tappe('tappe', 'تپه‌ها و کپ‌ها'),
  jantak('jantak', 'جان‌تک'),
  vol('vol', 'ول‌ها');

  const AssetKind(this.key, this.label);
  final String key;
  final String label;

  static AssetKind fromKey(String k) => AssetKind.values.firstWhere((e) => e.key == k, orElse: () => AssetKind.tools);
}

/// مراحل طراحی (ReceptionStage برنامهٔ قبلی)
enum DesignStage {
  sizes('اندازه‌ها'),
  tappe('تپه'),
  model('مدل'),
  sleeve('آستین'),
  pants('شلوار'),
  jig('جیگ'),
  trim('رکب و دامن'),
  pendol('پندول'),
  back('پشت بدن'),
  tak('تک'),
  scarf('روسری'),
  review('بازبینی نهایی');

  const DesignStage(this.label);
  final String label;
}

class DesignStatus {
  static const draft = 'draft';
  static const approved = 'approved';
  static String label(String s) => s == approved ? 'تأییدشده' : 'پیش‌نویس';
}

/// یک ردیف ابزار (DecorationRow)
class DecorationRow {
  DecorationRow({
    String? id,
    this.code = '',
    this.kind = AssetKind.tools,
    this.gapMm = 2,
    this.repeatGapMm = 0,
    this.fixed = false,
    this.enabled = true,
    this.reversed = false,
    this.mirroredH = false,
    this.kajkol = false,
    this.centerMode = 1,
    this.kindLocked = false,
  }) : id = id ?? newId();

  final String id;
  String code;
  AssetKind kind;

  /// فاصله از ابزار قبلی (میلی‌متر؛ منفی = روی ابزار قبلی می‌افتد)
  double gapMm;

  /// فاصلهٔ اضافه بین تکرارهای افقی تصویر
  double repeatGapMm;

  /// ابزار ثابت مدل (فقط در «تنظیمات تکمیلی» قابل تغییر)
  bool fixed;
  bool enabled;

  /// آینهٔ عمودی (وارونه از بالا به پایین) — برای دامن
  bool reversed;

  /// آینهٔ افقی (وارونه از چپ به راست) — برای رکب و درز
  bool mirroredH;

  /// ردیف کجکول که خودکار پشت طناب گذاشته شده (با تیک کجکول در مرحلهٔ مدل)
  bool kajkol;

  /// فقط برای کپ در جهت افقی (پیش‌فرض ۱): ۰ = عادی، ۱ = یک کپ در مرکز بوم، ۲ = وسط فاصلهٔ بین دو کپ در مرکز بوم
  int centerMode;

  /// پوشهٔ منبع را کاربر دستی انتخاب کرده؛ با ساخت دوبارهٔ ردیف‌ها از مدل عوض نمی‌شود
  bool kindLocked;

  bool get isCap => kind == AssetKind.tappe;

  DecorationRow clone({bool keepId = false}) => DecorationRow(
        id: keepId ? id : null,
        code: code,
        kind: kind,
        gapMm: gapMm,
        repeatGapMm: repeatGapMm,
        fixed: fixed,
        enabled: enabled,
        reversed: reversed,
        mirroredH: mirroredH,
        kajkol: kajkol,
        centerMode: centerMode,
        kindLocked: kindLocked,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'source': kind.key,
        'gapMm': gapMm,
        'repeatGapMm': repeatGapMm,
        'fixed': fixed,
        'enabled': enabled,
        'reversed': reversed,
        'mirroredH': mirroredH,
        'kajkol': kajkol,
        'capCenter': centerMode,
        'kindLocked': kindLocked,
      };

  factory DecorationRow.fromJson(Map<String, dynamic> j) => DecorationRow(
        id: ss(j['id']).isEmpty ? null : ss(j['id']),
        code: ss(j['code']),
        kind: AssetKind.fromKey(ss(j['source'])),
        gapMm: dd(j['gapMm'], 2),
        repeatGapMm: dd(j['repeatGapMm']),
        fixed: bb(j['fixed']),
        enabled: bb(j['enabled'], true),
        reversed: bb(j['reversed']),
        mirroredH: bb(j['mirroredH']),
        kajkol: bb(j['kajkol']),
        centerMode: j.containsKey('capCenter') ? ii(j['capCenter']) : 1,
        kindLocked: bb(j['kindLocked']),
      );

  static List<DecorationRow> listFrom(Object? v) =>
      ll(v).map((e) => DecorationRow.fromJson(mm(e))).toList();
}

/// چیدمان جان‌تک
enum JanTakArrangement {
  staggered('staggered', 'ردیفی (پلکانی)'),
  zigzag('zigzag', 'زیگزاگ'),
  grid('grid', 'شبکه‌ای'),
  triangle('triangle', 'مثلثی');

  const JanTakArrangement(this.key, this.label);
  final String key;
  final String label;
  static JanTakArrangement fromKey(String k) =>
      values.firstWhere((e) => e.key == k, orElse: () => JanTakArrangement.triangle);
}

/// تنظیمات جان‌تک یک بخش
class JanTakConfig {
  JanTakConfig({
    this.enabled = false,
    this.code = '',
    this.kind = AssetKind.jantak,
    this.baseCount = 3,
    this.rowCount = 3,
    this.horizontalGapMm = 20,
    this.verticalGapMm = 20,
    this.initialGapMm = 20,
    this.arrangement = JanTakArrangement.triangle,
    this.offsetXMm = 0,
  });

  bool enabled;
  String code;
  AssetKind kind;

  /// تعداد گل در ردیف اول (پایه)
  int baseCount;

  /// تعداد ردیف (برای ردیفی/شبکه‌ای/زیگزاگ)
  int rowCount;
  double horizontalGapMm;
  double verticalGapMm;

  /// فاصلهٔ ردیف اول از بالای آخرین ابزار (کپ)
  double initialGapMm;
  JanTakArrangement arrangement;

  /// جابه‌جایی افقی دستی کل گروه
  double offsetXMm;

  JanTakConfig clone() => JanTakConfig.fromJson(toJson());

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'code': code,
        'source': kind.key,
        'baseCount': baseCount,
        'rowCount': rowCount,
        'horizontalGapMm': horizontalGapMm,
        'verticalGapMm': verticalGapMm,
        'initialGapMm': initialGapMm,
        'arrangement': arrangement.key,
        'offsetXMm': offsetXMm,
      };

  factory JanTakConfig.fromJson(Map<String, dynamic> j) => JanTakConfig(
        enabled: bb(j['enabled']),
        code: ss(j['code']),
        kind: AssetKind.fromKey(ss(j['source']).isEmpty ? 'jantak' : ss(j['source'])),
        baseCount: ii(j['baseCount'], 3),
        rowCount: ii(j['rowCount'], 3),
        horizontalGapMm: dd(j['horizontalGapMm'], 20),
        verticalGapMm: dd(j['verticalGapMm'], 20),
        initialGapMm: dd(j['initialGapMm'], 20),
        arrangement: JanTakArrangement.fromKey(ss(j['arrangement'])),
        offsetXMm: dd(j['offsetXMm']),
      );
}

/// یک ردیف ول: ردیف اول ول وسط است؛ هر ردیف بعدی یک ول در دو طرف ردیف قبلی
class VolRow {
  VolRow({
    String? id,
    this.code = '',
    this.kind = AssetKind.vol,
    this.sideGapMm = 10,
    this.floorOffsetMm = 0,
    this.repeat = 1,
    this.repeatGapMm = 10,
  }) : id = id ?? newId();

  final String id;
  String code;

  /// منبع تصویر: پوشهٔ ول، یا کپ/گل‌ها، یا ابزارها (بنوک)
  AssetKind kind;

  /// فاصلهٔ افقی از ول ردیف قبلی
  double sideGapMm;

  /// جابه‌جایی عمودی اضافه نسبت به پایهٔ ول‌ها
  double floorOffsetMm;

  /// تعداد تکرار رو به بالا
  int repeat;

  /// فاصلهٔ بین تکرارها (فقط عددی)
  double repeatGapMm;

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'source': kind.key,
        'sideGapMm': sideGapMm,
        'floorOffsetMm': floorOffsetMm,
        'repeat': repeat,
        'repeatGapMm': repeatGapMm,
      };

  factory VolRow.fromJson(Map<String, dynamic> j) => VolRow(
        id: ss(j['id']).isEmpty ? null : ss(j['id']),
        code: ss(j['code']),
        kind: AssetKind.fromKey(ss(j['source']).isEmpty ? 'vol' : ss(j['source'])),
        sideGapMm: dd(j['sideGapMm'], 10),
        floorOffsetMm: dd(j['floorOffsetMm']),
        repeat: ii(j['repeat'], 1),
        repeatGapMm: dd(j['repeatGapMm'], 10),
      );
}

/// تنظیمات ول (VolConfiguration)
class VolConfig {
  VolConfig({this.enabled = false, this.capGapMm = 20, List<VolRow>? rows}) : rows = rows ?? [VolRow()];

  bool enabled;

  /// فاصلهٔ ول‌ها از بالای کپ
  double capGapMm;
  final List<VolRow> rows;

  VolConfig clone() => VolConfig.fromJson(toJson());

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'capGapMm': capGapMm,
        'rows': rows.map((e) => e.toJson()).toList(),
      };

  factory VolConfig.fromJson(Map<String, dynamic> j) {
    final rows = ll(j['rows']).map((e) => VolRow.fromJson(mm(e))).toList();
    return VolConfig(enabled: bb(j['enabled']), capGapMm: dd(j['capGapMm'], 20), rows: rows.isEmpty ? null : rows);
  }
}

/// بخشی که ابزارها از پایین به بالا روی هم چیده می‌شوند (آستین، شلوار، تک)
class StackSection {
  StackSection({
    this.widthCm = 50,
    this.heightCm = 50,
    List<DecorationRow>? rows,
    JanTakConfig? janTak,
    VolConfig? vol,
    this.note = '',
  })  : rows = rows ?? [],
        janTak = janTak ?? JanTakConfig(),
        vol = vol ?? VolConfig();

  double widthCm;
  double heightCm;
  final List<DecorationRow> rows;
  JanTakConfig janTak;
  VolConfig vol;
  String note;

  Map<String, dynamic> toJson() => {
        'widthCm': widthCm,
        'heightCm': heightCm,
        'rows': rows.map((e) => e.toJson()).toList(),
        'janTak': janTak.toJson(),
        'vol': vol.toJson(),
        'note': note,
      };

  factory StackSection.fromJson(Map<String, dynamic> j) => StackSection(
        widthCm: dd(j['widthCm'], 50),
        heightCm: dd(j['heightCm'], 50),
        rows: DecorationRow.listFrom(j['rows']),
        janTak: JanTakConfig.fromJson(mm(j['janTak'])),
        vol: VolConfig.fromJson(mm(j['vol'])),
        note: ss(j['note']),
      );
}

/// رکب: ستون‌های عمودی قرینه در دو طرف
class RekabConfig {
  RekabConfig({
    List<DecorationRow>? rows,
    this.innerOffsetMm = 0,
    this.topOffsetMm = 0,
    this.capGapMm = 10,
    this.capCode = '',
    this.capRepeatGapMm = 0,
  }) : rows = rows ?? [];

  /// ابزارهای رکب از داخل (سمت جیگ/وسط) به بیرون؛ gapMm = فاصلهٔ افقی از ابزار قبلی
  final List<DecorationRow> rows;

  /// جابه‌جایی افقی کل ابزارهای رکب (از هر دو رکب راست و چپ)
  double innerOffsetMm;

  /// جابه‌جایی عمودی نوار رکب (بالا/پایین)
  double topOffsetMm;

  /// فاصلهٔ پایین رکب از بالای کپ دامن
  double capGapMm;

  /// کپ انتهای رکب (اختیاری)
  String capCode;

  /// فاصلهٔ بین کپ‌های رکب
  double capRepeatGapMm;

  RekabConfig clone() => RekabConfig.fromJson(toJson());

  Map<String, dynamic> toJson() => {
        'rows': rows.map((e) => e.toJson()).toList(),
        'innerOffsetMm': innerOffsetMm,
        'topOffsetMm': topOffsetMm,
        'capGapMm': capGapMm,
        'capCode': capCode,
        'capRepeatGapMm': capRepeatGapMm,
      };

  factory RekabConfig.fromJson(Map<String, dynamic> j) => RekabConfig(
        rows: DecorationRow.listFrom(j['rows']),
        innerOffsetMm: dd(j['innerOffsetMm']),
        topOffsetMm: dd(j['topOffsetMm']),
        capGapMm: dd(j['capGapMm'], 10),
        capCode: ss(j['capCode']),
        capRepeatGapMm: dd(j['capRepeatGapMm']),
      );
}

/// دامن + رکب یک طرف بدن (جلو یا پشت)
class BodyTrim {
  BodyTrim({List<DecorationRow>? daman, this.damanFloorMm = 50, RekabConfig? rekab})
      : daman = daman ?? [],
        rekab = rekab ?? RekabConfig();

  /// ردیف‌های دامن (افقی، از کف به بالا)
  final List<DecorationRow> daman;

  /// فاصلهٔ ردیف اول دامن از کف
  double damanFloorMm;
  RekabConfig rekab;

  BodyTrim clone() => BodyTrim.fromJson(toJson());

  Map<String, dynamic> toJson() => {
        'daman': daman.map((e) => e.toJson()).toList(),
        'damanFloorMm': damanFloorMm,
        'rekab': rekab.toJson(),
      };

  factory BodyTrim.fromJson(Map<String, dynamic> j) => BodyTrim(
        daman: DecorationRow.listFrom(j['daman']),
        damanFloorMm: dd(j['damanFloorMm'], 50),
        rekab: RekabConfig.fromJson(mm(j['rekab'])),
      );
}

/// انتهای پندول
enum PendolEnding {
  kodok('kodok', 'کودوک'),
  flower('flower', 'گل'),
  kodokSkirt('kodok-skirt', 'کودوک دمنی');

  const PendolEnding(this.key, this.label);
  final String key;
  final String label;
  static PendolEnding fromKey(String k) => values.firstWhere((e) => e.key == k, orElse: () => PendolEnding.kodok);
}

class PendolConfig {
  PendolConfig({
    this.enabled = true,
    List<DecorationRow>? rows,
    this.triangleHeightCm = 13,
    this.floorCm = 5,
    this.kodokCount = 4,
    this.kodokCode = '',
    this.kodokGapMm = 5,
    this.ending = PendolEnding.kodok,
    this.triangleCode = '',
    this.note = '',
    this.kodokToolCode = '',
    this.kodokToolCount = 0,
    this.kodokAfterId = '',
    this.noKodok = false,
    this.auto = true,
  }) : rows = rows ?? [];

  bool enabled;

  /// ابزار ساخت کودوک: هر کودوک با حلقه‌هایی از این ابزار ساخته می‌شود (خالی = بدون حلقه)
  String kodokToolCode;

  /// تعداد حلقهٔ ابزار دور هر کودوک؛ ۰ = خودکار (تا پر شدن فضا و کنار گذاشتن جای تپهٔ وسط)
  int kodokToolCount;

  /// شناسهٔ ردیفی که کودوک‌ها بعد از آن ساخته می‌شوند؛ خالی = بعد از آخرین ابزار.
  /// این ابزار بین کودوک‌ها به‌صورت خط افقی هم می‌آید.
  String kodokAfterId;

  /// بدون کودوک: نه کودوک ساخته می‌شود و نه خط جداکنندهٔ بین کودوک‌ها
  bool noKodok;

  /// ترتیب و فاصلهٔ ابزارها خودکار از تعریف مدل و آستین می‌آید (با ویرایش دستی خاموش می‌شود)
  bool auto;

  /// ابزارها از لبهٔ بیرونی پندول به داخل
  final List<DecorationRow> rows;
  double triangleHeightCm;

  /// فاصلهٔ پایین پندول از کف
  double floorCm;
  int kodokCount;
  String kodokCode;
  double kodokGapMm;
  PendolEnding ending;

  /// الگوی پر کنندهٔ مثلث (یک قطعهٔ جدا، نه ردیف ابزار)
  String triangleCode;
  String note;

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'rows': rows.map((e) => e.toJson()).toList(),
        'triangleHeightCm': triangleHeightCm,
        'floorCm': floorCm,
        'kodokCount': kodokCount,
        'kodokCode': kodokCode,
        'kodokGapMm': kodokGapMm,
        'ending': ending.key,
        'triangleCode': triangleCode,
        'note': note,
        'kodokToolCode': kodokToolCode,
        'kodokToolCount': kodokToolCount,
        'kodokAfterId': kodokAfterId,
        'noKodok': noKodok,
        'auto': auto,
      };

  factory PendolConfig.fromJson(Map<String, dynamic> j) => PendolConfig(
        enabled: bb(j['enabled'], true),
        rows: DecorationRow.listFrom(j['rows']),
        triangleHeightCm: dd(j['triangleHeightCm'], 13),
        floorCm: dd(j['floorCm'], 5),
        kodokCount: ii(j['kodokCount'], 4),
        kodokCode: ss(j['kodokCode']),
        kodokGapMm: dd(j['kodokGapMm'], 5),
        ending: PendolEnding.fromKey(ss(j['ending'])),
        triangleCode: ss(j['triangleCode']),
        note: ss(j['note']),
        kodokToolCode: ss(j['kodokToolCode']),
        kodokToolCount: ii(j['kodokToolCount'], 0),
        kodokAfterId: ss(j['kodokAfterId']),
        noKodok: bb(j['noKodok'], false),
        auto: bb(j['auto'], false),
      );
}

/// جیگ (زیح) و یقه
class JigConfig {
  JigConfig({
    this.tahiCode = '',
    this.centerCode = '',
    this.tahiBottomGapMm = 22,
    this.tahiTopCm = 11,
    this.sideBottomGapMm = 22,
    this.tappe2Code = '',
    this.tappe1GapMm = 0,
    this.tappe2OffsetXMm = 0,
    this.tappe2GapMm = 0,
    this.tappe2OffsetYMm = 0,
    this.sideBendCm = 0,
    this.kodokEnabled = false,
    this.kodokLower = true,
    this.kodokLowerMm = 50,
    this.kodokUpper = false,
    this.kodokUpperMm = 30,
    this.kodokAuto = false,
    this.kodokCode = '',
    this.kodokRotated45 = false,
    this.kodokWrapCount = 1,
    this.kodokToolCode = '',
    this.kodokToolCount = 0,
    this.kodokLowerRef = '',
    this.kodokLowerCorner = 'br_in',
    this.kodokUpperRef = '',
    this.kodokUpperCorner = 'tr_in',
    List<DecorationRow>? tahiSideRows,
    List<DecorationRow>? edgeRows,
    this.note = '',
  })  : tahiSideRows = tahiSideRows ?? [],
        edgeRows = edgeRows ?? [];

  /// کد تویی (تهی)
  String tahiCode;

  /// ابزار وسط زیح
  String centerCode;
  double tahiBottomGapMm;

  /// شروع تویی از بالای جیگ
  double tahiTopCm;

  /// فاصلهٔ انتهای پایین ابزارهای کنار تویی از کف جیگ (میلی‌متر)
  double sideBottomGapMm;

  /// تپهٔ دوم دل زیح (متحرک): کد، جابه‌جایی افقی/عمودی و فاصلهٔ عمودی بین تکرارها
  String tappe2Code;

  /// فاصلهٔ عمودی بین تپه‌های اصلی (کد ابزار وسط زیح)
  double tappe1GapMm;
  double tappe2OffsetXMm;
  double tappe2GapMm;
  double tappe2OffsetYMm;

  /// طول خم پایین ابزارهای کنار تویی به سمت بیرون (سانتی‌متر)؛ ۰ = تا حلقهٔ بیرونی
  double sideBendCm;

  /// کودوک: مربع‌های گوشهٔ دل زیح (پایین و بالا، دو طرف). لایه‌های اطراف از ابزارهای کنار زیح
  /// ساخته می‌شوند (تا جایی که فضا باشد) و وسط آن تپهٔ کودوک (کد تپه وسط کودوک) است.
  bool kodokEnabled;
  bool kodokLower;
  double kodokLowerMm; // اندازهٔ بیرونی مربع
  bool kodokUpper;
  double kodokUpperMm;

  /// اندازهٔ خودکار کودوک دور تپه (لایه‌ها + تپه)
  bool kodokAuto;
  String kodokCode;

  /// چرخش ۴۵ درجهٔ تپهٔ وسط کودوک
  bool kodokRotated45;

  /// اتصال کودوک به ابزار مرجع: شناسهٔ ردیف ابزار (خالی = خودکار: بنوک دوم، یا ابزار اول) و شناسهٔ گوشهٔ
  /// هندسی آن (tr_out, tr_in, br_out, br_in). موقعیت کودوک از همین رابطه محاسبه می‌شود.
  /// تعداد ابزارهای بعد از ابزار مرجع که دور کودوک می‌پیچند؛ ابزارهای بعدتر لایهٔ داخل کودوک‌اند
  int kodokWrapCount;

  /// ابزاری که کودوک واقعاً با آن ساخته می‌شود (حلقه‌های هم‌مرکز داخل مربع) و تعداد حلقه‌ها (۰ = خودکار تا پر شدن)
  String kodokToolCode;
  int kodokToolCount;
  String kodokLowerRef;
  String kodokLowerCorner;
  String kodokUpperRef;
  String kodokUpperCorner;

  /// ابزارهای کنار تویی (از اول آستین)
  final List<DecorationRow> tahiSideRows;

  /// ابزارهای کنار زیح (از آخر آستین بدون کپ)
  final List<DecorationRow> edgeRows;
  String note;

  Map<String, dynamic> toJson() => {
        'tahiCode': tahiCode,
        'centerCode': centerCode,
        'tahiBottomGapMm': tahiBottomGapMm,
        'tahiTopCm': tahiTopCm,
        'sideBottomGapMm': sideBottomGapMm,
        'tappe2Code': tappe2Code,
        'tappe1GapMm': tappe1GapMm,
        'tappe2OffsetXMm': tappe2OffsetXMm,
        'tappe2GapMm': tappe2GapMm,
        'tappe2OffsetYMm': tappe2OffsetYMm,
        'sideBendCm': sideBendCm,
        'kodokEnabled': kodokEnabled,
        'kodokLower': kodokLower,
        'kodokLowerMm': kodokLowerMm,
        'kodokUpper': kodokUpper,
        'kodokUpperMm': kodokUpperMm,
        'kodokAuto': kodokAuto,
        'kodokCode': kodokCode,
        'kodokRotated45': kodokRotated45,
        'kodokWrapCount': kodokWrapCount,
        'kodokToolCode': kodokToolCode,
        'kodokToolCount': kodokToolCount,
        'kodokLowerRef': kodokLowerRef,
        'kodokLowerCorner': kodokLowerCorner,
        'kodokUpperRef': kodokUpperRef,
        'kodokUpperCorner': kodokUpperCorner,
        'tahiSideRows': tahiSideRows.map((e) => e.toJson()).toList(),
        'edgeRows': edgeRows.map((e) => e.toJson()).toList(),
        'note': note,
      };

  factory JigConfig.fromJson(Map<String, dynamic> j) => JigConfig(
        tahiCode: ss(j['tahiCode']),
        centerCode: ss(j['centerCode']),
        tahiBottomGapMm: dd(j['tahiBottomGapMm'], 22),
        tahiTopCm: dd(j['tahiTopCm'], 11),
        sideBottomGapMm: dd(j['sideBottomGapMm'], 22),
        tappe2Code: ss(j['tappe2Code']),
        tappe1GapMm: dd(j['tappe1GapMm']),
        tappe2OffsetXMm: dd(j['tappe2OffsetXMm']),
        tappe2GapMm: dd(j['tappe2GapMm']),
        tappe2OffsetYMm: dd(j['tappe2OffsetYMm']),
        sideBendCm: dd(j['sideBendCm']),
        kodokEnabled: bb(j['kodokEnabled']),
        kodokLower: bb(j['kodokLower'], true),
        kodokLowerMm: dd(j['kodokLowerMm'], 50),
        kodokUpper: bb(j['kodokUpper']),
        kodokUpperMm: dd(j['kodokUpperMm'], 30),
        kodokAuto: bb(j['kodokAuto']),
        kodokCode: ss(j['kodokCode']),
        kodokRotated45: bb(j['kodokRotated45']),
        kodokWrapCount: (j['kodokWrapCount'] is num) ? (j['kodokWrapCount'] as num).toInt().clamp(1, 20) : 1,
        kodokToolCode: ss(j['kodokToolCode']),
        kodokToolCount: (j['kodokToolCount'] is num) ? (j['kodokToolCount'] as num).toInt().clamp(0, 50) : 0,
        kodokLowerRef: ss(j['kodokLowerRef']),
        kodokLowerCorner: ss(j['kodokLowerCorner']).isEmpty ? 'br_in' : ss(j['kodokLowerCorner']),
        kodokUpperRef: ss(j['kodokUpperRef']),
        kodokUpperCorner: ss(j['kodokUpperCorner']).isEmpty ? 'tr_in' : ss(j['kodokUpperCorner']),
        tahiSideRows: DecorationRow.listFrom(j['tahiSideRows']),
        edgeRows: DecorationRow.listFrom(j['edgeRows']),
        note: ss(j['note']),
      );
}

/// مرحلهٔ ۱: اندازه‌ها
class SizesStage {
  SizesStage({
    this.bodyWidthCm = 0,
    this.bodyLengthCm = 0,
    this.pocketWidthCm = 0,
    this.pocketLengthCm = 0,
    this.jigWidthCm = 0,
    this.jigLengthCm = 0,
    this.collarWidthCm = 0,
    this.collarLengthCm = 0,
    this.backCollarWidthCm = 0,
    this.backCollarLengthCm = 0,
    this.autoJig = true,
    this.autoCollar = true,
    this.printTypeId = '',
    this.printTypeName = '',
    this.computerPrint = true,
  });

  double bodyWidthCm;
  double bodyLengthCm;
  double pocketWidthCm; // جیب = پندول
  double pocketLengthCm;
  double jigWidthCm;
  double jigLengthCm;
  double collarWidthCm;
  double collarLengthCm;

  /// یقهٔ پشت (۰ = مثل یقهٔ جلو / عمق پیش‌فرض)
  double backCollarWidthCm;
  double backCollarLengthCm;
  bool autoJig;
  bool autoCollar;
  String printTypeId;
  String printTypeName;

  /// فقط چاپ کامپیوتری طراحی کامل دارد؛ چاپ دستی فقط آستین
  bool computerPrint;

  bool get hasBody => bodyWidthCm > 0 && bodyLengthCm > 0;

  Map<String, dynamic> toJson() => {
        'bodyWidthCm': bodyWidthCm,
        'bodyLengthCm': bodyLengthCm,
        'pocketWidthCm': pocketWidthCm,
        'pocketLengthCm': pocketLengthCm,
        'jigWidthCm': jigWidthCm,
        'jigLengthCm': jigLengthCm,
        'collarWidthCm': collarWidthCm,
        'collarLengthCm': collarLengthCm,
        'backCollarWidthCm': backCollarWidthCm,
        'backCollarLengthCm': backCollarLengthCm,
        'autoJig': autoJig,
        'autoCollar': autoCollar,
        'printTypeId': printTypeId,
        'printTypeName': printTypeName,
        'computerPrint': computerPrint,
      };

  factory SizesStage.fromJson(Map<String, dynamic> j) => SizesStage(
        bodyWidthCm: dd(j['bodyWidthCm']),
        bodyLengthCm: dd(j['bodyLengthCm']),
        pocketWidthCm: dd(j['pocketWidthCm']),
        pocketLengthCm: dd(j['pocketLengthCm']),
        jigWidthCm: dd(j['jigWidthCm']),
        jigLengthCm: dd(j['jigLengthCm']),
        collarWidthCm: dd(j['collarWidthCm']),
        collarLengthCm: dd(j['collarLengthCm']),
        backCollarWidthCm: dd(j['backCollarWidthCm']),
        backCollarLengthCm: dd(j['backCollarLengthCm']),
        autoJig: bb(j['autoJig'], true),
        autoCollar: bb(j['autoCollar'], true),
        printTypeId: ss(j['printTypeId']),
        printTypeName: ss(j['printTypeName']),
        computerPrint: bb(j['computerPrint'], true),
      );
}

/// مرحلهٔ ۲: تپه
class TappeStage {
  TappeStage({
    this.code = '',
    this.janTak = false,
    this.janTakCode = '',
    this.vol = false,
    this.volCode = '',
    this.janTakNote = '',
    this.sarkopag = false,
    this.janTakFee = 0,
    this.volFee = 0,
    this.volExtraFee = 0,
  });

  String code;
  bool janTak;
  String janTakCode;
  bool vol;
  String volCode;
  String janTakNote;
  bool sarkopag;
  int janTakFee;
  int volFee;

  /// مبلغ اضافهٔ دستی ول
  int volExtraFee;

  Map<String, dynamic> toJson() => {
        'code': code,
        'janTak': janTak,
        'janTakCode': janTakCode,
        'vol': vol,
        'volCode': volCode,
        'janTakNote': janTakNote,
        'sarkopag': sarkopag,
        'janTakFee': janTakFee,
        'volFee': volFee,
        'volExtraFee': volExtraFee,
      };

  factory TappeStage.fromJson(Map<String, dynamic> j) => TappeStage(
        code: ss(j['code']),
        janTak: bb(j['janTak']),
        janTakCode: ss(j['janTakCode']),
        vol: bb(j['vol']),
        volCode: ss(j['volCode']),
        janTakNote: ss(j['janTakNote']),
        sarkopag: bb(j['sarkopag']),
        janTakFee: ii(j['janTakFee']),
        volFee: ii(j['volFee']),
        volExtraFee: ii(j['volExtraFee']),
      );
}

/// طرح کامل یک لباس
/// یک خط پاک‌کن روی یک لایه (مختصات بر حسب سانتی‌متر روی بوم)
class EraseStroke {
  EraseStroke({required this.canvas, required this.layer, required this.round, required this.sizeCm, required this.pts, this.mirror = false});

  /// قرینه نسبت به خط عمودی وسط بوم: هر نقطهٔ پاک‌شده، قرینه‌اش هم پاک می‌شود
  final bool mirror;
  final String canvas;
  final String layer;
  final bool round;
  final double sizeCm;
  final List<Offset> pts;

  Map<String, dynamic> toJson() => {
        'canvas': canvas,
        'layer': layer,
        'round': round,
        'size': sizeCm,
        if (mirror) 'mir': true,
        'pts': [for (final p in pts) [double.parse(p.dx.toStringAsFixed(2)), double.parse(p.dy.toStringAsFixed(2))]],
      };

  static EraseStroke? fromJson(Object? j) {
    if (j is! Map) return null;
    final pts = <Offset>[];
    final raw = j['pts'];
    if (raw is List) {
      for (final e in raw) {
        if (e is List && e.length >= 2 && e[0] is num && e[1] is num) {
          pts.add(Offset((e[0] as num).toDouble(), (e[1] as num).toDouble()));
        }
      }
    }
    if (pts.isEmpty) return null;
    return EraseStroke(
      canvas: '${j['canvas'] ?? ''}',
      layer: '${j['layer'] ?? ''}',
      round: j['round'] != false,
      sizeCm: ((j['size'] as num?) ?? 1).toDouble().clamp(0.1, 200).toDouble(),
      pts: pts,
      mirror: j['mir'] == true,
    );
  }
}

/// تصویر PNG واردشده به یک بوم؛ مرکز و عرض بر حسب سانتی‌متر
class PngItem {
  PngItem({
    required this.id,
    required this.canvas,
    required this.b64,
    this.x = 0,
    this.y = 0,
    this.widthCm = 5,
    this.rotationDeg = 0,
    this.flipH = false,
    this.flipV = false,
    this.whiteBg = false,
  });
  final String id;
  final String canvas;
  final String b64;
  double x, y, widthCm;
  int rotationDeg;
  bool flipH, flipV;

  /// زمینهٔ سفید: بیرون‌زدگی ۴ میلی‌متری دور نقش پر و یکدست می‌شود (برای فایل‌های بدون زمینهٔ سفید)
  bool whiteBg;

  String get layer => 'png:$id';

  /// کپی با شناسهٔ تازه (برای آینه: اصل می‌ماند و یک نسخهٔ قرینه ساخته می‌شود)
  PngItem copyWithId(String newId) => PngItem(
      id: newId, canvas: canvas, b64: b64, x: x, y: y, widthCm: widthCm, rotationDeg: rotationDeg, flipH: flipH, flipV: flipV, whiteBg: whiteBg);

  Map<String, dynamic> toJson() => {
        'id': id,
        'canvas': canvas,
        'b64': b64,
        'x': x,
        'y': y,
        'w': widthCm,
        'rot': rotationDeg,
        'fh': flipH,
        'fv': flipV,
        if (whiteBg) 'wb': true,
      };

  static PngItem? fromJson(Object? j) {
    if (j is! Map || j['id'] == null || j['b64'] is! String) return null;
    double n(Object? v, double d) => v is num ? v.toDouble() : d;
    return PngItem(
      id: '${j['id']}',
      canvas: '${j['canvas'] ?? ''}',
      b64: j['b64'] as String,
      x: n(j['x'], 0),
      y: n(j['y'], 0),
      widthCm: n(j['w'], 5).clamp(0.5, 500).toDouble(),
      rotationDeg: (n(j['rot'], 0).round() % 360 + 360) % 360,
      flipH: j['fh'] == true,
      flipV: j['fv'] == true,
      whiteBg: j['wb'] == true,
    );
  }
}

class GarmentDesign {
  GarmentDesign({required this.garmentId});

  final String garmentId;
  String status = DesignStatus.draft;
  String approvedAt = '';
  List<String> exportedFiles = [];
  DesignStage stage = DesignStage.sizes;

  SizesStage sizes = SizesStage();
  TappeStage tappe = TappeStage();

  String modelId = '';
  String modelCode = '';
  String modelName = '';

  /// کدهای متغیر واردشده در مرحلهٔ مدل (به ترتیب جایگاه‌های متغیر)
  List<String> variableCodes = [];

  /// کجکول: اگر تیک خورده باشد، کد کجکول مدل پشت هر طناب (با فاصلهٔ صفر) در همهٔ مراحل می‌آید
  bool kajkol = false;
  String kajkolCode = '';

  StackSection sleeve = StackSection();
  StackSection pants = StackSection();
  StackSection tak = StackSection();
  JigConfig jig = JigConfig();
  BodyTrim frontTrim = BodyTrim();
  BodyTrim backTrim = BodyTrim();
  JanTakConfig backJanTak = JanTakConfig();
  VolConfig backVol = VolConfig();
  double backCollarDepthCm = 2;

  /// عرض و عمق مؤثر یقهٔ پشت (از مرحلهٔ ۱؛ اگر وارد نشده باشد مقدار قدیمی)
  double get backCollarWidthEff => sizes.backCollarWidthCm > 0 ? sizes.backCollarWidthCm : sizes.collarWidthCm;
  double get backCollarDepthEff => sizes.backCollarLengthCm > 0 ? sizes.backCollarLengthCm : backCollarDepthCm;

  /// ابزارهای کنار یقهٔ پشت (معمولاً از ابزارهای کنار تویی جلو گرفته می‌شود)
  List<DecorationRow> backCollarRows = [];
  PendolConfig pendol = PendolConfig();

  /// پاک‌کن‌های لایه‌ای و PNG‌های واردشده؛ هرکدام با عنوان بوم کلید می‌خورند
  List<EraseStroke> erasures = [];
  List<PngItem> pngs = [];

  String scarfNote = '';
  int scarfExtraFee = 0;

  /// تعداد گل روسری (برای چاپ فاکتور)
  int scarfFlowerCount = 0;

  /// عرض کاغذ رول برای خروجی چاپ (سانتی‌متر)
  double paperWidthCm = 0;

  /// توضیحات بخش‌ها برای چاپ دستی (کلید = نام مرحله)
  Map<String, String> notes = {};

  int get extrasTotal =>
      (tappe.janTak ? tappe.janTakFee : 0) + (tappe.vol ? tappe.volFee + tappe.volExtraFee : 0) + scarfExtraFee;

  String encode() => jsonEncode({
        'garmentId': garmentId,
        'version': 3,
        'status': status,
        'approvedAt': approvedAt,
        'exportedFiles': exportedFiles,
        'stage': stage.name,
        'sizes': sizes.toJson(),
        'tappe': tappe.toJson(),
        'modelId': modelId,
        'modelCode': modelCode,
        'modelName': modelName,
        'variableCodes': variableCodes,
        'kajkol': kajkol,
        'kajkolCode': kajkolCode,
        'sleeve': sleeve.toJson(),
        'pants': pants.toJson(),
        'tak': tak.toJson(),
        'jig': jig.toJson(),
        'frontTrim': frontTrim.toJson(),
        'backTrim': backTrim.toJson(),
        'backJanTak': backJanTak.toJson(),
        'backVol': backVol.toJson(),
        'backCollarDepthCm': backCollarDepthCm,
        'backCollarRows': backCollarRows.map((e) => e.toJson()).toList(),
        'pendol': pendol.toJson(),
        'erasures': erasures.map((e) => e.toJson()).toList(),
        'pngs': pngs.map((e) => e.toJson()).toList(),
        'scarfNote': scarfNote,
        'scarfExtraFee': scarfExtraFee,
        'scarfFlowerCount': scarfFlowerCount,
        'paperWidthCm': paperWidthCm,
        'notes': notes,
      });

  static GarmentDesign decode(String garmentId, String? json) {
    final d = GarmentDesign(garmentId: garmentId);
    if (json == null || json.isEmpty) return d;
    Map<String, dynamic> j;
    try {
      j = jsonDecode(json) as Map<String, dynamic>;
    } catch (_) {
      return d;
    }
    d.status = ss(j['status']).isEmpty ? DesignStatus.draft : ss(j['status']);
    d.approvedAt = ss(j['approvedAt']);
    d.exportedFiles = ll(j['exportedFiles']).map((e) => '$e').toList();
    if (ii(j['version']) < 3) return d; // طرح نسخهٔ قدیمی بوم آزاد: از نو طراحی می‌شود
    d.stage = DesignStage.values.firstWhere((e) => e.name == ss(j['stage']), orElse: () => DesignStage.sizes);
    d.sizes = SizesStage.fromJson(mm(j['sizes']));
    d.tappe = TappeStage.fromJson(mm(j['tappe']));
    d.modelId = ss(j['modelId']);
    d.modelCode = ss(j['modelCode']);
    d.modelName = ss(j['modelName']);
    d.variableCodes = ll(j['variableCodes']).map((e) => '$e').toList();
    d.kajkol = bb(j['kajkol']);
    d.kajkolCode = ss(j['kajkolCode']);
    d.sleeve = StackSection.fromJson(mm(j['sleeve']));
    d.pants = StackSection.fromJson(mm(j['pants']));
    d.tak = StackSection.fromJson(mm(j['tak']));
    d.jig = JigConfig.fromJson(mm(j['jig']));
    d.frontTrim = BodyTrim.fromJson(mm(j['frontTrim']));
    d.backTrim = BodyTrim.fromJson(mm(j['backTrim']));
    d.backJanTak = JanTakConfig.fromJson(mm(j['backJanTak']));
    d.backVol = VolConfig.fromJson(mm(j['backVol']));
    d.backCollarDepthCm = dd(j['backCollarDepthCm'], 2);
    d.backCollarRows = DecorationRow.listFrom(j['backCollarRows']);
    d.pendol = PendolConfig.fromJson(mm(j['pendol']));
    d.erasures = ll(j['erasures']).map(EraseStroke.fromJson).whereType<EraseStroke>().toList();
    d.pngs = ll(j['pngs']).map(PngItem.fromJson).whereType<PngItem>().toList();
    d.scarfNote = ss(j['scarfNote']);
    d.scarfExtraFee = ii(j['scarfExtraFee']);
    d.scarfFlowerCount = ii(j['scarfFlowerCount']);
    d.paperWidthCm = dd(j['paperWidthCm']);
    d.notes = mm(j['notes']).map((k, v) => MapEntry(k, '$v'));
    return d;
  }
}
