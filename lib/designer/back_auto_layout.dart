// چیدمان خودکار پشت بدن، بر اساس بوم پشت برنامهٔ قبلی (BackBodyCanvas):
//   • یقهٔ پشت: ابزار یقه در امتداد دهانهٔ گردن (نیم‌بیضی وسط بالا)
//   • رکب پشت: ردیف‌های عمودی در لبهٔ چپ و راست که از لبه به داخل روی هم می‌آیند
//   • دامن پشت: ردیف‌های افقی که از کف (منهای فاصله) رو به بالا روی هم می‌آیند
//   • کپ‌های دامن: روی بالای دامن، با حالت «یک کپ وسط» یا «دو کپ»
// تصویر ابزار یک نوار افقی است که لبهٔ بالای آن رو به بیرون لباس قرار می‌گیرد.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/format.dart';
import '../widgets/ui.dart';
import 'asset_library.dart';
import 'design_models.dart';
import 'front_auto_layout.dart' show autoGroupPrefix;
import 'geometry/decoration_geometry.dart';

/// یک ردیف رکب یا دامن
class BackRowConfig {
  BackRowConfig({this.code = '', this.source = DecorationSource.tools, this.gapMm = 0});
  String code;
  DecorationSource source;
  double gapMm; // فاصله از ردیف قبلی (یا از لبه/کف برای ردیف اول)

  AssetKind get assetKind => source == DecorationSource.tools ? AssetKind.tools : AssetKind.rakab;

  Map<String, dynamic> toJson() => {'code': code, 'source': source.key, 'gapMm': gapMm};

  factory BackRowConfig.fromJson(Map<String, dynamic> j) => BackRowConfig(
        code: '${j['code'] ?? ''}',
        source: DecorationSource.fromKey('${j['source'] ?? ''}'),
        gapMm: (j['gapMm'] as num?)?.toDouble() ?? 0,
      );
}

class BackAutoConfig {
  BackAutoConfig({
    this.collarCode = '',
    List<BackRowConfig>? rekabRows,
    this.rekabHorizontalGapMm = 0,
    this.rekabToTop = true,
    this.rekabTopCm = 0,
    this.rekabEndOffsetMm = 0,
    this.rekabPhaseMm = 0,
    List<BackRowConfig>? damanRows,
    this.damanBottomClearanceMm = 0,
    this.capCode = '',
    this.capGapMm = 0,
    this.capMode = CapCenterMode.capCentered,
  })  : rekabRows = rekabRows ?? [],
        damanRows = damanRows ?? [];

  String collarCode;
  List<BackRowConfig> rekabRows;
  double rekabHorizontalGapMm; // فاصله افقی رکب از لبهٔ بدن
  bool rekabToTop; // رکب پشت تا لبه بالا
  double rekabTopCm; // شروع رکب از بالا، وقتی تا لبه بالا نیست
  double rekabEndOffsetMm; // فاصله پایان رکب از دامن (یا از کف وقتی دامن نیست)
  double rekabPhaseMm; // شروع نقش رکب پشت
  List<BackRowConfig> damanRows;
  double damanBottomClearanceMm; // فاصله دامن از کف
  String capCode;
  double capGapMm; // فاصله بین کپ‌ها
  CapCenterMode capMode;

  Map<String, dynamic> toJson() => {
        'collar': collarCode,
        'rekabRows': [for (final r in rekabRows) r.toJson()],
        'rekabHGapMm': rekabHorizontalGapMm,
        'rekabToTop': rekabToTop,
        'rekabTopCm': rekabTopCm,
        'rekabEndMm': rekabEndOffsetMm,
        'rekabPhaseMm': rekabPhaseMm,
        'damanRows': [for (final r in damanRows) r.toJson()],
        'damanBottomMm': damanBottomClearanceMm,
        'cap': capCode,
        'capGapMm': capGapMm,
        'capMode': capMode.key,
      };

