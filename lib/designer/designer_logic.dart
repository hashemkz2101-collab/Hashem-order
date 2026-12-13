// منطق بین مراحل: اندازه‌های خودکار، ساخت آستین از مدل، انتقال ابزارها بین بخش‌ها
import 'design_models.dart';
import 'model_catalog.dart';
import 'size_rules.dart';

class DesignerLogic {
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
    final varCount = p.variableIndexes.length;
    if (d.variableCodes.length < varCount) {
      d.variableCodes = [...d.variableCodes, ...List.filled(varCount - d.variableCodes.length, '')];
    }
    final old = d.sleeve.rows;
    final rows = p.buildSleeveRows(d.variableCodes, tappeCode: d.tappe.code);
    // فاصله‌هایی که کاربر قبلاً در آستین تغییر داده حفظ شود
    if (old.length == rows.length) {
      for (var i = 0; i < rows.length; i++) {
        rows[i].gapMm = old[i].gapMm;
        if (rows[i].fixed && old[i].fixed && old[i].code.isNotEmpty && !p.fixedCodes.containsKey(_labelOfFixed(p, i))) {
          rows[i].code = old[i].code;
        }
      }
    }
    d.sleeve.rows
      ..clear()
      ..addAll(rows);
    d.sleeve.janTak.horizontalGapMm = d.sleeve.janTak.horizontalGapMm == 20 ? p.janTakGapMm : d.sleeve.janTak.horizontalGapMm;
    // مقادیر پیش‌فرض بقیهٔ بخش‌ها (فقط اگر خالی باشند)
    final cap = d.tappe.code;
    if (d.frontTrim.daman.isEmpty) {
      d.frontTrim.daman.addAll([
        DecorationRow(code: '0', fixed: true, gapMm: 0),
        DecorationRow(code: '900', fixed: true, gapMm: 1),
        DecorationRow(code: cap.isEmpty ? '24' : cap, kind: AssetKind.tappe, gapMm: 1),
      ].take(p.damanToolCount < 3 ? p.damanToolCount : 3));
      d.frontTrim.damanFloorMm = p.damanFloorMm;
    }
    if (d.frontTrim.rekab.rows.isEmpty) {
      d.frontTrim.rekab.rows.add(DecorationRow(code: '0', fixed: true, gapMm: 1));
    }
    if (d.pendol.rows.isEmpty) {
      d.pendol.rows.addAll([
        DecorationRow(code: '0', fixed: true, gapMm: 0),
        DecorationRow(code: '900', fixed: true),
        DecorationRow(code: '211', fixed: true),
        DecorationRow(code: '248'),
        DecorationRow(code: '211', fixed: true),
      ]);
      d.pendol
        ..triangleHeightCm = p.pendolTriangleHeightCm
        ..floorCm = p.pendolFloorCm
        ..kodokCount = p.pendolKodokCount
        ..kodokCode = d.pendol.kodokCode.isEmpty ? '221' : d.pendol.kodokCode;
    }
    jigFromSleeve(d, p);
  }

  /// نام ابزار ثابتِ ردیف i آستین (با درنظرگرفتن جایگاه‌های غیرفعال)
  static String _labelOfFixed(ModelPreset p, int rowIndex) {
    final active = p.sleeveSlots.where(p.slotActive).toList();
    return rowIndex < active.length ? active[rowIndex].label : '';
  }

  static List<DecorationRow> _clones(Iterable<DecorationRow> rows) => rows.map((e) => e.clone()).toList();

  /// مرحلهٔ ۵: دریافت همهٔ ابزارها و تنظیمات آستین در شلوار
  static void pantsFromSleeve(GarmentDesign d) {
    d.pants.rows
      ..clear()
      ..addAll(_clones(d.sleeve.rows));
    d.pants.janTak = d.sleeve.janTak.clone();
    d.pants.vol = d.sleeve.vol.clone();
  }

  /// مرحلهٔ ۶: ابزارهای کنار تویی از اول آستین، کنار زیح از آخر آستین (بدون کپ)
  static void jigFromSleeve(GarmentDesign d, ModelPreset p) {
    final tools = d.sleeve.rows.where((r) => !r.isCap && r.enabled).toList();
    final n = p.jigTahiSideCount.clamp(0, tools.length);
    final m = p.jigEdgeCount.clamp(0, tools.length);
    d.jig.tahiSideRows
      ..clear()
      ..addAll(_clones(tools.take(n)));
    d.jig.edgeRows
      ..clear()
      ..addAll(_clones(tools.skip(tools.length - m).toList().reversed));
    if (d.jig.tahiSideRows.isNotEmpty) d.jig.tahiSideRows.first.gapMm = 0;
    if (d.jig.edgeRows.isNotEmpty) d.jig.edgeRows.first.gapMm = 0;
  }

  /// مرحلهٔ ۸: تنظیمات رکب و دامن جلو به پشت بدن
  static void backFromFront(GarmentDesign d) {
    d.backTrim = d.frontTrim.clone();
    d.backTrim.rekab.topOffsetMm = 0;
  }

  /// ابزارهای کنار یقهٔ پشت از کنار تویی جلو گرفته می‌شود
  static void backCollarFromFrontJig(GarmentDesign d) {
    d.backCollarRows
      ..clear()
      ..addAll(_clones(d.jig.tahiSideRows));
  }

  /// مرحلهٔ ۱۰: ابزارهای تک مثل دامن جلو
  static void takFromFrontDaman(GarmentDesign d) {
    d.tak.rows
      ..clear()
      ..addAll(_clones(d.frontTrim.daman));
    if (d.tak.rows.isNotEmpty) d.tak.rows.first.gapMm = d.frontTrim.damanFloorMm;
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
