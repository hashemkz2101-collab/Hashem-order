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
  kochkol('کجکول'),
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

/// نام فارسی شمارهٔ ترتیبی برای عنوان بنوک‌ها
const _ordinals = ['اول', 'دوم', 'سوم', 'چهارم', 'پنجم', 'ششم'];

/// یک ابزار ثابت مدل (مثلاً شیرگ با کد ۲۱۱)؛ در آستین می‌تواند چند بار تکرار شود
class FixedToolDef {
  FixedToolDef({this.name = '', this.code = ''});
  String name;
  String code;

  Map<String, dynamic> toJson() => {'name': name, 'code': code};
  factory FixedToolDef.fromJson(Map<String, dynamic> j) => FixedToolDef(name: ss(j['name']), code: ss(j['code']));
}

/// یک جایگاه ابزار در الگوی آستین مدل.
/// [ref] می‌گوید این جایگاه کدام ورودی مدل را استفاده می‌کند:
/// F1..Fn ابزار ثابت، B1..Bn بنوک، R رودک، CAP کپ.
class PresetSlot {
  PresetSlot({this.ref = 'B1', this.code = '', this.gapMm = 2});
  String ref;

  /// کد پیش‌فرض (فقط برای ورودی‌های متغیر)
  String code;
  double gapMm;

  bool get fixed => ref.startsWith('F');
  bool get isCap => ref == ModelPreset.capRef;
  AssetKind get kind => isCap ? AssetKind.tappe : AssetKind.tools;

  Map<String, dynamic> toJson() => {'ref': ref, 'code': code, 'gapMm': gapMm};
  factory PresetSlot.fromJson(Map<String, dynamic> j) =>
      PresetSlot(ref: ss(j['ref']), code: ss(j['code']), gapMm: dd(j['gapMm'], 2));
}

/// یکی از سه مدل جیب (انتهای پندول: کودوک، گل، کودوک دمنی) در تعریف مدل:
/// روشن/خاموش، ترتیب ابزارهای مربع جیب و ابزار/تپهٔ کودوک
class PendolStyle {
  PendolStyle({this.enabled = true, List<PresetSlot>? slots, this.kodokToolRef = '', this.kodokCode = ''})
      : slots = slots ?? ModelPreset.defaultPendolSlots();

  bool enabled;
  final List<PresetSlot> slots;
  String kodokToolRef;
  String kodokCode;

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'slots': slots.map((e) => e.toJson()).toList(),
        'kodokToolRef': kodokToolRef,
        'kodokCode': kodokCode,
      };

  factory PendolStyle.fromJson(Map<String, dynamic> j) => PendolStyle(
        enabled: bb(j['enabled'], true),
        slots: j.containsKey('slots') ? ll(j['slots']).map((e) => PresetSlot.fromJson(mm(e))).toList() : null,
        kodokToolRef: ss(j['kodokToolRef']),
        kodokCode: ss(j['kodokCode']),
      );
}

/// تعریف طراحی یک مدل: تعداد و ترتیب ابزارهای ثابت، بنوک‌ها، رودک و کپ
class ModelPreset {
  ModelPreset({
    required this.modelId,
    this.category = DesignCategory.dastDooj,
    List<PresetSlot>? sleeveSlots,
    List<FixedToolDef>? fixedDefs,
    List<PresetSlot>? pendolSlots,
    String pendolKodokToolRef = '',
    String pendolKodokCode = '',
    this.bonookCount = 2,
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
    this.kajkolCode = '221',
  })  : fixedDefs = fixedDefs ?? defaultFixedDefs(),
        sleeveSlots = sleeveSlots ?? defaultSleeveSlots(),
        pendolStyles = {
          PendolEnding.kodok: PendolStyle(slots: pendolSlots, kodokToolRef: pendolKodokToolRef, kodokCode: pendolKodokCode),
          PendolEnding.flower: PendolStyle(enabled: false),
          PendolEnding.kodokSkirt: PendolStyle(enabled: false),
        };

  final String modelId;
  DesignCategory category;
  final List<PresetSlot> sleeveSlots;

  /// ابزارهای ثابت مدل (به تعداد تعریف‌شده؛ هر کدام یک ورودی در مرحلهٔ مدل)
  final List<FixedToolDef> fixedDefs;

  /// سه مدل جیب (انتهای پندول). برای هر کدام روشن/خاموش و ترتیب ابزارهای مربع جیب (از لبه به داخل):
  /// هر جایگاه یکی از ابزارهای مدل را برمی‌دارد؛ کد و فاصله از جایگاه هم‌نام در آستین می‌آید.
  final Map<PendolEnding, PendolStyle> pendolStyles;

  PendolStyle styleOf(PendolEnding e) => pendolStyles[e]!;

  /// مدل جیب «کودوک» (سازگار با طرح‌های قدیمی)
  List<PresetSlot> get pendolSlots => styleOf(PendolEnding.kodok).slots;
  String get pendolKodokToolRef => styleOf(PendolEnding.kodok).kodokToolRef;
  set pendolKodokToolRef(String v) => styleOf(PendolEnding.kodok).kodokToolRef = v;
  String get pendolKodokCode => styleOf(PendolEnding.kodok).kodokCode;
  set pendolKodokCode(String v) => styleOf(PendolEnding.kodok).kodokCode = v;

