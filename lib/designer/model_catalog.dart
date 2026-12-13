// تعریف مدل‌های طراحی، کاتالوگ ابزارهای ثابت و تنظیمات طراحی
// (در برنامهٔ قبلی این‌ها از پنل مرکزی می‌آمد؛ اینجا محلی تعریف می‌شوند)
import 'dart:convert';

import '../data/database.dart';
import 'design_models.dart';
import 'size_rules.dart';

/// دسته‌های مدل (GarmentModelCategory)
enum DesignCategory {
  dastDooj('dastDooj', 'دست دوج'),
  pelivari('pelivari', 'پلیواری'),
  doubleZeh('doubleZeh', 'دو زه'),
  tanabi('tanabi', 'طنابی'),
  jalari('jalari', 'جالاری'),
  damanDooj('damanDooj', 'دامن دوج');

  const DesignCategory(this.key, this.label);
  final String key;
  final String label;
  static DesignCategory fromKey(String k) => values.firstWhere((e) => e.key == k, orElse: () => DesignCategory.dastDooj);

  /// نوع ابزار ثابتی که طبق گفتهٔ کاربر در این دسته مجاز است
  /// (مثال: دامن دوچ از زه/طناب/شیرگ/جالار، پلیواری فقط از داروک).
  List<FixedToolKind> get allowedFixedKinds => switch (this) {
        DesignCategory.damanDooj => const [FixedToolKind.zeh, FixedToolKind.tanab, FixedToolKind.shirag, FixedToolKind.jalar],
        DesignCategory.pelivari => const [FixedToolKind.darook],
        DesignCategory.tanabi => const [FixedToolKind.tanab, FixedToolKind.zeh],
        DesignCategory.jalari => const [FixedToolKind.jalar, FixedToolKind.zeh],
        DesignCategory.doubleZeh => const [FixedToolKind.zeh],
        DesignCategory.dastDooj => FixedToolKind.values,
      };

  /// تشخیص دسته از نام مدل/دسته؛ پیش‌فرض «دست دوج»
  static DesignCategory guess(String text) {
    final t = text.replaceAll(' ', '').replaceAll('\u200c', '');
    if (t.contains('پلیوار')) return pelivari;
    if (t.contains('دوزه')) return doubleZeh;
    if (t.contains('طناب')) return tanabi;
    if (t.contains('جالار')) return jalari;
    if (t.contains('دامندوج')) return damanDooj;
    return dastDooj;
  }
}

/// نوع ابزار ثابت (FixedToolKind)
enum FixedToolKind {
  shirag('شیرگ'),
  tanab('طناب'),
  kochkol('کوچکول'),
  rodok('رودک'),
  zeh('زه'),
  jalar('جالار'),
  darook('داروک'),
  cap('کپ');

  const FixedToolKind(this.label);
  final String label;
}

/// کاتالوگ کدهای ابزار ثابت (FixedToolCodeCatalog.defaults)
class FixedToolCatalog {
  FixedToolCatalog(this.codes);
  final Map<FixedToolKind, List<String>> codes;

  static FixedToolCatalog defaults() => FixedToolCatalog({
        FixedToolKind.shirag: ['210', '211', '212', '898', '903'],
        FixedToolKind.tanab: [
          '202', '203', '204', '205', '206', '207', '208', '481', '505', '509', '577', '658', '717', '782',
          '794', '900', '1316', '1500', '1772', '1836', '1898', '2113', '2262', '2413', '2654', '2669',
          '2827', '2967', '3056',
        ],
        FixedToolKind.kochkol: ['221'],
        FixedToolKind.rodok: [],
        FixedToolKind.zeh: ['0', '00'],
        FixedToolKind.jalar: ['216', '217', '218', '479', '899', '904'],
        FixedToolKind.darook: [],
        FixedToolKind.cap: [],
      });

  FixedToolKind? kindOf(String code) {
    final c = code.trim();
    if (c.isEmpty) return null;
    for (final e in codes.entries) {
      if (e.value.contains(c)) return e.key;
    }
    return null;
  }

