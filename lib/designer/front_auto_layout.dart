// چیدمان خودکار جیگ جلو بر اساس هندسهٔ برنامهٔ قبلی (JigGeometry)
//
// هر باند (مسیر اول، دوم، سوم) یک کد ابزار دارد. تصویر ابزار یک نوار افقی است:
//   ارتفاع تصویر (px) → پهنای باند   (۸۴px = ۲٫۱۹۹cm)
//   عرض تصویر (px)    → طول تکرار    (۸px  = ۰٫۱۹۶۸cm)
// ابزار در چهار ضلع جیگ تکرار می‌شود؛ ضلع بالا در محل دهانهٔ یقه قطع می‌شود
// و ابزار یقه در دو طرف دهانهٔ گردن از بالای جیگ تا بالای تهی چیده می‌شود.
import 'package:flutter/material.dart';

import '../core/format.dart';
import '../widgets/ui.dart';
import 'asset_library.dart';
import 'design_models.dart';
import 'geometry/jig_geometry.dart';

const autoGroupPrefix = 'auto-';

class FrontAutoConfig {
  FrontAutoConfig({
    this.bandCodes = const ['', '', ''],
    this.collarCode = '',
    this.sideMarginCm = 3,
    this.topMarginCm = 1,
    this.jigHeightCm = 48,
    this.spacing = const JigSpacing(),
  });

  List<String> bandCodes; // مسیر اول، دوم، سوم
  String collarCode;
  double sideMarginCm;
  double topMarginCm;
  double jigHeightCm;
  JigSpacing spacing;

  Map<String, dynamic> toJson() => {
        'bands': bandCodes,
        'collar': collarCode,
        'side': sideMarginCm,
        'top': topMarginCm,
        'jigH': jigHeightCm,
        'spacing': spacing.toJson(),
      };

  factory FrontAutoConfig.fromJson(Map<String, dynamic> j) {
    double d(String k, double def) => (j[k] as num?)?.toDouble() ?? def;
    final bands = ((j['bands'] as List?) ?? const []).map((e) => '$e').toList();
    while (bands.length < 3) {
      bands.add('');
    }
    return FrontAutoConfig(
      bandCodes: bands.take(3).toList(),
      collarCode: '${j['collar'] ?? ''}',
      sideMarginCm: d('side', 3),
      topMarginCm: d('top', 1),
      jigHeightCm: d('jigH', 48),
      spacing: j['spacing'] is Map ? JigSpacing.fromJson(Map<String, dynamic>.from(j['spacing'] as Map)) : const JigSpacing(),
    );
  }
}

/// اندازهٔ یک ابزار طبق قاعدهٔ برنامهٔ قبلی
class BandTool {
  BandTool(this.code, this.bandCm, this.repeatCm);
  final String code;
  final double bandCm;
  final double repeatCm;
}

List<double> _tile(double from, double to, double repeat) {
  final len = to - from;
  if (repeat <= 0 || len < repeat) return const [];
  final n = (len / repeat + 1e-6).floor();
  final start = from + (len - n * repeat) / 2 + repeat / 2;
  return [for (var i = 0; i < n; i++) start + i * repeat];
}