  /// تعداد بنوک‌های مدل (هر کدام یک ورودی)
  int bonookCount;

  /// آیا مدل رودک دارد (ابزار متغیر بین بنوک‌ها)
  bool hasRodok;

  /// کد کجکول مدل؛ با تیک کجکول در مرحلهٔ مدل پشت هر طناب می‌آید
  String kajkolCode;

  static const capRef = 'CAP';

  /// مقدار ویژهٔ «ابزار ساخت کودوک»: بدون کودوک (نه کودوک و نه خط جداکننده)
  static const noKodokRef = 'NONE';
  static const rodokRef = 'R';
  static String fixedRef(int i) => 'F${i + 1}';
  static String bonookRef(int i) => 'B${i + 1}';

  static int _num(String ref) => int.tryParse(ref.substring(1)) ?? 0;

  /// آیا این ارجاع در مدل فعلی معتبر است
  bool refValid(String ref) {
    if (ref == capRef) return true;
    if (ref == rodokRef) return hasRodok;
    if (ref.length < 2) return false;
    final n = _num(ref);
    if (ref.startsWith('F')) return n >= 1 && n <= fixedDefs.length;
    if (ref.startsWith('B')) return n >= 1 && n <= bonookCount;
    return false;
  }

  bool slotActive(PresetSlot s) => refValid(s.ref);

  FixedToolDef? fixedDefOf(String ref) =>
      ref.startsWith('F') && refValid(ref) ? fixedDefs[_num(ref) - 1] : null;

  /// عنوان یک ارجاع: «شیرگ (۲)»، «بنوک اول»، «رودک»، «کپ»
  String refTitle(String ref) {
    if (ref == capRef) return 'کپ';
    if (ref == rodokRef) return 'رودک';
    final n = _num(ref);
    if (ref.startsWith('F')) {
      final d = n >= 1 && n <= fixedDefs.length ? fixedDefs[n - 1] : null;
      return d == null || d.name.isEmpty ? 'ابزار ثابت $n' : '${d.name} (ثابت $n)';
    }
    if (ref.startsWith('B')) return 'بنوک ${_ordinals[(n - 1).clamp(0, _ordinals.length - 1)]}';
    return ref;
  }

  /// همهٔ ارجاع‌های معتبر برای انتخاب در جایگاه‌ها
  List<String> get allRefs => [
        for (var i = 0; i < fixedDefs.length; i++) fixedRef(i),
        for (var i = 0; i < bonookCount; i++) bonookRef(i),
        if (hasRodok) rodokRef,
        capRef,
      ];

  /// ورودی‌های متغیر مدل به ترتیب اولین استفاده در آستین (بنوک‌ها، رودک، کپ)
  List<String> get variableRefs {
    final out = <String>[];
    for (final s in sleeveSlots) {
      if (!s.fixed && slotActive(s) && !out.contains(s.ref)) out.add(s.ref);
    }
    return out;
  }

