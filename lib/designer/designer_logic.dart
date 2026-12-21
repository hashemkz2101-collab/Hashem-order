// منطق بین مراحل: اندازه‌های خودکار، ساخت آستین از مدل، انتقال ابزارها بین بخش‌ها
import 'design_models.dart';
import 'model_catalog.dart';
import 'size_rules.dart';

class DesignerLogic {
  /// کاتالوگ ابزارهای ثابت (برای تشخیص طناب)؛ صفحهٔ طراحی پس از خواندن تنظیمات مقدار می‌دهد
  static FixedToolCatalog catalog = FixedToolCatalog.defaults();

  /// کد کپ خودکار: کد تپه به‌علاوهٔ «k» (مثلاً ۱۲۰ ← ۱۲۰k)
  static String capCodeFor(String tappeCode) => tappeCode.trim().isEmpty ? '' : '${tappeCode.trim()}k';

  /// با تغییر کد تپه، کپ‌هایی که هنوز کد خودکار دارند (یا خالی‌اند) در همهٔ بخش‌ها به‌روز می‌شوند؛
  /// کپی که کاربر خودش تغییر داده دست نمی‌خورد.
  static void onTappeCodeChanged(GarmentDesign d, String oldTappeCode) {
    final oldAuto = capCodeFor(oldTappeCode);
    final fresh = capCodeFor(d.tappe.code);
    bool follows(String c) => c.isEmpty || c == oldAuto || c == oldTappeCode || c == '24';
    // مفهوم کپ فقط در آستین، شلوار، تک و دامن است؛ در بقیهٔ بخش‌ها ردیفِ پوشهٔ تپه یک ابزار معمولی است
    for (final rows in [d.sleeve.rows, d.pants.rows, d.tak.rows, d.frontTrim.daman, d.backTrim.daman]) {
      for (final r in rows) {
        if (r.isCap && follows(r.code)) r.code = fresh;
      }
    }
    for (final t in [d.frontTrim, d.backTrim]) {
      if (follows(t.rekab.capCode)) t.rekab.capCode = fresh;
    }
  }

  static bool _isTanab(DecorationRow r) =>
      !r.kajkol && r.kind == AssetKind.tools && catalog.kindOf(r.code) == FixedToolKind.tanab;

  static void _syncKajkolList(List<DecorationRow> rows, String code, {bool before = false}) {
    rows.removeWhere((r) => r.kajkol);
    if (code.isEmpty) return;
    for (var i = rows.length - 1; i >= 0; i--) {
      if (!_isTanab(rows[i])) continue;
      rows.insert(before ? i : i + 1, DecorationRow(code: code, gapMm: 0, fixed: true, kajkol: true));
    }
  }

  static List<List<DecorationRow>> _frontLists(GarmentDesign d) => [
        d.sleeve.rows,
        d.pants.rows,
        d.tak.rows,
        d.jig.tahiSideRows,
        d.frontTrim.daman,
        d.frontTrim.rekab.rows,
        d.backTrim.daman,
        d.backTrim.rekab.rows,
        d.pendol.rows,
        d.backCollarRows,
      ];

  /// همهٔ فهرست‌های ردیف ابزار طرح
  static List<List<DecorationRow>> allRowLists(GarmentDesign d) => [..._frontLists(d), d.jig.edgeRows];

  /// ردیفی با این شناسه (در هر بخش)؛ اگر نبود null
  static DecorationRow? rowById(GarmentDesign d, String id) {
    for (final l in allRowLists(d)) {
      for (final r in l) {
        if (r.id == id) return r;
      }
    }
    return null;
  }

  /// حذف ردیف با شناسه؛ true اگر حذف شد
  static bool removeRowById(GarmentDesign d, String id) {
    for (final l in allRowLists(d)) {
      final i = l.indexWhere((r) => r.id == id);
      if (i >= 0) {
        l.removeAt(i);
        return true;
      }
    }
    return false;
  }

  /// کجکول را در همهٔ بخش‌ها پشت هر طناب می‌گذارد (یا اگر خاموش است برمی‌دارد)
  static void syncKajkol(GarmentDesign d) {
    final code = d.kajkol ? d.kajkolCode.trim() : '';
    for (final rows in _frontLists(d)) {
      _syncKajkolList(rows, code);
    }
    // ابزارهای کنار زیح وارونهٔ آستین‌اند؛ برای حفظ ترتیب هندسی کجکول پیش از طناب می‌آید
    _syncKajkolList(d.jig.edgeRows, code, before: true);
  }