  bool isFixed(String code) => kindOf(code) != null;

  Map<String, dynamic> toJson() => {for (final e in codes.entries) e.key.name: e.value};

  factory FixedToolCatalog.fromJson(Map<String, dynamic> j) {
    final d = FixedToolCatalog.defaults();
    if (j.isEmpty) return d;
    return FixedToolCatalog({
      for (final k in FixedToolKind.values)
        k: j.containsKey(k.name) ? ll(j[k.name]).map((e) => '$e').toList() : d.codes[k]!,
    });
  }
}

/// یک جایگاه ابزار در الگوی آستین مدل
class PresetSlot {
  PresetSlot({this.code = '', this.fixed = false, this.gapMm = 2, this.kind = AssetKind.tools, this.label = ''});
  String code;
  bool fixed;
  double gapMm;
  AssetKind kind;
  String label;

  bool get isCap => kind == AssetKind.tappe;

  Map<String, dynamic> toJson() => {'code': code, 'fixed': fixed, 'gapMm': gapMm, 'source': kind.key, 'label': label};
  factory PresetSlot.fromJson(Map<String, dynamic> j) => PresetSlot(
        code: ss(j['code']),
        fixed: bb(j['fixed']),
        gapMm: dd(j['gapMm'], 2),
        kind: AssetKind.fromKey(ss(j['source'])),
        label: ss(j['label']),
      );
}

/// تعریف طراحی یک مدل: ابزارهای ثابت و متغیر و مقادیر پیش‌فرض
class ModelPreset {
  ModelPreset({
    required this.modelId,
    this.category = DesignCategory.dastDooj,
    List<PresetSlot>? sleeveSlots,
    this.jigTahiSideCount = 2,
    this.jigEdgeCount = 3,
    this.pantsToolCount = 2,
    this.damanToolCount = 3,
    this.rekabToolCount = 1,
    this.child = false,
    this.janTakGapMm = 20,
    this.pendolTriangleHeightCm = 13,
    this.pendolFloorCm = 5,
    this.pendolKodokCount = 4,
    this.hasRodok = false,
    Map<String, String>? fixedCodes,
  })  : sleeveSlots = sleeveSlots ?? defaultSleeveSlots(),
        fixedCodes = fixedCodes ?? {};

  final String modelId;
  DesignCategory category;
  final List<PresetSlot> sleeveSlots;

  /// آیا مدل رودک دارد (ابزار متغیر بین بنوک اول و بنوک دوم)
  bool hasRodok;

  /// کد ابزارهای ثابت مدل به‌ازای نام ابزار (زه، طناب، شیرگ، ...)
  final Map<String, String> fixedCodes;

  static const rodokLabel = 'رودک';

  /// آیا این جایگاه در این مدل فعال است (رودک فقط وقتی مدل دارد)
  bool slotActive(PresetSlot s) => s.label != rodokLabel || hasRodok;

  /// نام‌های ابزار ثابت مدل به ترتیب آستین (هر نام یک‌بار)
  List<String> get fixedNames {
    final out = <String>[];
    for (final s in sleeveSlots) {
      if (s.fixed && !s.isCap && s.label.isNotEmpty && !out.contains(s.label)) out.add(s.label);
    }
    return out;
  }

  /// کد فعلی یک ابزار ثابت (پیش‌فرض: کد اولین جایگاه با آن نام)
  String fixedCodeFor(String name) {
    final c = fixedCodes[name];
    if (c != null && c.isNotEmpty) return c;
    return sleeveSlots.firstWhere((s) => s.fixed && s.label == name, orElse: () => PresetSlot()).code;
  }

  /// عنوان یک جایگاه متغیر برای ورود کد: بنوک اول / رودک / بنوک دوم
  String variableTitle(int slotIndex) {
    final s = sleeveSlots[slotIndex];
    if (s.isCap) return 'کپ';
    if (s.label.isNotEmpty) return s.label;
    final k = variableIndexes.where((i) => !sleeveSlots[i].isCap && i <= slotIndex).length;
    return 'بنوک ${const ['اول', 'دوم', 'سوم', 'چهارم'][(k - 1).clamp(0, 3)]}';
  }