  factory BackAutoConfig.fromJson(Map<String, dynamic> j) {
    double d(String k) => (j[k] as num?)?.toDouble() ?? 0;
    List<BackRowConfig> rows(String k) => [
          for (final e in (j[k] as List?) ?? const [])
            if (e is Map) BackRowConfig.fromJson(Map<String, dynamic>.from(e)),
        ];
    return BackAutoConfig(
      collarCode: '${j['collar'] ?? ''}',
      rekabRows: rows('rekabRows'),
      rekabHorizontalGapMm: d('rekabHGapMm'),
      rekabToTop: j['rekabToTop'] != false,
      rekabTopCm: d('rekabTopCm'),
      rekabEndOffsetMm: d('rekabEndMm'),
      rekabPhaseMm: d('rekabPhaseMm'),
      damanRows: rows('damanRows'),
      damanBottomClearanceMm: d('damanBottomMm'),
      capCode: '${j['cap'] ?? ''}',
      capGapMm: d('capGapMm'),
      capMode: CapCenterMode.fromKey('${j['capMode'] ?? ''}'),
    );
  }
}

/// تصویر بارگذاری‌شدهٔ یک ردیف، با اندازهٔ واقعی
class LoadedRow {
  LoadedRow(this.config, this.metrics);
  final BackRowConfig config;
  final DecorationImageMetrics metrics;
}