  /// مرحلهٔ ۱: اندازه‌های خودکار و ابعاد بوم آستین/شلوار/تک از رنج
  static void applySizes(GarmentDesign d, DesignSettings settings) {
    SizeRules.applyAutomatic(d.sizes, settings.ranges);
    if (!d.sizes.hasBody) return;
    final r = SizeRules.rangeFor(settings.ranges, d.sizes.bodyLengthCm);
    d.sleeve
      ..widthCm = r.sleeveWidthCm
      ..heightCm = r.sleeveLengthCm;
    d.pants
      ..widthCm = r.pantsWidthCm
      ..heightCm = r.pantsLengthCm;
    d.tak
      ..widthCm = r.takWidthCm
      ..heightCm = r.takLengthCm;
  }

  /// مرحلهٔ ۲: تیک جان‌تک/ول در تپه، بخش مربوط را در آستین (و بقیه) فعال می‌کند
  static void syncTappe(GarmentDesign d, DesignSettings settings) {
    final t = d.tappe;
    d.sleeve.janTak.enabled = t.janTak;
    if (t.janTak && t.janTakCode.isNotEmpty) d.sleeve.janTak.code = t.janTakCode;
    d.sleeve.vol.enabled = t.vol;
    if (t.vol && t.volCode.isNotEmpty && d.sleeve.vol.rows.isNotEmpty && d.sleeve.vol.rows.first.code.isEmpty) {
      d.sleeve.vol.rows.first.code = t.volCode;
    }
    if (t.janTak && t.janTakFee == 0) t.janTakFee = settings.janTakFee;
    if (t.vol && t.volFee == 0) t.volFee = settings.volFee;
    for (final s in [d.pants]) {
      s.janTak.enabled = t.janTak && s.janTak.enabled;
      s.vol.enabled = t.vol && s.vol.enabled;
    }
    d.backJanTak.enabled = t.janTak && d.backJanTak.enabled;
    d.backVol.enabled = t.vol && d.backVol.enabled;
    takFromSleeve(d);
  }

  /// مرحلهٔ ۳: ساخت آستین از ابزارهای ثابت مدل و کدهای متغیر
  static void applyModel(GarmentDesign d, ModelPreset p) {
    final varCount = p.variableRefs.length;
    if (d.variableCodes.length < varCount) {
      d.variableCodes = [...d.variableCodes, ...List.filled(varCount - d.variableCodes.length, '')];
    }
    d.kajkolCode = p.kajkolCode;
    final old = d.sleeve.rows.where((r) => !r.kajkol).toList();
    final rows = p.buildSleeveRows(d.variableCodes, tappeCode: capCodeFor(d.tappe.code));
    // فاصله‌هایی که کاربر قبلاً در آستین تغییر داده حفظ شود
    if (old.length == rows.length) {
      for (var i = 0; i < rows.length; i++) {
        rows[i].gapMm = old[i].gapMm;
        // پوشهٔ منبعی که کاربر دستی عوض کرده با ساخت دوبارهٔ ردیف‌ها از مدل برنمی‌گردد
        if (old[i].kindLocked) {
          rows[i].kind = old[i].kind;
          rows[i].kindLocked = true;
        }
      }
    }
    d.sleeve.rows
      ..clear()
      ..addAll(rows);
    d.sleeve.janTak.horizontalGapMm = d.sleeve.janTak.horizontalGapMm == 20 ? p.janTakGapMm : d.sleeve.janTak.horizontalGapMm;
    // مقادیر پیش‌فرض بقیهٔ بخش‌ها (فقط اگر خالی باشند)
    final cap = capCodeFor(d.tappe.code);
    if (d.frontTrim.daman.isEmpty) {
      d.frontTrim.daman.addAll([
        DecorationRow(code: '0', fixed: true, gapMm: 0),
        DecorationRow(code: '900', fixed: true, gapMm: 1),
        DecorationRow(code: cap.isEmpty ? '24' : cap, kind: AssetKind.tappe, gapMm: 1),
      ].take(p.damanToolCount < 3 ? p.damanToolCount : 3));
      d.frontTrim.damanFloorMm = p.damanFloorMm;
    }
    if (d.frontTrim.rekab.capCode.isEmpty) d.frontTrim.rekab.capCode = cap;
    if (d.frontTrim.rekab.rows.isEmpty) {
      d.frontTrim.rekab.rows.add(DecorationRow(code: '0', fixed: true, gapMm: 1));
    }
    if (d.pendol.rows.isEmpty) {
      d.pendol
        ..triangleHeightCm = p.pendolTriangleHeightCm
        ..floorCm = p.pendolFloorCm
        ..kodokCount = p.pendolKodokCount
        ..auto = true;
      pendolFromModel(d, p, kodokDefaults: true);
    } else if (d.pendol.auto) {
      pendolFromModel(d, p);
    }
    jigFromSleeve(d, p);
    syncKajkol(d);
  }