  /// تعداد ابزار کنار تویی (از اول آستین)
  int jigTahiSideCount;

  /// تعداد ابزار کنار زیح (از آخر آستین بدون کپ)
  int jigEdgeCount;
  int pantsToolCount; // سقف ۵
  int damanToolCount; // سقف ۱۲
  int rekabToolCount; // سقف ۱۲
  bool child;
  double janTakGapMm;
  double pendolTriangleHeightCm;
  double pendolFloorCm;
  int pendolKodokCount; // سقف ۲۰

  double get damanFloorMm => child ? 30 : 50;

  List<int> get variableIndexes =>
      [for (var i = 0; i < sleeveSlots.length; i++) if (!sleeveSlots[i].fixed && slotActive(sleeveSlots[i])) i];

  /// ردیف‌های پیش‌فرض آستین برنامهٔ قبلی
  static List<PresetSlot> defaultSleeveSlots() => [
        PresetSlot(code: '0', fixed: true, gapMm: 20, label: 'زه'),
        PresetSlot(code: '248', label: 'بنوک اول'),
        PresetSlot(code: '0', fixed: true, label: 'زه'),
        PresetSlot(code: '900', fixed: true, label: 'طناب'),
        PresetSlot(code: '211', fixed: true, label: 'شیرگ'),
        PresetSlot(code: '', label: rodokLabel),
        PresetSlot(code: '248', label: 'بنوک دوم'),
        PresetSlot(code: '211', fixed: true, label: 'شیرگ'),
        PresetSlot(code: '24', kind: AssetKind.tappe, label: 'کپ'),
      ];

  Map<String, dynamic> toJson() => {
        'modelId': modelId,
        'category': category.key,
        'sleeveSlots': sleeveSlots.map((e) => e.toJson()).toList(),
        'jigTahiSideCount': jigTahiSideCount,
        'jigEdgeCount': jigEdgeCount,
        'pantsToolCount': pantsToolCount,
        'damanToolCount': damanToolCount,
        'rekabToolCount': rekabToolCount,
        'child': child,
        'janTakGapMm': janTakGapMm,
        'pendolTriangleHeightCm': pendolTriangleHeightCm,
        'pendolFloorCm': pendolFloorCm,
        'pendolKodokCount': pendolKodokCount,
        'hasRodok': hasRodok,
        'fixedCodes': fixedCodes,
      };

  factory ModelPreset.fromJson(Map<String, dynamic> j) {
    int clampI(Object? v, int def, int max) => ii(v, def).clamp(1, max);
    final slots = ll(j['sleeveSlots']).map((e) => PresetSlot.fromJson(mm(e))).toList();
    return ModelPreset(
      modelId: ss(j['modelId']),
      category: DesignCategory.fromKey(ss(j['category'])),
      sleeveSlots: slots.isEmpty ? null : slots,
      jigTahiSideCount: ii(j['jigTahiSideCount'], 2).clamp(0, 12),
      jigEdgeCount: ii(j['jigEdgeCount'], 3).clamp(0, 12),
      pantsToolCount: clampI(j['pantsToolCount'], 2, 5),
      damanToolCount: clampI(j['damanToolCount'], 3, 12),
      rekabToolCount: clampI(j['rekabToolCount'], 1, 12),
      child: bb(j['child']),
      janTakGapMm: dd(j['janTakGapMm'], 20),
      pendolTriangleHeightCm: dd(j['pendolTriangleHeightCm'], 13),
      pendolFloorCm: dd(j['pendolFloorCm'], 5),
      pendolKodokCount: clampI(j['pendolKodokCount'], 4, 20),
      hasRodok: bb(j['hasRodok']),
      fixedCodes: mm(j['fixedCodes']).map((k, v) => MapEntry(k, '$v')),
    );
  }