/// ساخت آیتم‌های چیدمان خودکار. ابزارهای [tools] به ترتیب مسیر اول تا سوم (null = خالی).
List<PlacedItem> buildFrontLayout(PartDesign part, FrontAutoConfig cfg, List<BandTool?> tools, BandTool? collar) {
  final g = JigGeometry(
    part.width,
    part.height,
    sideMarginCm: cfg.sideMarginCm,
    topMarginCm: cfg.topMarginCm,
    jigHeightCm: cfg.jigHeightCm,
    neckWidthCm: part.neckWidth > 0 ? part.neckWidth : 16,
    spacing: cfg.spacing,
  );
  final out = <PlacedItem>[];
  final neckL = g.centerX - g.neckWidthCm / 2;
  final neckR = g.centerX + g.neckWidthCm / 2;

  void add(BandTool t, String group, double x, double y, double rot) => out.add(PlacedItem(
        id: newId(),
        code: t.code,
        kind: AssetKind.tools,
        x: x,
        y: y,
        widthCm: t.repeatCm,
        rotation: rot,
        group: group,
      ));

  // پهنای باندهای قبلی برای محاسبهٔ مسیرهای داخلی؛ باند خالی پهنای صفر دارد
  final b = [for (final t in tools) t?.bandCm ?? 0.0];
  while (b.length < 3) {
    b.add(0);
  }

  for (var i = 0; i < 3 && i < tools.length; i++) {
    final t = tools[i];
    if (t == null) continue;
    late double top, bottom, left, right;
    switch (i) {
      case 0:
        top = g.firstTopPathCenterCm(b[0]);
        bottom = g.firstBottomPathCenterCm(b[0]);
        left = g.firstLeftPathCenterCm(b[0]);
        right = g.firstRightPathCenterCm(b[0]);
      case 1:
        top = g.secondTopPathCenterCm(b[0], b[1]);
        bottom = g.secondBottomPathCenterCm(b[0], b[1]);
        left = g.secondLeftPathCenterCm(b[0], b[1]);
        right = g.secondRightPathCenterCm(b[0], b[1]);
      default:
        top = g.thirdTopPathCenterForBandsCm(b[0], b[1], b[2]);
        bottom = g.thirdBottomPathCenterForBandsCm(b[0], b[1], b[2]);
        left = g.thirdLeftPathCenterForBandsCm(b[0], b[1], b[2]);
        right = g.thirdRightPathCenterForBandsCm(b[0], b[1], b[2]);
    }
    if (right - left < t.bandCm || bottom - top < t.bandCm) continue; // جا نمی‌شود
    final group = '$autoGroupPrefix${i + 1}';
    final half = t.bandCm / 2;
    // ضلع بالا: دو تکه، دو طرف دهانهٔ یقه
    for (final x in _tile(left - half, neckL, t.repeatCm)) {
      add(t, group, x, top, 0);
    }
    for (final x in _tile(neckR, right + half, t.repeatCm)) {
      add(t, group, x, top, 0);
    }
    // ضلع پایین
    for (final x in _tile(left - half, right + half, t.repeatCm)) {
      add(t, group, x, bottom, 180);
    }
    // ضلع‌های چپ و راست (بین باند بالا و پایین)
    for (final y in _tile(top + half, bottom - half, t.repeatCm)) {
      add(t, group, right, y, 90);
      add(t, group, left, y, 270);
    }
  }

  if (collar != null) {
    final group = '${autoGroupPrefix}collar';
    final ys = _tile(g.collarTopStartCm, g.tahiTopCm, collar.repeatCm);
    for (final y in ys) {
      add(collar, group, g.collarOuterLeftCenterCm(collar.bandCm), y, 270);
      add(collar, group, g.collarOuterRightCenterCm(collar.bandCm), y, 90);
    }
  }
  return out;
}