  /// ابزارهای مربع جیب از ترتیبی که در تعریف مدل ثبت شده: کد از ابزارهای مدل و فاصلهٔ هر ابزار
  /// از فاصلهٔ همان ابزار در آستین (اولین ابزار جیب فاصله ندارد).
  static void pendolFromModel(GarmentDesign d, ModelPreset p, {bool kodokDefaults = false, PendolEnding? ending}) {
    final style = p.styleOf(ending ?? d.pendol.ending);
    final active = [for (final s in p.sleeveSlots) if (p.slotActive(s)) s];
    final fresh = p.buildSleeveRows(d.variableCodes, tappeCode: capCodeFor(d.tappe.code));
    final sleeve = d.sleeve.rows.where((r) => !r.kajkol).toList();
    final matched = sleeve.length == active.length;
    int idxOf(String ref) => active.indexWhere((s) => s.ref == ref);

    final old = d.pendol.rows.where((r) => !r.kajkol).toList();
    final rows = <DecorationRow>[];
    for (final s in style.slots) {
      if (!p.slotActive(s)) continue;
      final i = idxOf(s.ref);
      var code = s.code;
      var kind = s.kind;
      var gap = 2.0;
      if (i >= 0 && i < fresh.length) {
        code = fresh[i].code;
        kind = matched && sleeve[i].kindLocked ? sleeve[i].kind : fresh[i].kind;
        gap = matched ? sleeve[i].gapMm : fresh[i].gapMm;
      } else {
        final def = p.fixedDefOf(s.ref);
        if (def != null) code = def.code;
      }
      rows.add(DecorationRow(code: code, kind: kind, gapMm: gap, fixed: s.fixed));
    }
    if (rows.isNotEmpty) rows.first.gapMm = 0;
    // شناسه‌های قبلی حفظ شود تا انتخاب و «کودوک بعد از ابزار» به هم نخورد
    if (old.length == rows.length) {
      d.pendol.rows
        ..clear()
        ..addAll([
          for (var i = 0; i < rows.length; i++)
            old[i]
              ..code = rows[i].code
              ..kind = rows[i].kind
              ..gapMm = rows[i].gapMm
              ..fixed = rows[i].fixed
              ..enabled = true
        ]);
    } else {
      d.pendol.rows
        ..clear()
        ..addAll(rows);
      d.pendol.kodokAfterId = '';
    }
    if (kodokDefaults) {
      final ref = style.kodokToolRef;
      var tool = '';
      d.pendol.noKodok = ref == ModelPreset.noKodokRef;
      if (ref.isNotEmpty && !d.pendol.noKodok) {
        final i = idxOf(ref);
        tool = i >= 0 && i < fresh.length ? fresh[i].code : (p.fixedDefOf(ref)?.code ?? '');
      }
      d.pendol.kodokToolCode = tool;
      d.pendol.kodokCode = style.kodokCode.isNotEmpty ? style.kodokCode : (d.pendol.kodokCode.isEmpty ? '221' : d.pendol.kodokCode);
    }
    syncKajkol(d);
  }

  static List<DecorationRow> _clones(Iterable<DecorationRow> rows) => rows.map((e) => e.clone()).toList();

  /// مرحلهٔ ۵: دریافت همهٔ ابزارها و تنظیمات آستین در شلوار
  static void pantsFromSleeve(GarmentDesign d) {
    d.pants.rows
      ..clear()
      ..addAll(_clones(d.sleeve.rows));
    d.pants.janTak = d.sleeve.janTak.clone();
    d.pants.vol = d.sleeve.vol.clone();
    syncKajkol(d);
  }