  /// هماهنگ‌کردن جایگاه‌ها با تعدادها: جایگاه‌های نامعتبر حذف می‌شوند،
  /// ورودی‌های جدید که جایگاه ندارند پیش از کپ اضافه می‌شوند و کپ همیشه هست.
  void syncSlots() {
    sleeveSlots.removeWhere((s) => s.ref != rodokRef && !refValid(s.ref));
    final used = sleeveSlots.map((s) => s.ref).toSet();
    final missing = [
      for (final r in allRefs)
        if (r != capRef && !used.contains(r)) r,
    ];
    final capAt = sleeveSlots.indexWhere((s) => s.isCap);
    final at = capAt < 0 ? sleeveSlots.length : capAt;
    sleeveSlots.insertAll(at, [for (final r in missing) PresetSlot(ref: r, gapMm: 2)]);
    if (!sleeveSlots.any((s) => s.isCap)) sleeveSlots.add(PresetSlot(ref: capRef));
    for (final st in pendolStyles.values) {
      st.slots.removeWhere((s) => !refValid(s.ref));
      if (st.kodokToolRef.isNotEmpty && st.kodokToolRef != ModelPreset.noKodokRef && !refValid(st.kodokToolRef)) st.kodokToolRef = '';
    }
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

  /// الگوی پیش‌فرض: سه ابزار ثابت (زه، طناب، شیرگ) و دو بنوک
  static List<FixedToolDef> defaultFixedDefs() => [
        FixedToolDef(name: 'زه', code: '0'),
        FixedToolDef(name: 'طناب', code: '900'),
        FixedToolDef(name: 'شیرگ', code: '211'),
      ];

  /// پیش‌فرض ابزارهای مربع جیب: زه، طناب، شیرگ و بنوک دوم
  static List<PresetSlot> defaultPendolSlots() => [
        PresetSlot(ref: 'F1'),
        PresetSlot(ref: 'F2'),
        PresetSlot(ref: 'F3'),
        PresetSlot(ref: 'B2'),
      ];

  static List<PresetSlot> defaultSleeveSlots() => [
        PresetSlot(ref: 'F1', gapMm: 20),
        PresetSlot(ref: 'B1', code: '248'),
        PresetSlot(ref: 'F1'),
        PresetSlot(ref: 'F2'),
        PresetSlot(ref: 'F3'),
        PresetSlot(ref: rodokRef),
        PresetSlot(ref: 'B2', code: '248'),
        PresetSlot(ref: 'F3'),
        PresetSlot(ref: capRef, code: '24'),
      ];

  Map<String, dynamic> toJson() => {
        'modelId': modelId,
        'category': category.key,
        'sleeveSlots': sleeveSlots.map((e) => e.toJson()).toList(),
        'fixedDefs': fixedDefs.map((e) => e.toJson()).toList(),
        'pendolSlots': pendolSlots.map((e) => e.toJson()).toList(),
        'pendolKodokToolRef': pendolKodokToolRef,
        'pendolKodokCode': pendolKodokCode,
        'pendolStyles': {for (final e in pendolStyles.entries) e.key.key: e.value.toJson()},
        'bonookCount': bonookCount,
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
        'kajkolCode': kajkolCode,
      };

  factory ModelPreset.fromJson(Map<String, dynamic> j) {
    int clampI(Object? v, int def, int max) => ii(v, def).clamp(1, max);
    final rawSlots = ll(j['sleeveSlots']).map((e) => mm(e)).toList();
    List<FixedToolDef>? defs;
    List<PresetSlot>? slots;
    var bonooks = ii(j['bonookCount'], 2).clamp(1, 6);
    if (j.containsKey('fixedDefs')) {
      defs = ll(j['fixedDefs']).map((e) => FixedToolDef.fromJson(mm(e))).toList();
      slots = rawSlots.map(PresetSlot.fromJson).toList();
    } else if (rawSlots.isNotEmpty) {
      // قالب قدیمی: ابزارهای ثابت با نام، متغیرها با ترتیب
      defs = [];
      slots = [];
      final fixedCodes = mm(j['fixedCodes']);
      var b = 0;
      for (final s in rawSlots) {
        final label = ss(s['label']);
        final isCap = ss(s['source']) == AssetKind.tappe.key;
        if (isCap) {
          slots.add(PresetSlot(ref: capRef, code: ss(s['code']), gapMm: dd(s['gapMm'], 2)));
        } else if (bb(s['fixed'])) {
          var idx = defs.indexWhere((d) => d.name == label);
          if (idx < 0) {
            final fc = fixedCodes[label];
            defs.add(FixedToolDef(name: label, code: fc != null && '$fc'.isNotEmpty ? '$fc' : ss(s['code'])));
            idx = defs.length - 1;
          }
          slots.add(PresetSlot(ref: fixedRef(idx), gapMm: dd(s['gapMm'], 2)));
        } else if (label == rodokLabel) {
          slots.add(PresetSlot(ref: rodokRef, code: ss(s['code']), gapMm: dd(s['gapMm'], 2)));
        } else {
          slots.add(PresetSlot(ref: bonookRef(b++), code: ss(s['code']), gapMm: dd(s['gapMm'], 2)));
        }
      }
      bonooks = b == 0 ? 1 : b.clamp(1, 6);
    }
    final p = ModelPreset(
      modelId: ss(j['modelId']),
      category: DesignCategory.fromKey(ss(j['category'])),
      sleeveSlots: slots == null || slots.isEmpty ? null : slots,
      fixedDefs: defs,
      pendolSlots: j.containsKey('pendolSlots') ? ll(j['pendolSlots']).map((e) => PresetSlot.fromJson(mm(e))).toList() : null,
      pendolKodokToolRef: ss(j['pendolKodokToolRef']),
      pendolKodokCode: ss(j['pendolKodokCode']),
      bonookCount: bonooks,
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
      kajkolCode: j.containsKey('kajkolCode') ? ss(j['kajkolCode']) : '221',
    );
    final styles = mm(j['pendolStyles']);
    for (final e in PendolEnding.values) {
      if (styles[e.key] != null) p.pendolStyles[e] = PendolStyle.fromJson(mm(styles[e.key]));
    }
    p.syncSlots();
    return p;
  }

  static const rodokLabel = 'رودک';

  /// ساخت ردیف‌های آستین از الگو و کدهای متغیر (به ترتیب [variableRefs])
  List<DecorationRow> buildSleeveRows(List<String> variableCodes, {String tappeCode = ''}) {
    final refs = variableRefs;
    final rows = <DecorationRow>[];
    for (final s in sleeveSlots) {
      if (!slotActive(s)) continue;
      var code = s.code;
      if (s.fixed) {
        final def = fixedDefOf(s.ref);
        if (def != null && def.code.isNotEmpty) code = def.code;
      } else {
        final k = refs.indexOf(s.ref);
        final given = k >= 0 && k < variableCodes.length ? variableCodes[k].trim() : '';
        if (given.isNotEmpty) code = given;
        if (s.isCap && given.isEmpty && tappeCode.isNotEmpty) code = tappeCode;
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