/// پنجرهٔ چیدمان خودکار جلو؛ آیتم‌های جدید را برمی‌گرداند و تنظیمات را در part.auto ذخیره می‌کند.
Future<List<PlacedItem>?> showFrontAutoLayoutDialog(BuildContext context, AssetLibrary assets, PartDesign part) {
  final cfg = FrontAutoConfig.fromJson(part.auto);
  final band = [for (final c in cfg.bandCodes) TextEditingController(text: c)];
  final collar = TextEditingController(text: cfg.collarCode);
  String f(double v) => v == 0 ? '' : faDigits(v % 1 == 0 ? v.toInt() : v);
  final side = TextEditingController(text: f(cfg.sideMarginCm));
  final top = TextEditingController(text: f(cfg.topMarginCm));
  final jigH = TextEditingController(text: f(cfg.jigHeightCm));
  final sp = cfg.spacing;
  final gap1 = TextEditingController(text: f(sp.firstBandNextGapMm));
  final gap2 = TextEditingController(text: f(sp.secondBandNextGapMm));
  final tahiGap = TextEditingController(text: f(sp.tahiBottomGapMm));
  final collarGap = TextEditingController(text: f(sp.collarTahiGapMm));

  double? num(TextEditingController c, {double empty = 0}) {
    final t = enDigits(c.text.trim()).replaceAll('٫', '.').replaceAll('/', '.');
    if (t.isEmpty) return empty;
    return double.tryParse(t);
  }

  Widget field(TextEditingController c, String label, {bool ltr = false}) => Expanded(
        child: TextField(
          controller: c,
          textDirection: ltr ? TextDirection.ltr : null,
          decoration: InputDecoration(labelText: label),
        ),
      );

  return showDialog<List<PlacedItem>>(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('چیدمان خودکار جیگ جلو'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('کد ابزار هر مسیر را از پوشهٔ «${AssetKind.tools.label}» وارد کنید؛ مسیر خالی رد می‌شود.',
                style: Theme.of(d).textTheme.bodySmall),
            const SizedBox(height: 8),
            Row(children: [
              field(band[0], 'مسیر اول (بیرونی)', ltr: true),
              const SizedBox(width: 8),
              field(band[1], 'مسیر دوم', ltr: true),
              const SizedBox(width: 8),
              field(band[2], 'مسیر سوم', ltr: true),
            ]),
            const SizedBox(height: 8),
            Row(children: [field(collar, 'ابزار یقه', ltr: true)]),
            const Divider(height: 28),
            Row(children: [
              field(jigH, 'ارتفاع جیگ (cm)'),
              const SizedBox(width: 8),
              field(side, 'حاشیهٔ کنار (cm)'),
              const SizedBox(width: 8),
              field(top, 'حاشیهٔ بالا (cm)'),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              field(gap1, 'فاصله مسیر اول تا دوم (mm)'),
              const SizedBox(width: 8),
              field(gap2, 'فاصله مسیر دوم تا سوم (mm)'),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              field(tahiGap, 'فاصله پایین تهی (mm)'),
              const SizedBox(width: 8),
              field(collarGap, 'فاصله ابزارهای یقه از تهی (mm)'),
            ]),
            const SizedBox(height: 8),
            Text('ابزارهای چیدمان خودکار قبلی این بخش با چیدمان جدید جایگزین می‌شوند.',
                style: Theme.of(d).textTheme.bodySmall),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('انصراف')),
        FilledButton(
          onPressed: () async {
            final vals = [num(side), num(top), num(jigH), num(gap1), num(gap2), num(tahiGap), num(collarGap)];
            if (vals.any((v) => v == null || v < 0)) {
              showMessage(d, 'اندازه‌ها را به‌صورت عدد معتبر وارد کنید.', error: true);
              return;
            }
            final codes = [for (final c in band) enDigits(c.text.trim())];
            final collarCode = enDigits(collar.text.trim());
            final all = [...codes, collarCode].where((c) => c.isNotEmpty).toList();
            if (all.isEmpty) {
              showMessage(d, 'حداقل کد یک مسیر یا ابزار یقه را وارد کنید.', error: true);
              return;
            }
            final missing = all.where((c) => !assets.exists(AssetKind.tools, c)).toList();
            if (missing.isNotEmpty) {
              showMessage(d, 'این کدها در پوشهٔ ابزار پیدا نشد: ${missing.join('، ')}', error: true);
              return;
            }
            Future<BandTool?> load(String c) async {
              if (c.isEmpty) return null;
              final img = await assets.image(AssetKind.tools, c);
              if (img == null) return null;
              return BandTool(c, JigGeometry.toolBandWidthCmForHeight(img.height),
                  JigGeometry.toolRepeatCmForWidth(img.width));
            }

            final tools = [for (final c in codes) await load(c)];
            final collarTool = await load(collarCode);
            final newCfg = FrontAutoConfig(
              bandCodes: codes,
              collarCode: collarCode,
              sideMarginCm: vals[0]!,
              topMarginCm: vals[1]!,
              jigHeightCm: vals[2]!,
              spacing: JigSpacing(
                firstBandNextGapMm: vals[3]!,
                secondBandNextGapMm: vals[4]!,
                tahiBottomGapMm: vals[5]!,
                collarTahiGapMm: vals[6]!,
              ),
            );
            List<PlacedItem> items;
            try {
              items = buildFrontLayout(part, newCfg, tools, collarTool);
            } on JigGeometryException catch (e) {
              if (d.mounted) showMessage(d, e.message, error: true);
              return;
            }
            if (items.isEmpty) {
              if (d.mounted) showMessage(d, 'با این اندازه‌ها هیچ ابزاری جا نشد.', error: true);
              return;
            }
            part.auto = newCfg.toJson();
            if (d.mounted) Navigator.pop(d, items);
          },
          child: const Text('چیدن'),
        ),
      ],
    ),
  );
}