  /// مرحلهٔ ۶: ابزارهای کنار تویی از ابزارهای ثابت مدل، کنار زیح از آخر آستین (بدون کپ)
  static void jigFromSleeve(GarmentDesign d, ModelPreset p) {
    final tools = d.sleeve.rows.where((r) => !r.isCap && r.enabled && !r.kajkol).toList();
    final m = p.jigEdgeCount.clamp(0, tools.length);
    // ابزارهای کنار تویی از ابزارهای ثابت مدل (ثابت اول، دوم، …) ساخته می‌شود، نه از اول آستین؛
    // فاصلهٔ هر ابزار از قبلی همان فاصلهٔ این دو ابزار از هم در آستین است.
    final active = [for (final s in p.sleeveSlots) if (p.slotActive(s)) s];
    final sleeve = d.sleeve.rows.where((r) => !r.kajkol).toList();
    final fresh = p.buildSleeveRows(d.variableCodes, tappeCode: capCodeFor(d.tappe.code));
    final matched = sleeve.length == active.length;
    DecorationRow rowAt(int i) => matched ? sleeve[i] : fresh[i];
    final side = <DecorationRow>[];
    final count = p.jigTahiSideCount.clamp(0, p.fixedDefs.length);
    for (var k = 0; k < count; k++) {
      final ref = ModelPreset.fixedRef(k);
      final first = active.indexWhere((s) => s.ref == ref);
      final row = first >= 0 && first < fresh.length
          ? rowAt(first).clone()
          : DecorationRow(code: p.fixedDefs[k].code, gapMm: 2, fixed: true);
      row.fixed = true;
      if (k == 0) {
        row.gapMm = 0;
      } else {
        // جایی که این ابزار درست بعد از ابزار ثابت قبلی آمده؛ وگرنه اولین جای آن
        final prev = ModelPreset.fixedRef(k - 1);
        var at = -1;
        for (var i = 1; i < active.length; i++) {
          if (active[i].ref == ref && active[i - 1].ref == prev) {
            at = i;
            break;
          }
        }
        if (at < 0) at = first;
        if (at >= 0 && at < fresh.length) row.gapMm = rowAt(at).gapMm;
      }
      side.add(row);
    }
    d.jig.tahiSideRows
      ..clear()
      ..addAll(side);
    d.jig.edgeRows
      ..clear()
      ..addAll(_clones(tools.skip(tools.length - m).toList().reversed));
    if (d.jig.edgeRows.isNotEmpty) d.jig.edgeRows.first.gapMm = 0;
    syncKajkol(d);
  }

  /// مرحلهٔ ۸: تنظیمات رکب و دامن جلو به پشت بدن
  static void backFromFront(GarmentDesign d) {
    d.backTrim = d.frontTrim.clone();
    d.backTrim.rekab.topOffsetMm = d.frontTrim.rekab.topOffsetMm;
    syncKajkol(d);
  }

  /// ابزارهای کنار یقهٔ پشت از کنار تویی جلو گرفته می‌شود
  static void backCollarFromFrontJig(GarmentDesign d) {
    d.backCollarRows
      ..clear()
      ..addAll(_clones(d.jig.tahiSideRows));
    syncKajkol(d);
  }

  /// مرحلهٔ ۱۰: ابزارهای تک مثل دامن جلو
  static void takFromFrontDaman(GarmentDesign d) {
    d.tak.rows
      ..clear()
      ..addAll(_clones(d.frontTrim.daman));
    if (d.tak.rows.isNotEmpty) d.tak.rows.first.gapMm = d.frontTrim.damanFloorMm;
    syncKajkol(d);
  }

  /// ول و جان‌تک تک همیشه از تنظیمات آستین گرفته می‌شود
  static void takFromSleeve(GarmentDesign d) {
    d.tak.janTak = d.sleeve.janTak.clone();
    d.tak.vol = d.sleeve.vol.clone();
  }

  /// مراحلی که برای این لباس طراحی دارند
  static bool stageDesigned(GarmentDesign d, DesignStage s) {
    if (d.sizes.computerPrint) return true;
    return const {DesignStage.sizes, DesignStage.tappe, DesignStage.model, DesignStage.sleeve, DesignStage.scarf, DesignStage.review}
        .contains(s);
  }

  /// بررسی نهایی؛ فهرست هشدارها
  static List<String> review(GarmentDesign d) {
    final e = <String>[...SizeRules.validate(d.sizes)];
    if (d.tappe.code.isEmpty) e.add('کد تپه اصلی وارد نشده است.');
    if (d.modelId.isEmpty) e.add('مدل انتخاب نشده است.');
    if (d.sleeve.rows.any((r) => r.enabled && r.code.isEmpty)) e.add('در آستین ابزار بدون کد وجود دارد.');
    if (d.tappe.janTak && d.sleeve.janTak.code.isEmpty) e.add('کد جان‌تک وارد نشده است.');
    if (d.tappe.vol && d.sleeve.vol.rows.every((r) => r.code.isEmpty)) e.add('کد ول وارد نشده است.');
    if (d.sizes.computerPrint) {
      if (d.jig.tahiCode.isEmpty) e.add('کد تویی جیگ وارد نشده است.');
      if (d.sizes.pocketWidthCm <= 0 || d.sizes.pocketLengthCm <= 0) e.add('اندازهٔ جیب (پندول) وارد نشده است.');
    }
    return e;
  }
}