  /// ساخت ردیف‌های آستین از الگو و کدهای متغیر
  List<DecorationRow> buildSleeveRows(List<String> variableCodes, {String tappeCode = ''}) {
    final rows = <DecorationRow>[];
    var v = 0;
    for (final s in sleeveSlots) {
      if (!slotActive(s)) continue;
      var code = s.code;
      if (s.fixed) {
        final f = fixedCodes[s.label];
        if (f != null && f.isNotEmpty) code = f;
      } else {
        final given = v < variableCodes.length ? variableCodes[v].trim() : '';
        v++;
        if (given.isNotEmpty) code = given;
        if (s.isCap && given.isEmpty && tappeCode.isNotEmpty && code.isEmpty) code = tappeCode;
      }
      rows.add(DecorationRow(code: code, kind: s.kind, gapMm: s.gapMm, fixed: s.fixed));
    }
    return rows;
  }
}

/// تنظیمات عمومی طراحی
class DesignSettings {
  DesignSettings({
    List<PartSizeRange>? ranges,
    FixedToolCatalog? catalog,
    Map<String, bool>? computerPrintTypes,
    this.janTakFee = 0,
    this.volFee = 0,
    this.scarfFee = 0,
  })  : ranges = ranges ?? PartSizeRange.defaults(),
        catalog = catalog ?? FixedToolCatalog.defaults(),
        computerPrintTypes = computerPrintTypes ?? {};

  final List<PartSizeRange> ranges;
  FixedToolCatalog catalog;

  /// شناسهٔ نوع چاپ ← آیا کامپیوتری است (طراحی کامل)
  final Map<String, bool> computerPrintTypes;
  int janTakFee;
  int volFee;
  int scarfFee;

  bool isComputer(String printTypeId, String printTypeName) =>
      computerPrintTypes[printTypeId] ?? (printTypeName.isEmpty || printTypeName.contains('کامپیوتر'));

  Map<String, dynamic> toJson() => {
        'ranges': ranges.map((e) => e.toJson()).toList(),
        'catalog': catalog.toJson(),
        'computerPrintTypes': computerPrintTypes,
        'janTakFee': janTakFee,
        'volFee': volFee,
        'scarfFee': scarfFee,
      };

  factory DesignSettings.fromJson(Map<String, dynamic> j) {
    final ranges = ll(j['ranges']).map((e) => PartSizeRange.fromJson(mm(e))).toList();
    return DesignSettings(
      ranges: ranges.isEmpty ? null : ranges,
      catalog: FixedToolCatalog.fromJson(mm(j['catalog'])),
      computerPrintTypes: mm(j['computerPrintTypes']).map((k, v) => MapEntry(k, bb(v))),
      janTakFee: ii(j['janTakFee']),
      volFee: ii(j['volFee']),
      scarfFee: ii(j['scarfFee']),
    );
  }
}

/// ذخیرهٔ تنظیمات و تعریف مدل‌ها در جدول design_kv
class DesignStore {
  DesignStore(this.db);
  final LocalDatabase db;

  static const _settingsKey = 'settings';
  static String _presetKey(String modelId) => 'preset:$modelId';

  Future<DesignSettings> settings() async {
    final s = await db.designKv(_settingsKey);
    if (s == null) return DesignSettings();
    try {
      return DesignSettings.fromJson(jsonDecode(s) as Map<String, dynamic>);
    } catch (_) {
      return DesignSettings();
    }
  }

  Future<void> saveSettings(DesignSettings s) => db.saveDesignKv(_settingsKey, jsonEncode(s.toJson()));

  /// تعریف مدل؛ اگر نبود از روی دسته ساخته می‌شود
  Future<ModelPreset> preset(String modelId, {String hint = ''}) async {
    final s = await db.designKv(_presetKey(modelId));
    if (s != null) {
      try {
        return ModelPreset.fromJson(jsonDecode(s) as Map<String, dynamic>);
      } catch (_) {}
    }
    return ModelPreset(modelId: modelId, category: DesignCategory.guess(hint));
  }

  Future<bool> hasPreset(String modelId) async => await db.designKv(_presetKey(modelId)) != null;

  Future<void> savePreset(ModelPreset p) => db.saveDesignKv(_presetKey(p.modelId), jsonEncode(p.toJson()));
}