class BackLayoutException implements Exception {
  BackLayoutException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// تکرار ابزار بین from و to؛ فقط تکه‌های کامل.
/// بدون شروع نقش، تکه‌ها وسط بازه چیده می‌شوند؛ با شروع نقش، اولین تکه از from + شروع نقش است.
List<double> tileCenters(double from, double to, double repeat, {double phaseCm = 0}) {
  final len = to - from;
  if (repeat <= 0 || len < repeat) return const [];
  if (phaseCm == 0) {
    final n = (len / repeat + 1e-6).floor();
    final start = from + (len - n * repeat) / 2 + repeat / 2;
    return [for (var i = 0; i < n; i++) start + i * repeat];
  }
  var phase = phaseCm % repeat;
  if (phase < 0) phase += repeat;
  final out = <double>[];
  for (var x = from + phase; x + repeat <= to + 1e-6; x += repeat) {
    out.add(x + repeat / 2);
  }
  return out;
}

/// نقطه‌ها و زاویهٔ مماس روی نیم‌بیضی پایین (دهانهٔ یقه)، با فاصلهٔ مساوی در طول کمان
List<({double x, double y, double deg})> ellipseArcTiles(
    double cx, double cy, double a, double b, double repeat) {
  if (a <= 0 || b <= 0 || repeat <= 0) return const [];
  const samples = 720;
  final pts = <Offset>[];
  for (var i = 0; i <= samples; i++) {
    final t = math.pi * i / samples; // ۰ = راست، π = چپ، π/2 = پایین
    pts.add(Offset(cx + a * math.cos(t), cy + b * math.sin(t)));
  }
  final cum = <double>[0];
  for (var i = 1; i < pts.length; i++) {
    cum.add(cum.last + (pts[i] - pts[i - 1]).distance);
  }
  final total = cum.last;
  final centers = tileCenters(0, total, repeat);
  final out = <({double x, double y, double deg})>[];
  var j = 1;
  for (final s in centers) {
    while (j < cum.length - 1 && cum[j] < s) {
      j++;
    }
    final seg = cum[j] - cum[j - 1];
    final f = seg <= 0 ? 0.0 : (s - cum[j - 1]) / seg;
    final p = Offset.lerp(pts[j - 1], pts[j], f)!;
    final d = pts[j] - pts[j - 1];
    out.add((x: p.dx, y: p.dy, deg: math.atan2(d.dy, d.dx) * 180 / math.pi));
  }
  return out;
}

/// ساخت آیتم‌های چیدمان خودکار پشت
List<PlacedItem> buildBackLayout(
  PartDesign part,
  BackAutoConfig cfg, {
  DecorationImageMetrics? collar,
  required List<LoadedRow> rekab,
  required List<LoadedRow> daman,
  DecorationImageMetrics? cap,
}) {
  final w = part.width;
  final h = part.height;
  final out = <PlacedItem>[];

  void add(String code, AssetKind kind, String group, double x, double y, double widthCm, double rot) =>
      out.add(PlacedItem(
        id: newId(),
        code: code,
        kind: kind,
        x: x,
        y: y,
        widthCm: widthCm,
        rotation: rot,
        group: '$autoGroupPrefix$group',
      ));

  // ---------------------------------------------------------------- دامن پشت
  final damanRows = DecorationGeometry.damanLayout(
    [for (final r in daman) (metrics: r.metrics, gapMm: r.config.gapMm)],
    h,
    cfg.damanBottomClearanceMm / 10,
  );
  for (var i = 0; i < daman.length; i++) {
    final r = daman[i];
    final row = damanRows[i];
    if (row.startCm < 0) throw BackLayoutException('ردیف‌های دامن از بالای بدن بیرون می‌زنند.');
    for (final x in tileCenters(0, w, r.metrics.repeatCm)) {
      add(r.config.code, r.config.assetKind, 'daman${i + 1}', x, row.centerCm, r.metrics.repeatCm, 180);
    }
  }
  final damanTop = damanRows.isEmpty ? h - cfg.damanBottomClearanceMm / 10 : damanRows.last.startCm;

  // ---------------------------------------------------------------- کپ‌های دامن
  if (cap != null && damanRows.isNotEmpty) {
    final capW = cap.repeatCm;
    final capH = cap.rowHeightCm;
    for (final x in DecorationGeometry.capCentersCm(cfg.capMode, w, cfg.capGapMm / 10, capW)) {
      if (x - capW / 2 < 0 || x + capW / 2 > w) continue; // کپ نصفه چاپ نشود
      add(cfg.capCode, AssetKind.cap, 'cap', x, damanTop - capH / 2, capW, 0);
    }
  }

  // ---------------------------------------------------------------- رکب پشت
  if (rekab.isNotEmpty) {
    final top = cfg.rekabToTop ? 0.0 : cfg.rekabTopCm;
    final end = DecorationGeometry.rekabEndCm(damanTop, cfg.rekabEndOffsetMm / 10);
    if (end - top <= 0) throw BackLayoutException('برای رکب پشت جایی بین بالای بدن و دامن نمانده است.');
    final cols = DecorationGeometry.inwardLayout(
      [for (final r in rekab) (metrics: r.metrics, gapMm: r.config.gapMm)],
      cfg.rekabHorizontalGapMm / 10,
    );
    if (cols.last.endCm * 2 > w) throw BackLayoutException('ردیف‌های رکب از عرض بدن بیشترند.');
    for (var i = 0; i < rekab.length; i++) {
      final r = rekab[i];
      final c = cols[i];
      for (final y in tileCenters(top, end, r.metrics.repeatCm, phaseCm: cfg.rekabPhaseMm / 10)) {
        add(r.config.code, r.config.assetKind, 'rekab${i + 1}', c.centerCm, y, r.metrics.repeatCm, 270);
        add(r.config.code, r.config.assetKind, 'rekab${i + 1}', w - c.centerCm, y, r.metrics.repeatCm, 90);
      }
    }
  }

  // ---------------------------------------------------------------- یقهٔ پشت
  if (collar != null) {
    if (!part.hasNeck) throw BackLayoutException('برای یقهٔ پشت، عرض و عمق یقه را وارد کنید.');
    final band = collar.rowHeightCm;
    final a = part.neckWidth / 2 + band / 2;
    final b = part.neckDepth + band / 2;
    for (final t in ellipseArcTiles(w / 2, 0, a, b, collar.repeatCm)) {
      add(cfg.collarCode, AssetKind.tools, 'collar', t.x, t.y, collar.repeatCm, t.deg);
    }
  }

  return out;
}

// ======================================================================== پنجره

class _RowFields {
  _RowFields(BackRowConfig r)
      : code = TextEditingController(text: r.code),
        gap = TextEditingController(text: r.gapMm == 0 ? '' : faDigits(_trim(r.gapMm))),
        source = r.source;
  final TextEditingController code;
  final TextEditingController gap;
  DecorationSource source;
}

Object _trim(double v) => v % 1 == 0 ? v.toInt() : v;

double? _num(TextEditingController c) {
  final t = enDigits(c.text.trim()).replaceAll('٫', '.').replaceAll('/', '.');
  if (t.isEmpty) return 0;
  return double.tryParse(t);
}

/// پنجرهٔ چیدمان خودکار پشت؛ آیتم‌های جدید را برمی‌گرداند و تنظیمات را در part.auto ذخیره می‌کند.
Future<List<PlacedItem>?> showBackAutoLayoutDialog(BuildContext context, AssetLibrary assets, PartDesign part) {
  final cfg = BackAutoConfig.fromJson(part.auto);
  String f(double v) => v == 0 ? '' : faDigits(_trim(v));
  final collar = TextEditingController(text: cfg.collarCode);
  final rekab = [for (final r in cfg.rekabRows) _RowFields(r)];
  final daman = [for (final r in cfg.damanRows) _RowFields(r)];
  final rekabHGap = TextEditingController(text: f(cfg.rekabHorizontalGapMm));
  final rekabTop = TextEditingController(text: f(cfg.rekabTopCm));
  final rekabEnd = TextEditingController(text: f(cfg.rekabEndOffsetMm));
  final rekabPhase = TextEditingController(text: f(cfg.rekabPhaseMm));
  final damanBottom = TextEditingController(text: f(cfg.damanBottomClearanceMm));
  final cap = TextEditingController(text: cfg.capCode);
  final capGap = TextEditingController(text: f(cfg.capGapMm));
  var toTop = cfg.rekabToTop;
  var capMode = cfg.capMode;

  Widget field(TextEditingController c, String label, {bool ltr = false, bool enabled = true}) => Expanded(
        child: TextField(
          controller: c,
          enabled: enabled,
          textDirection: ltr ? TextDirection.ltr : null,
          decoration: InputDecoration(labelText: label),
        ),
      );

  Widget rowEditor(List<_RowFields> rows, int i, String title, VoidCallback refresh) {
    final r = rows[i];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        SizedBox(width: 64, child: Text('$title ${faDigits(i + 1)}')),
        field(r.code, 'کد', ltr: true),
        const SizedBox(width: 8),
        SizedBox(
          width: 130,
          child: DropdownButtonFormField<DecorationSource>(
            value: r.source,
            isDense: true,
            decoration: const InputDecoration(labelText: 'منبع'),
            items: [
              DropdownMenuItem(value: DecorationSource.tools, child: Text(AssetKind.tools.label)),
              DropdownMenuItem(value: DecorationSource.patterns, child: Text(AssetKind.rakab.label)),
            ],
            onChanged: (v) {
              if (v != null) {
                r.source = v;
                refresh();
              }
            },
          ),
        ),
        const SizedBox(width: 8),
        field(r.gap, 'فاصله (mm)'),
        IconButton(
          tooltip: 'حذف ردیف',
          icon: const Icon(Icons.close),
          onPressed: () {
            rows.removeAt(i);
            refresh();
          },
        ),
      ]),
    );
  }

  return showDialog<List<PlacedItem>>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (d, setLocal) {
        void refresh() => setLocal(() {});
        final small = Theme.of(d).textTheme.bodySmall;
        return AlertDialog(
          title: const Text('طراحی بخش پشت بدن'),
          content: SizedBox(
            width: 640,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('یقه پشت', style: Theme.of(d).textTheme.titleSmall),
                Row(children: [field(collar, 'کد ابزار یقه پشت (خالی = بدون یقه)', ltr: true)]),
                const Divider(height: 28),
                Text('رکب پشت', style: Theme.of(d).textTheme.titleSmall),
                const SizedBox(height: 4),
                for (var i = 0; i < rekab.length; i++) rowEditor(rekab, i, 'ردیف', refresh),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () {
                      rekab.add(_RowFields(BackRowConfig()));
                      refresh();
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('افزودن ردیف رکب پشت'),
                  ),
                ),
                Row(children: [
                  field(rekabHGap, 'فاصله افقی رکب (mm)'),
                  const SizedBox(width: 8),
                  field(rekabEnd, 'فاصله از دامن (mm)'),
                  const SizedBox(width: 8),
                  field(rekabPhase, 'شروع نقش رکب پشت (mm)'),
                ]),
                Row(children: [
                  Expanded(
                    child: CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: toTop,
                      title: const Text('رکب پشت تا لبه بالا'),
                      onChanged: (v) => setLocal(() => toTop = v ?? true),
                    ),
                  ),
                  field(rekabTop, 'شروع رکب از بالا (cm)', enabled: !toTop),
                ]),
                const Divider(height: 28),
                Text('دامن پشت', style: Theme.of(d).textTheme.titleSmall),
                const SizedBox(height: 4),
                for (var i = 0; i < daman.length; i++) rowEditor(daman, i, 'ردیف', refresh),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () {
                      daman.add(_RowFields(BackRowConfig()));
                      refresh();
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('افزودن ردیف دامن پشت'),
                  ),
                ),
                Row(children: [field(damanBottom, 'فاصله دامن از کف (mm)')]),
                const SizedBox(height: 12),
                Row(children: [
                  field(cap, 'کد کپ دامن (${AssetKind.cap.label})', ltr: true),
                  const SizedBox(width: 8),
                  field(capGap, 'فاصله کپ‌های دامن پشت (mm)'),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 130,
                    child: DropdownButtonFormField<CapCenterMode>(
                      value: capMode,
                      isDense: true,
                      decoration: const InputDecoration(labelText: 'وسط'),
                      items: [
                        for (final m in CapCenterMode.values) DropdownMenuItem(value: m, child: Text(m.label)),
                      ],
                      onChanged: (v) => setLocal(() => capMode = v ?? capMode),
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                Text(
                    'ردیف اول رکب از لبهٔ بدن و ردیف اول دامن از کف فاصله می‌گیرد؛ بقیه از ردیف قبلی. '
                    'ابزارهای چیدمان خودکار قبلی این بخش با چیدمان جدید جایگزین می‌شوند.',
                    style: small),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('انصراف')),
            FilledButton(
              onPressed: () async {
                final nums = [rekabHGap, rekabTop, rekabEnd, rekabPhase, damanBottom, capGap].map(_num).toList();
                final gaps = [...rekab, ...daman].map((r) => _num(r.gap)).toList();
                if (nums.any((v) => v == null || v < 0) || gaps.any((v) => v == null)) {
                  showMessage(d, 'اندازه‌ها را به‌صورت عدد معتبر وارد کنید.', error: true);
                  return;
                }
                BackRowConfig toCfg(_RowFields r) =>
                    BackRowConfig(code: enDigits(r.code.text.trim()), source: r.source, gapMm: _num(r.gap)!);
                final rekabCfg = [for (final r in rekab) toCfg(r)].where((r) => r.code.isNotEmpty).toList();
                final damanCfg = [for (final r in daman) toCfg(r)].where((r) => r.code.isNotEmpty).toList();
                final collarCode = enDigits(collar.text.trim());
                final capCode = enDigits(cap.text.trim());
                if (rekabCfg.isEmpty && damanCfg.isEmpty && collarCode.isEmpty) {
                  showMessage(d, 'حداقل یک ردیف رکب، دامن یا ابزار یقه را وارد کنید.', error: true);
                  return;
                }
                final missing = <String>[
                  for (final r in [...rekabCfg, ...damanCfg])
                    if (!assets.exists(r.assetKind, r.code)) '${r.code} (${r.assetKind.label})',
                  if (collarCode.isNotEmpty && !assets.exists(AssetKind.tools, collarCode))
                    '$collarCode (${AssetKind.tools.label})',
                  if (capCode.isNotEmpty && !assets.exists(AssetKind.cap, capCode)) '$capCode (${AssetKind.cap.label})',
                ];
                if (missing.isNotEmpty) {
                  showMessage(d, 'این کدها پیدا نشد: ${missing.join('، ')}', error: true);
                  return;
                }

                Future<DecorationImageMetrics?> metrics(AssetKind k, String code, DecorationSource s) async {
                  if (code.isEmpty) return null;
                  final img = await assets.image(k, code);
                  if (img == null) return null;
                  return DecorationImageMetrics(img.width, img.height, s);
                }

                Future<List<LoadedRow>> load(List<BackRowConfig> rows) async => [
                      for (final r in rows)
                        if (await metrics(r.assetKind, r.code, r.source) case final m?) LoadedRow(r, m),
                    ];

                final newCfg = BackAutoConfig(
                  collarCode: collarCode,
                  rekabRows: rekabCfg,
                  rekabHorizontalGapMm: nums[0]!,
                  rekabToTop: toTop,
                  rekabTopCm: nums[1]!,
                  rekabEndOffsetMm: nums[2]!,
                  rekabPhaseMm: nums[3]!,
                  damanRows: damanCfg,
                  damanBottomClearanceMm: nums[4]!,
                  capCode: capCode,
                  capGapMm: nums[5]!,
                  capMode: capMode,
                );
                List<PlacedItem> items;
                try {
                  items = buildBackLayout(
                    part,
                    newCfg,
                    collar: await metrics(AssetKind.tools, collarCode, DecorationSource.tools),
                    rekab: await load(rekabCfg),
                    daman: await load(damanCfg),
                    // کپ از پوشهٔ کپ‌ها با اندازهٔ ۹۶ DPI خوانده می‌شود
                    cap: await metrics(AssetKind.cap, capCode, DecorationSource.patterns),
                  );
                } on BackLayoutException catch (e) {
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
        );
      },
    ),
  );
}
