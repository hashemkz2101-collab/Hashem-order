import '../core/ui_colors.dart';
import 'dart:async';
import 'dart:ui' as ui;
// صفحهٔ طراحی لباس — ۱۲ مرحله
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;

import '../core/app_state.dart';
import '../core/format.dart';
import '../models/models.dart';
import '../widgets/ui.dart';
import 'asset_library.dart';
import 'design_models.dart';
import 'designer_logic.dart';
import 'layout_engine.dart';
import 'snap_engine.dart';
import 'layout_painter.dart';
import 'model_catalog.dart';
import 'model_preset_dialog.dart';
import 'export_preview.dart';
import 'print_export.dart';
import 'size_rules.dart';
import 'stages/common.dart';

class DesignerScreen extends StatefulWidget {
  const DesignerScreen({super.key, required this.state, required this.invoice, required this.garment});
  final AppState state;
  final Invoice invoice;
  final Garment garment;

  @override
  State<DesignerScreen> createState() => _DesignerScreenState();
}

class _DesignerScreenState extends State<DesignerScreen> {
  late GarmentDesign d;
  AssetLibrary? _assets;
  late DesignStore _store;
  DesignSettings _settings = DesignSettings();
  ModelPreset? _preset;
  DesignCategory? _pickCat;
  final Map<String, DesignCategory> _modelCats = {};
  List<GarmentModel> _models = [];
  List<PrintType> _printTypes = [];
  bool _loading = true;
  bool _dirty = false;
  bool _advanced = false;
  bool _advDaman = false; // تنظیمات تکمیلی دامن
  bool _advRekab = false; // تنظیمات تکمیلی رکب
  String _selected = '';
  String _selPng = '';
  int _paintTick = 0;

  @override
  void initState() {
    super.initState();
    _store = DesignStore(widget.state.db);
    _load();
  }

  Future<void> _load() async {
    final db = widget.state.db;
    final g = widget.garment;
    final json = await db.loadDesignJson(g.id);
    d = GarmentDesign.decode(g.id, json);
    _assets = await AssetLibrary.load(db);
    _settings = await _store.settings();
    DesignerLogic.catalog = _settings.catalog;
    _models = await db.models(onlyActive: true);
    _printTypes = await db.printTypes(onlyActive: true);
    final fresh = d.modelId.isEmpty && d.sizes.bodyWidthCm == 0;
    if (fresh) {
      d.modelId = g.modelId;
      d.modelCode = g.modelCode;
      d.modelName = g.modelName;
      d.sizes.printTypeId = g.printTypeId;
      d.sizes.printTypeName = g.printTypeName;
      d.sizes.computerPrint = _settings.isComputer(g.printTypeId, g.printTypeName);
      d.tappe.code = g.mainCode;
      d.tappe.janTak = g.jantak;
      if (g.scarf && d.scarfExtraFee == 0) d.scarfExtraFee = _settings.scarfFee;
    }
    if (d.modelId.isNotEmpty) {
      _preset = await _store.preset(d.modelId, hint: '${g.categoryName} ${d.modelName}');
      if (fresh) DesignerLogic.applyModel(d, _preset!);
    }
    for (final m in _models) {
      _modelCats[m.id] = (await _store.preset(m.id, hint: m.name)).category;
    }
    if (_preset != null && d.modelId.isNotEmpty) _modelCats[d.modelId] = _preset!.category;
    _pickCat ??= _preset?.category;
    await _preload();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _preload() async {
    final a = _assets;
    if (a == null) return;
    // فقط اگر تصویر تازه‌ای بارگذاری شد دوباره رسم می‌کنیم (قبلاً با هر کاراکتر دو بار کل صفحه ساخته می‌شد)
    final loaded = await a.preload(LayoutEngine.refsOf(d));
    if (loaded && mounted) setState(() => _paintTick++);
  }

  void _changed([void Function()? f]) {
    setState(() {
      f?.call();
      _dirty = true;
    });
    _preload();
  }

  Future<bool> _save({bool quiet = false}) async {
    try {
      await widget.state.db.saveDesignJson(
        garmentId: widget.garment.id,
        invoiceId: widget.invoice.id,
        garmentCode: widget.garment.code,
        status: d.status,
        json: d.encode(),
      );
      if (mounted) setState(() => _dirty = false);
      if (!quiet && mounted) showMessage(context, 'طرح ذخیره شد.');
      return true;
    } catch (e) {
      if (mounted) showMessage(context, 'ذخیرهٔ طرح ممکن نشد: $e', error: true);
      return false;
    }
  }

  void _goto(DesignStage s) {
    if (d.stage == DesignStage.sizes && s != DesignStage.sizes) {
      final err = SizeRules.validate(d.sizes);
      if (err.isNotEmpty) {
        showMessage(context, err.first, error: true);
        return;
      }
    }
    if (s == DesignStage.pendol && d.pendol.auto && _preset != null) {
      // فاصله‌ها و کدهای جیب از آستین/مدل به‌روز شود
      DesignerLogic.pendolFromModel(d, _preset!);
      _dirty = true;
    }
    setState(() {
      d.stage = s;
      _selected = '';
      _advanced = false;
      _advDaman = false;
      _advRekab = false;
    });
    if (_dirty) _save(quiet: true);
  }

  /// کدهایی که در پوشهٔ تعریف‌شده‌شان وجود ندارند (هیچ‌وقت از پوشهٔ دیگر گرفته نمی‌شوند)
  List<String> _missingCodes(CanvasLayout l) {
    final a = _assets;
    if (a == null) return const [];
    String title(AssetKind k) => switch (k) {
          AssetKind.tools => 'ابزارها (بنوک‌ها)',
          AssetKind.tappe => 'تپه‌ها و کپ‌ها',
          AssetKind.jantak => 'جان‌تک',
          AssetKind.vol => 'ول',
        };
    final seen = <String>{};
    final out = <String>[];
    void check(AssetKind k, String code) {
      if (code.trim().isEmpty || !seen.add('${k.key}|$code')) return;
      if (!a.exists(k, code)) out.add('کد ${faDigits(code)} در پوشهٔ «${title(k)}» وجود ندارد.');
    }

    for (final b in l.bands) {
      check(b.kind, b.code);
    }
    for (final sp in l.sprites) {
      check(sp.kind, sp.code);
    }
    for (final f in l.fillPaths) {
      check(f.kind, f.code);
    }
    return out;
  }

  LayoutEngine get _engine => LayoutEngine((k, c) => _assets?.metrics(k, c));

  // ------------------------------------------------------------------ ساختار صفحه

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(appBar: AppBar(title: const Text('طراحی')), body: const Center(child: CircularProgressIndicator()));
    }
    final g = widget.garment;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _save(quiet: true)) nav.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('طراحی لباس ${faDigits(g.code)} — ${d.modelName.isEmpty ? g.modelName : d.modelName}'),
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Center(child: StatusChip(DesignStatus.label(d.status))),
            ),
            IconButton(
              tooltip: 'بازخوانی پوشه‌های تصاویر',
              onPressed: () async {
                _assets?.rescan();
                await _preload();
                if (mounted) setState(() => _paintTick++);
              },
              icon: const Icon(Icons.refresh),
            ),
            TextButton.icon(
              onPressed: _dirty ? () => _save() : null,
              icon: const Icon(Icons.save_outlined),
              label: const Text('ذخیره'),
            ),
          ],
        ),
        body: Row(children: [
          SizedBox(width: 190, child: _stageList()),
          const VerticalDivider(width: 1),
          SizedBox(
            width: 520,
            // دکمه‌های مرحلهٔ قبل/بعد پایین صفحه سنجاق‌اند و همیشه دیده می‌شوند
            child: Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.all(12), children: [
                  Text(d.stage.label, style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  ..._editor(),
                  const SizedBox(height: 12),
                ]),
              ),
              const Divider(height: 1),
              Padding(padding: const EdgeInsets.all(10), child: _navButtons()),
            ]),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: _preview()),
        ]),
      ),
    );
  }

  Widget _stageList() {
    return ListView(children: [
      for (final s in DesignStage.values)
        ListTile(
          dense: true,
          selected: s == d.stage,
          // تم تاریک: عنوان همیشه سفید می‌ماند و مرحلهٔ انتخاب‌شده فقط کادر طلایی می‌گیرد
          selectedColor: Ui.dark ? Colors.white : null,
          selectedTileColor: Ui.dark ? Colors.transparent : Theme.of(context).colorScheme.primaryContainer,
          shape: Ui.dark && s == d.stage
              ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: const BorderSide(color: Ui.gold, width: 2))
              : null,
          leading: CircleAvatar(radius: 12, child: Text(faDigits(s.index + 1), style: const TextStyle(fontSize: 11))),
          title: Text(s.label),
          subtitle: DesignerLogic.stageDesigned(d, s) ? null : const Text('فقط توضیحات', style: TextStyle(fontSize: 11)),
          onTap: () => _goto(s),
        ),
    ]);
  }

  Widget _navButtons() {
    final i = d.stage.index;
    return Row(children: [
      if (i > 0)
        OutlinedButton.icon(
          onPressed: () => _goto(DesignStage.values[i - 1]),
          icon: const Icon(Icons.arrow_forward),
          label: const Text('مرحلهٔ قبل'),
        ),
      const Spacer(),
      if (i < DesignStage.values.length - 1)
        FilledButton.icon(
          onPressed: () => _goto(DesignStage.values[i + 1]),
          icon: const Icon(Icons.arrow_back),
          label: const Text('مرحلهٔ بعد'),
        ),
    ]);
  }

  List<Widget> _editor() {
    if (!DesignerLogic.stageDesigned(d, d.stage)) return _notesOnly();
    switch (d.stage) {
      case DesignStage.sizes:
        return _sizesEditor();
      case DesignStage.tappe:
        return _tappeEditor();
      case DesignStage.model:
        return _modelEditor();
      case DesignStage.sleeve:
        return _stackEditor(d.sleeve, isSleeve: true);
      case DesignStage.pants:
        return _stackEditor(d.pants, isPants: true);
      case DesignStage.jig:
        return _jigEditor();
      case DesignStage.trim:
        return _trimEditor(d.frontTrim, front: true);
      case DesignStage.pendol:
        return _pendolEditor();
      case DesignStage.back:
        return _backEditor();
      case DesignStage.tak:
        return _stackEditor(d.tak, isTak: true);
      case DesignStage.scarf:
        return _scarfEditor();
      case DesignStage.review:
        return _reviewEditor();
    }
  }

  List<Widget> _notesOnly() => [
        const Text('در چاپ دستی فقط آستین طراحی می‌شود. توضیحات این بخش را بنویسید.'),
        const SizedBox(height: 8),
        TextValueField(
          key: ValueKey('note-${d.stage.name}'),
          label: 'توضیحات ${d.stage.label}',
          value: d.notes[d.stage.name] ?? '',
          ltr: false,
          maxLines: 6,
          onChanged: (v) => _changed(() => d.notes[d.stage.name] = v),
        ),
      ];

  // ------------------------------------------------------------------ ۱. اندازه‌ها

  Widget _sizeGroup(String title, Widget w1, Widget w2) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
          decoration: BoxDecoration(border: Border.all(color: Ui.line), borderRadius: BorderRadius.circular(10)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Row(children: [Expanded(child: w1), const SizedBox(width: 4), Expanded(child: w2)]),
          ]),
        ),
      );

  /// ثبت تغییر در مشخصات سفارش همین لباس (فوری، برش، یادداشت) و محاسبهٔ دوبارهٔ قیمت
  void _garmentChanged(void Function() f) {
    final g = widget.garment;
    f();
    final m = _models.where((e) => e.id == g.modelId).firstOrNull;
    final st = widget.state.settings;
    if (m != null) g.unitPrice = g.urgent ? m.urgentPrice : m.normalPrice;
    g.optionsPrice = (g.scarf ? st.scarfPrice : 0) + (g.jantak ? st.jantakPrice : 0) + (g.cutting ? st.cuttingPrice : 0);
    _changed();
    widget.state.db.saveDraft(widget.invoice).catchError((_) {});
  }

  List<Widget> _sizesEditor() {
    final s = d.sizes;
    final g = widget.garment;
    final range = s.hasBody ? SizeRules.rangeFor(_settings.ranges, s.bodyLengthCm) : null;
    void upd(void Function() f) => _changed(() {
          f();
          DesignerLogic.applySizes(d, _settings);
        });
    final errors = s.hasBody ? SizeRules.validate(s) : const <String>[];
    const bold = TextStyle(fontWeight: FontWeight.bold);
    return [
      const Text('اندازه‌ها به سانتی‌متر', style: bold),
      const SizedBox(height: 6),
      Row(children: [
        for (final f in [
          ('عرض بدن', s.bodyWidthCm, (double v) => s.bodyWidthCm = v),
          ('طول بدن', s.bodyLengthCm, (double v) => s.bodyLengthCm = v),
          ('عرض پندول', s.pocketWidthCm, (double v) => s.pocketWidthCm = v),
          ('طول پندول', s.pocketLengthCm, (double v) => s.pocketLengthCm = v),
        ])
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: NumField(key: ValueKey('sz-${f.$1}'), label: f.$1, value: f.$2, width: 100, onChanged: (v) => upd(() => f.$3(v))),
            ),
          ),
      ]),
      const SizedBox(height: 14),
      const Text('اندازه‌های پیشنهادی جیگ و یقه — قابل تغییر', style: bold),
      const SizedBox(height: 6),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _sizeGroup(
          'جیگ',
          NumField(key: const ValueKey('jw'), label: 'عرض', value: s.jigWidthCm, width: 80,
              onChanged: (v) => upd(() {
                    s.autoJig = false;
                    s.jigWidthCm = v;
                  })),
          NumField(key: const ValueKey('jl'), label: 'طول', value: s.jigLengthCm, width: 80,
              onChanged: (v) => upd(() {
                    s.autoJig = false;
                    s.jigLengthCm = v;
                  })),
        ),
        _sizeGroup(
          'یقه جلو',
          NumField(key: const ValueKey('cw'), label: 'عرض', value: s.collarWidthCm, width: 80,
              onChanged: (v) => upd(() {
                    s.autoCollar = false;
                    s.collarWidthCm = v;
                    s.collarLengthCm = SizeRules.round1(SizeRules.collarDepthFor(v));
                  })),
          NumField(key: const ValueKey('cl'), label: 'طول', value: s.collarLengthCm, width: 80,
              onChanged: (v) => upd(() {
                    s.autoCollar = false;
                    s.collarLengthCm = v;
                  })),
        ),
        _sizeGroup(
          'یقه پشت',
          NumField(key: const ValueKey('bcw'), label: 'عرض', value: d.backCollarWidthEff, width: 80,
              onChanged: (v) => upd(() {
                    s.autoCollar = false;
                    s.backCollarWidthCm = v;
                  })),
          NumField(key: const ValueKey('bcl'), label: 'طول', value: d.backCollarDepthEff, width: 80,
              onChanged: (v) => upd(() {
                    s.autoCollar = false;
                    s.backCollarLengthCm = v;
                  })),
        ),
      ]),
      if (!s.autoJig || !s.autoCollar)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => upd(() {
              s.autoJig = true;
              s.autoCollar = true;
            }),
            icon: const Icon(Icons.auto_fix_high, size: 16),
            label: const Text('بازگشت به اندازه‌های پیشنهادی'),
          ),
        ),
      if (s.hasBody)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'ارتفاع لباس: ${faDigits(fmtNum(s.bodyLengthCm))} · کسر خودکار: ${faDigits(fmtNum(SizeRules.jigTopMarginCm))} · '
            'ارتفاع طراحی: ${faDigits(fmtNum(s.bodyLengthCm - SizeRules.jigTopMarginCm))}',
            style: bold,
          ),
        ),
      if (range != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'رنج طول ${faDigits(fmtNum(range.minBodyLengthCm))} تا ${faDigits(fmtNum(range.maxBodyLengthCm))}: '
            'آستین ${faDigits(fmtNum(range.sleeveWidthCm))}×${faDigits(fmtNum(range.sleeveLengthCm))}، '
            'شلوار ${faDigits(fmtNum(range.pantsWidthCm))}×${faDigits(fmtNum(range.pantsLengthCm))}، '
            'تک ${faDigits(fmtNum(range.takWidthCm))}×${faDigits(fmtNum(range.takLengthCm))}',
            style:  TextStyle(color: Ui.muted, fontSize: 12),
          ),
        ),
      const Divider(height: 28),
      const Text('مشخصات سفارش این لباس', style: bold),
      const SizedBox(height: 8),
      DropdownButtonFormField<String>(
        value: _printTypes.any((p) => p.id == s.printTypeId) ? s.printTypeId : null,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'نوع چاپ'),
        items: [
          for (final p in _printTypes) DropdownMenuItem(value: p.id, child: Text(p.name)),
        ],
        onChanged: (id) {
          final p = _printTypes.firstWhere((e) => e.id == id);
          s.printTypeId = p.id;
          s.printTypeName = p.name;
          s.computerPrint = _settings.isComputer(p.id, p.name);
          _garmentChanged(() {
            g.printTypeId = p.id;
            g.printTypeName = p.name;
            g.printExtra = p.extraPrice;
          });
        },
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.trailing,
        title: const Text('سفارش فوری'),
        value: g.urgent,
        onChanged: (v) => _garmentChanged(() => g.urgent = v ?? false),
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.trailing,
        title: const Text('برش لباس'),
        value: g.cutting,
        onChanged: (v) => _garmentChanged(() => g.cutting = v ?? false),
      ),
      TextValueField(
        key: const ValueKey('g-note'),
        label: 'یادداشت لباس',
        value: g.note,
        ltr: false,
        maxLines: 2,
        onChanged: (v) => _garmentChanged(() => g.note = v),
      ),
      const SizedBox(height: 8),
      Text('مبلغ این لباس: ${money(g.total)}', style: bold),
      for (final e in errors) Text('• $e', style: const TextStyle(color: Colors.red)),
    ];
  }

  // ------------------------------------------------------------------ ۲. تپه

  List<Widget> _tappeEditor() {
    final t = d.tappe;
    void upd(void Function() f) => _changed(() {
          final old = t.code;
          f();
          DesignerLogic.syncTappe(d, _settings);
          if (t.code != old) DesignerLogic.onTappeCodeChanged(d, old);
        });
    final path = _assets?.pathFor(AssetKind.tappe, t.code);
    return [
      StageSection(title: 'کد تپه', children: [
        TextValueField(key: const ValueKey('tappe'), label: 'کد تپه', value: t.code, width: 160, onChanged: (v) => upd(() => t.code = v)),
        const SizedBox(height: 8),
        TextValueField(key: const ValueKey('note-tappe'), label: 'توضیحات تپه (در فاکتور)', value: d.notes['tappe'] ?? '', ltr: false,
            onChanged: (v) => _changed(() => d.notes['tappe'] = v)),
        const SizedBox(height: 8),
        Container(
          height: 180,
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: Colors.black12)),
          alignment: Alignment.center,
          child: path == null
              ? Text(t.code.isEmpty ? 'کد تپه را وارد کنید' : 'تصویر «${t.code}» در پوشهٔ تپه‌ها پیدا نشد',
                  style: const TextStyle(color: Colors.black54))
              : Image.file(File(path), fit: BoxFit.contain),
        ),
      ]),
      StageSection(title: 'جان‌تک', children: [
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('جان‌تک دارد'),
          value: t.janTak,
          onChanged: (v) => upd(() => t.janTak = v ?? false),
        ),
        if (t.janTak)
          wrapFields([
            TextValueField(key: const ValueKey('jtc'), label: 'کد جان‌تک', value: t.janTakCode, width: 120,
                onChanged: (v) => upd(() => t.janTakCode = v)),
            SizedBox(width: 160, child: _moneyField('مبلغ جان‌تک', t.janTakFee, (v) => upd(() => t.janTakFee = v))),
          ]),
        TextValueField(key: const ValueKey('jtn'), label: 'توضیحات جان‌تک', value: t.janTakNote, ltr: false,
            onChanged: (v) => _changed(() => t.janTakNote = v)),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('سرکوپگ'),
          value: t.sarkopag,
          onChanged: (v) => _changed(() => t.sarkopag = v ?? false),
        ),
      ]),
      StageSection(title: 'ول', children: [
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('ول دارد'),
          value: t.vol,
          onChanged: (v) => upd(() => t.vol = v ?? false),
        ),
        if (t.vol)
          wrapFields([
            TextValueField(key: const ValueKey('vc'), label: 'کد ول', value: t.volCode, width: 120,
                onChanged: (v) => upd(() => t.volCode = v)),
            SizedBox(width: 160, child: _moneyField('مبلغ ول', t.volFee, (v) => upd(() => t.volFee = v))),
            SizedBox(width: 160, child: _moneyField('مبلغ اضافه ول', t.volExtraFee, (v) => upd(() => t.volExtraFee = v))),
          ]),
      ]),
    ];
  }

  Widget _moneyField(String label, int value, ValueChanged<int> onChanged) => NumField(
        key: ValueKey('money-$label'),
        label: label,
        suffix: 'تومان',
        value: value.toDouble(),
        width: 160,
        onChanged: (v) => onChanged(v.round()),
      );

  // ------------------------------------------------------------------ ۳. مدل

  List<Widget> _modelEditor() {
    final p = _preset;
    final current = _models.where((m) => m.id == d.modelId).firstOrNull;
    return [
      StageSection(title: 'توضیحات (در فاکتور)', children: [
        TextValueField(key: const ValueKey('note-model'), label: 'توضیحات مدل', value: d.notes['model'] ?? '', ltr: false,
            onChanged: (v) => _changed(() => d.notes['model'] = v)),
      ]),
      StageSection(
        title: 'انتخاب مدل',
        actions: [
          if (current != null)
            TextButton.icon(
              onPressed: () => _editPreset(current),
              icon: const Icon(Icons.tune),
              label: const Text('تعریف ابزارهای مدل'),
            ),
        ],
        children: [
          DropdownButtonFormField<DesignCategory>(
            key: ValueKey('cat-${_pickCat?.key}'),
            value: _pickCat,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'دسته مدل'),
            items: [for (final c in DesignCategory.values) DropdownMenuItem(value: c, child: Text(c.label))],
            onChanged: (c) => setState(() => _pickCat = c),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            key: ValueKey('model-${_pickCat?.key}-${current?.id}'),
            value: current != null && _modelCats[current.id] == _pickCat ? current.id : null,
            isExpanded: true,
            decoration: InputDecoration(labelText: _pickCat == null ? 'ابتدا دسته را انتخاب کنید' : 'مدل'),
            items: [
              for (final m in _models)
                if (_pickCat != null && _modelCats[m.id] == _pickCat)
                  DropdownMenuItem(value: m.id, child: Text('${faDigits(m.code)} — ${m.name}')),
            ],
            onChanged: (id) async {
              final m = _models.firstWhere((e) => e.id == id);
              final preset = await _store.preset(m.id, hint: m.name);
              _modelCats[m.id] = preset.category;
              _changed(() {
                d.modelId = m.id;
                d.modelCode = m.code;
                d.modelName = m.name;
                d.variableCodes = [];
                _preset = preset;
                DesignerLogic.applyModel(d, preset);
                DesignerLogic.takFromSleeve(d);
              });
            },
          ),
          if (p != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('دسته: ${p.category.label} — ${faDigits(p.sleeveSlots.length)} ابزار آستین، '
                  '${faDigits(p.variableRefs.length)} متغیر',
                  style:  TextStyle(color: Ui.muted)),
            ),
        ],
      ),
      if (p != null)
        StageSection(title: 'ابزارهای ثابت مدل (${faDigits(p.fixedDefs.length)} ابزار)', children: [
          Text(p.fixedDefs.isEmpty
              ? 'این مدل ابزار ثابت ندارد. تعداد را در «تعریف ابزارهای مدل» تغییر دهید.'
              : 'این ابزارها در همهٔ سفارش‌های این مدل ثابت‌اند و در آستین طبق ترتیب تعریف مدل (با تکرار) قرار می‌گیرند.',
              style:  TextStyle(color: Ui.muted)),
          const SizedBox(height: 8),
          wrapFields([
            for (var i = 0; i < p.fixedDefs.length; i++)
              TextValueField(
                key: ValueKey('fixed-$i-${p.fixedDefs[i].name}-${d.modelId}'),
                label: '${p.fixedDefs[i].name.isEmpty ? 'ابزار ثابت' : p.fixedDefs[i].name} (${faDigits(i + 1)})',
                value: p.fixedDefs[i].code,
                width: 150,
                onChanged: (v) {
                  p.fixedDefs[i].code = v.trim();
                  _store.savePreset(p);
                  _changed(() {
                    DesignerLogic.applyModel(d, p);
                    DesignerLogic.takFromSleeve(d);
                  });
                },
              ),
          ]),
        ]),
      if (p != null)
        StageSection(title: 'کجکول', children: [
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(p.kajkolCode.isEmpty ? 'کجکول' : 'کجکول (کد ${faDigits(p.kajkolCode)})'),
            subtitle: Text(p.kajkolCode.isEmpty
                ? 'کد کجکول این مدل در «تعریف ابزارهای مدل» وارد نشده است.'
                : 'با تیک، کجکول با فاصلهٔ صفر پشت هر ابزار طناب در همهٔ مراحل قرار می‌گیرد.'),
            value: d.kajkol,
            onChanged: p.kajkolCode.isEmpty
                ? null
                : (v) => _changed(() {
                      d.kajkol = v ?? false;
                      d.kajkolCode = p.kajkolCode;
                      DesignerLogic.applyModel(d, p);
                      DesignerLogic.takFromSleeve(d);
                    }),
          ),
        ]),
      if (p != null)
        StageSection(
          title: 'ابزارهای متغیر آستین (${faDigits(p.variableRefs.length)} ورودی)',
          children: [
            Text('بنوک: ${faDigits(p.bonookCount)} — رودک: ${p.hasRodok ? 'دارد' : 'ندارد'} — یک ورودی برای کپ. '
                'تعداد ورودی‌ها از «تعریف ابزارهای مدل» می‌آید و ترتیب آن‌ها همان ترتیب آستین است.',
                style:  TextStyle(color: Ui.muted)),
            const SizedBox(height: 8),
            for (var k = 0; k < p.variableRefs.length; k++) _variableField(p, k),
          ],
        ),
    ];
  }

  Widget _variableField(ModelPreset p, int k) {
    final ref = p.variableRefs[k];
    final slot = p.sleeveSlots.firstWhere((s) => s.ref == ref);
    while (d.variableCodes.length <= k) {
      d.variableCodes.add('');
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        SizedBox(width: 150, child: Text(p.refTitle(ref))),
        TextValueField(
          key: ValueKey('var-$k-$ref-${d.modelId}'),
          label: slot.code.isEmpty ? 'کد' : 'کد (پیش‌فرض ${slot.code})',
          value: d.variableCodes[k],
          width: 160,
          onChanged: (v) => _changed(() {
            d.variableCodes[k] = v;
            DesignerLogic.applyModel(d, p);
            DesignerLogic.takFromSleeve(d);
          }),
        ),
      ]),
    );
  }

  Future<void> _editPreset(GarmentModel m) async {
    final p = _preset ?? await _store.preset(m.id, hint: m.name);
    if (!mounted) return;
    final res = await showModelPresetDialog(context, preset: p, title: m.name, catalog: _settings.catalog);
    if (res == null) return;
    await _store.savePreset(res);
    final sameInputs = p.variableRefs.join(',') == res.variableRefs.join(',');
    _modelCats[m.id] = res.category;
    _changed(() {
      _pickCat = res.category;
      _preset = res;
      if (!sameInputs) d.variableCodes = [];
      DesignerLogic.applyModel(d, res);
      DesignerLogic.takFromSleeve(d);
    });
  }

  // ------------------------------------------------------------------ ۴، ۵، ۱۰. آستین، شلوار، تک

  List<Widget> _stackEditor(StackSection s, {bool isSleeve = false, bool isPants = false, bool isTak = false}) {
    void upd() => _changed(() {
          if (isSleeve) DesignerLogic.takFromSleeve(d);
        });
    return [
      StageSection(
        title: 'ابزارها (از پایین بوم به بالا)',
        actions: [
          if (isPants)
            TextButton.icon(
              onPressed: () => _changed(() => DesignerLogic.pantsFromSleeve(d)),
              icon: const Icon(Icons.download),
              label: const Text('ابزارهای آستین'),
            ),
          if (isTak)
            TextButton.icon(
              onPressed: () => _changed(() => DesignerLogic.takFromFrontDaman(d)),
              icon: const Icon(Icons.download),
              label: const Text('دامن جلو'),
            ),
          if (!isTak)
            FilterChip(
              label: const Text('تنظیمات تکمیلی'),
              selected: _advanced,
              onSelected: (v) => setState(() => _advanced = v),
            ),
        ],
        children: [
          wrapFields([
            NumField(label: 'عرض بوم', suffix: 'cm', value: s.widthCm, onChanged: (v) => _changed(() => s.widthCm = v)),
            NumField(label: 'طول بوم', suffix: 'cm', value: s.heightCm, onChanged: (v) => _changed(() => s.heightCm = v)),
          ]),
          const SizedBox(height: 8),
          RowsEditor(
            rows: s.rows,
            onChanged: upd,
            advanced: _advanced || isTak || isPants,
            selectedId: _selected,
            onSelect: (id) => setState(() => _selected = id),
            showRepeatGap: _advanced,
          ),
          CapCenterButtons(rows: s.rows, onChanged: upd),
        ],
      ),
      if (isTak)
         Text('جان‌تک و ول تک همیشه از تنظیمات آستین گرفته می‌شود.', style: TextStyle(color: Ui.muted))
      else ...[
        StageSection(
          title: 'جان‌تک',
          actions: [
            Switch(
              value: s.janTak.enabled,
              onChanged: d.tappe.janTak ? (v) => _changed(() => s.janTak.enabled = v) : null,
            ),
          ],
          children: [
            if (!d.tappe.janTak)
               Text('برای فعال شدن، در مرحلهٔ تپه تیک جان‌تک را بزنید.', style: TextStyle(color: Ui.muted))
            else if (s.janTak.enabled)
              JanTakEditor(config: s.janTak, onChanged: upd),
            if (s.janTak.enabled)  Text('روی بوم می‌توانید گروه جان‌تک را با کشیدن افقی جابه‌جا کنید.',
                style: TextStyle(color: Ui.muted, fontSize: 12)),
          ],
        ),
        StageSection(
          title: 'ول',
          actions: [
            Switch(value: s.vol.enabled, onChanged: d.tappe.vol ? (v) => _changed(() => s.vol.enabled = v) : null),
          ],
          children: [
            if (!d.tappe.vol)
               Text('برای فعال شدن، در مرحلهٔ تپه تیک ول را بزنید.', style: TextStyle(color: Ui.muted))
            else if (s.vol.enabled)
              VolEditor(config: s.vol, onChanged: upd),
          ],
        ),
      ],
    ];
  }

  // ------------------------------------------------------------------ ۶. جیگ

  /// کودوک پایین و بالای جیگ (مثل mahroch order)
  Widget _kodokSection(JigConfig j) {
    void adjust(double dMm) => _changed(() {
          j.kodokAuto = false;
          if (j.kodokLower) j.kodokLowerMm = (j.kodokLowerMm + dMm).clamp(1, 500).toDouble();
          if (j.kodokUpper) j.kodokUpperMm = (j.kodokUpperMm + dMm).clamp(1, 500).toDouble();
        });
    return StageSection(
      title: 'کودوک',
      actions: [Switch(value: j.kodokEnabled, onChanged: (v) => _changed(() => j.kodokEnabled = v))],
      children: [
        if (!j.kodokEnabled)
           Text('برای ساخت کودوک گوشه‌های زیح، کودوک را روشن کنید.', style: TextStyle(color: Ui.muted))
        else ...[
          wrapFields([
            FilterChip(
                label: const Text('کودوک پایین'), selected: j.kodokLower, onSelected: (v) => _changed(() => j.kodokLower = v)),
            NumField(label: 'اندازه کودوک پایین', value: j.kodokLowerMm, width: 150, enabled: j.kodokLower && !j.kodokAuto,
                onChanged: (v) => _changed(() => j.kodokLowerMm = v)),
            FilterChip(
                label: const Text('کودوک بالا'), selected: j.kodokUpper, onSelected: (v) => _changed(() => j.kodokUpper = v)),
            NumField(label: 'اندازه کودوک بالا', value: j.kodokUpperMm, width: 150, enabled: j.kodokUpper && !j.kodokAuto,
                onChanged: (v) => _changed(() => j.kodokUpperMm = v)),
            IconButton.outlined(tooltip: 'کوچک‌تر کردن قاب کودوک؛ یک میلی‌متر', onPressed: () => adjust(-1), icon: const Icon(Icons.remove)),
            IconButton.outlined(tooltip: 'بزرگ‌تر کردن قاب کودوک؛ یک میلی‌متر', onPressed: () => adjust(1), icon: const Icon(Icons.add)),
            FilterChip(
                label: const Text('اندازه خودکار دور تپه'), selected: j.kodokAuto, onSelected: (v) => _changed(() => j.kodokAuto = v)),
          ]),
          const SizedBox(height: 8),
          wrapFields([
            TextValueField(key: const ValueKey('kodokTool'), label: 'ابزار ساخت کودوک', value: j.kodokToolCode, width: 160,
                onChanged: (v) => _changed(() => j.kodokToolCode = v)),
            NumField(label: 'تعداد حلقه‌های ابزار کودوک (۰ = خودکار)', value: j.kodokToolCount.toDouble(), width: 250, step: 1,
                onChanged: (v) => _changed(() => j.kodokToolCount = v.round().clamp(0, 50))),
            TextValueField(key: const ValueKey('kodokCode'), label: 'کد تپه وسط کودوک', value: j.kodokCode, width: 160,
                onChanged: (v) => _changed(() => j.kodokCode = v)),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('حالت عادی')),
                ButtonSegment(value: true, label: Text('چرخش ۴۵ درجه')),
              ],
              selected: {j.kodokRotated45},
              onSelectionChanged: (v) => _changed(() => j.kodokRotated45 = v.first),
            ),
          ]),
          const SizedBox(height: 8),
          Builder(builder: (context) {
            final rows = [for (final e in j.edgeRows) if (e.enabled) e];
            String refLabel(int i) => 'ابزار ${i + 1}${rows[i].code.trim().isEmpty ? '' : ' (${rows[i].code})'}';
            Widget pick(String title, String refId, String cornerId, void Function(String, String) set) {
              final sel = rows.any((e) => e.id == refId) ? refId : (rows.isEmpty ? null : rows.first.id);
              return Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(title),
                DropdownButton<String>(
                  value: sel,
                  hint: const Text('ابزار مرجع'),
                  items: [for (var i = 0; i < rows.length; i++) DropdownMenuItem(value: rows[i].id, child: Text(refLabel(i)))],
                  onChanged: (v) => _changed(() => set(v ?? '', cornerId)),
                ),
                DropdownButton<String>(
                  value: ToolCorner.fromId(cornerId, ToolCorner.brIn).id,
                  items: [for (final c in ToolCorner.values) DropdownMenuItem(value: c.id, child: Text(c.label))],
                  onChanged: (v) => _changed(() => set(sel ?? '', v ?? cornerId)),
                ),
              ]);
            }

            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (j.kodokLower)
                pick('کودوک پایین بعد از:', j.kodokLowerRef, j.kodokLowerCorner, (r, c) {
                  j.kodokLowerRef = r;
                  j.kodokLowerCorner = c;
                }),
              if (j.kodokUpper)
                pick('کودوک بالا بعد از:', j.kodokUpperRef, j.kodokUpperCorner, (r, c) {
                  j.kodokUpperRef = r;
                  j.kodokUpperCorner = c;
                }),
              const SizedBox(height: 6),
              NumField(label: 'تعداد ابزارهای دورپیچ کودوک', value: j.kodokWrapCount.toDouble(), width: 200, step: 1,
                  onChanged: (v) => _changed(() => j.kodokWrapCount = v.round().clamp(1, 20))),
            ]);
          }),
          const SizedBox(height: 6),
           Text('کودوک دقیقاً روی گوشهٔ هندسی انتخاب‌شدهٔ ابزار مرجع می‌نشیند و با تغییر اندازه یا ضخامت ابزارها خودکار جابه‌جا می‌شود؛ ابزارهای بعدی دو ضلع آزاد آن را دنبال می‌کنند و به ابزار قرینه برمی‌گردند. ابزارهای باقی‌مانده لایه‌های داخل کودوک‌اند.\nلایه‌های دور کودوک از ابزارهای کنار زیح ساخته می‌شوند (تا جایی که فضا باشد) و وسط آن تپهٔ کودوک است.',
              style: TextStyle(color: Ui.muted, fontSize: 12)),
        ],
      ],
    );
  }

  List<Widget> _jigEditor() {
    final j = d.jig;
    return [
      StageSection(title: 'تویی و ابزار وسط', children: [
        wrapFields([
          TextValueField(key: const ValueKey('tahi'), label: 'کد تویی', value: j.tahiCode, width: 120,
              onChanged: (v) => _changed(() => j.tahiCode = v)),
          TextValueField(key: const ValueKey('jc'), label: 'تپه اصلی (ابزار وسط زیح)', value: j.centerCode, width: 190,
              onChanged: (v) => _changed(() => j.centerCode = v)),
          NumField(label: 'فاصلهٔ عمودی تپه‌ها (همهٔ ردیف‌ها)', value: j.tappe1GapMm, width: 190, step: 1,
              sliderMin: 0, sliderMax: 50,
              onChanged: (v) => _changed(() => j.tappe1GapMm = v)),
          TextValueField(key: const ValueKey('jc2'), label: 'تپهٔ دوم (متحرک)', value: j.tappe2Code, width: 150,
              onChanged: (v) => _changed(() => j.tappe2Code = v)),
          NumField(label: 'فاصلهٔ افقی ردیف‌ها', value: j.tappe2OffsetXMm, width: 150, step: 1,
              sliderMin: 0, sliderMax: 150,
              onChanged: (v) => _changed(() => j.tappe2OffsetXMm = v)),
          NumField(label: 'شروع تویی از بالای جیگ', suffix: 'cm', value: j.tahiTopCm, width: 150, step: 0.5,
              onChanged: (v) => _changed(() => j.tahiTopCm = v)),
          NumField(label: 'تویی از کف جیگ (از ابتدای ابزار ۱ کنار زیح)', value: j.tahiBottomGapMm, width: 230, step: 1,
              onChanged: (v) => _changed(() => j.tahiBottomGapMm = v)),
          NumField(label: 'ابزارهای کنار تویی از کف جیگ (از ابتدای ابزار ۱ کنار زیح)', value: j.sideBottomGapMm, width: 300, step: 1,
              onChanged: (v) => _changed(() => j.sideBottomGapMm = v)),
          NumField(label: 'طول خم پایین ابزارهای کنار تویی (۰ = تا انتها)', suffix: 'cm', value: j.sideBendCm, width: 250, step: 0.5,
              sliderMin: 0, sliderMax: 40,
              onChanged: (v) => _changed(() => j.sideBendCm = v)),
        ]),
      ]),
      _kodokSection(j),
      StageSection(
        title: 'ابزارهای کنار تویی (از اول آستین)',
        actions: [
          TextButton.icon(
            onPressed: _preset == null ? null : () => _changed(() => DesignerLogic.jigFromSleeve(d, _preset!)),
            icon: const Icon(Icons.download),
            label: const Text('دریافت از آستین'),
          ),
        ],
        children: [
          RowsEditor(rows: j.tahiSideRows, onChanged: () => _changed(), advanced: true, allowCap: false,
              selectedId: _selected, onSelect: (id) => setState(() => _selected = id)),
        ],
      ),
      StageSection(title: 'ابزارهای کنار زیح (از آخر آستین، بدون کپ)', children: [
        RowsEditor(rows: j.edgeRows, onChanged: () => _changed(), advanced: true, allowCap: false,
            selectedId: _selected, onSelect: (id) => setState(() => _selected = id)),
      ]),
    ];
  }

  // ------------------------------------------------------------------ ۷. رکب و دامن

  /// جابه‌جایی عمودی رکب جلو و پشت قفل است
  void _setRekabTop(double v) {
    d.frontTrim.rekab.topOffsetMm = v;
    d.backTrim.rekab.topOffsetMm = v;
  }

  List<Widget> _trimEditor(BodyTrim t, {required bool front}) {
    final rk = t.rekab;
    return [
      if (front)
        StageSection(title: 'توضیحات (در فاکتور)', children: [
          TextValueField(key: const ValueKey('note-rekab'), label: 'توضیحات رکب', value: d.notes['rekab'] ?? '', ltr: false,
              onChanged: (v) => _changed(() => d.notes['rekab'] = v)),
          const SizedBox(height: 8),
          TextValueField(key: const ValueKey('note-daman'), label: 'توضیحات دامن', value: d.notes['daman'] ?? '', ltr: false,
              onChanged: (v) => _changed(() => d.notes['daman'] = v)),
        ]),
      StageSection(title: 'دامن (ابزارها افقی، از کف به بالا)', children: [
        NumField(label: 'فاصله از کف', value: t.damanFloorMm, width: 120, step: 1,
            onChanged: (v) => _changed(() => t.damanFloorMm = v)),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilterChip(
            label: const Text('تنظیمات تکمیلی'),
            selected: _advDaman,
            onSelected: (v) => setState(() => _advDaman = v),
          ),
        ),
        const SizedBox(height: 8),
        RowsEditor(rows: t.daman, onChanged: () => _changed(), advanced: true,
            maxRows: _preset?.damanToolCount == null ? 12 : 12,
            allowMirror: true,
            showRepeatGap: _advDaman,
            selectedId: _selected, onSelect: (id) => setState(() => _selected = id)),
        CapCenterButtons(rows: t.daman, onChanged: () => _changed()),
      ]),
      StageSection(title: 'رکب (ابزارها عمودی، از کنار زیح به بیرون؛ چپ و راست قرینه)', children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilterChip(
            label: const Text('تنظیمات تکمیلی'),
            selected: _advRekab,
            onSelected: (v) => setState(() => _advRekab = v),
          ),
        ),
        const SizedBox(height: 8),
        RowsEditor(rows: rk.rows, onChanged: () => _changed(), advanced: true, allowCap: false, showSource: true,
            gapLabel: 'فاصله افقی', maxRows: 12,
            showRepeatGap: _advRekab, repeatGapLabel: 'فاصله عمودی',
            allowMirror: true,
            selectedId: _selected, onSelect: (id) => setState(() => _selected = id)),
        const SizedBox(height: 8),
        wrapFields([
          NumField(label: 'فاصله افقی رکب (فاصلهٔ دو نوار رکب از هم)', value: rk.innerOffsetMm, step: 5, width: 110,
              sliderMin: 0, sliderMax: 600,
              onChanged: (v) => _changed(() => rk.innerOffsetMm = v)),
          NumField(label: 'شروع نقش (بالا/پایین)', value: rk.topOffsetMm, allowNegative: true, step: 5, width: 110,
              sliderMin: -300, sliderMax: 300,
              onChanged: (v) => _changed(() => _setRekabTop(v))),
          NumField(label: 'فاصله از کپ', value: rk.capGapMm, allowNegative: true, step: 1, width: 110,
              sliderMin: -50, sliderMax: 200,
              onChanged: (v) => _changed(() => rk.capGapMm = v)),
        ]),
         Text('جابه‌جایی عمودی رکب جلو و پشت با هم قفل است. روی بوم نوار رکب را با کشیدن عمودی بالا و پایین ببرید.',
            style: TextStyle(color: Ui.muted, fontSize: 12)),
      ]),
    ];
  }

  // ------------------------------------------------------------------ ۸. پندول

  List<Widget> _pendolEditor() {
    final p = d.pendol;
    return [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('پندول (جیب جلو) دارد'),
        value: p.enabled,
        onChanged: (v) => _changed(() => p.enabled = v),
      ),
      if (p.enabled) ...[
        StageSection(title: 'اندازه', children: [
          wrapFields([
            NumField(label: 'عرض جیب', suffix: 'cm', value: d.sizes.pocketWidthCm, step: 0.5,
                sliderMin: 6, sliderMax: 40,
                onChanged: (v) => _changed(() => d.sizes.pocketWidthCm = v)),
            NumField(label: 'ارتفاع جیب (مربع + مثلث)', suffix: 'cm', value: d.sizes.pocketLengthCm, step: 0.5,
                sliderMin: 10, sliderMax: 60,
                onChanged: (v) => _changed(() => d.sizes.pocketLengthCm = v)),
            NumField(label: 'ارتفاع مثلث', suffix: 'cm', value: p.triangleHeightCm, step: 0.5,
                sliderMin: 0, sliderMax: 25,
                onChanged: (v) => _changed(() => p.triangleHeightCm = v)),
            NumField(label: 'فاصله از کف', suffix: 'cm', value: p.floorCm, step: 0.5,
                onChanged: (v) => _changed(() => p.floorCm = v)),
          ]),
        ]),
        StageSection(
          title: 'ابزارهای پندول (دور مربع و مثلث، از لبه به داخل)',
          actions: [
            if (_preset != null)
              TextButton.icon(
                onPressed: () => _changed(() {
                  p.auto = true;
                  DesignerLogic.pendolFromModel(d, _preset!, kodokDefaults: true);
                }),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('دریافت از مدل و آستین'),
              ),
          ],
          children: [
          Text(
              p.auto
                  ? 'ترتیب ابزارها از تعریف مدل می‌آید و فاصله‌ها از فاصلهٔ ابزارهای آستین پیروی می‌کند. با ویرایش دستی، این هماهنگی خاموش می‌شود.'
                  : 'ویرایش دستی فعال است؛ با «دریافت از مدل و آستین» دوباره از مدل ساخته می‌شود.',
              style:  TextStyle(color: Ui.muted, fontSize: 12)),
          const SizedBox(height: 6),
          // سه مدل جیب: با زدن هر کدام، ابزارها و ترتیبی که در تعریف مدل برایش مشخص شده وارد می‌شود
          Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            for (final e in PendolEnding.values)
              ChoiceChip(
                label: Text(e.label),
                selected: p.ending == e,
                onSelected: _preset == null || !_preset!.styleOf(e).enabled
                    ? null
                    : (_) => _changed(() {
                          p.ending = e;
                          p.auto = true;
                          DesignerLogic.pendolFromModel(d, _preset!, kodokDefaults: true, ending: e);
                        }),
              ),
          ]),
          if (_preset != null && PendolEnding.values.any((e) => !_preset!.styleOf(e).enabled))
             Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text('مدل‌های جیبی که در تعریف مدل خاموش‌اند قابل انتخاب نیستند.',
                  style: TextStyle(color: Ui.muted, fontSize: 12)),
            ),
          const SizedBox(height: 6),
          RowsEditor(rows: p.rows, onChanged: () => _changed(() => p.auto = false), advanced: true, allowCap: false, showSource: true,
              selectedId: _selected, onSelect: (id) => setState(() => _selected = id)),
        ]),
        StageSection(title: 'مثلث پندول (قطعهٔ جدا روی مربع)', children: [
           Text('مثلث همان ترتیب ابزارهای مربع را دارد و روی لبهٔ بالای مربع می‌نشیند.',
              style: TextStyle(color: Ui.muted, fontSize: 12)),
          TextValueField(key: const ValueKey('ptri'), label: 'کد الگوی مثلث (پوشهٔ تپه‌ها)', value: p.triangleCode, width: 160,
              onChanged: (v) => _changed(() => p.triangleCode = v)),
        ]),
        StageSection(title: 'کودوک و انتها', children: [
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('بدون کودوک (بدون کودوک و بدون خط جداکننده)'),
            value: p.noKodok,
            onChanged: (v) => _changed(() => p.noKodok = v ?? false),
          ),
          wrapFields([
            SizedBox(
              width: 210,
              child: DropdownButtonFormField<String>(
                key: ValueKey('kafter-${p.rows.length}-${p.kodokAfterId}'),
                value: p.rows.any((r) => r.id == p.kodokAfterId) ? p.kodokAfterId : '',
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'کودوک بعد از ابزار'),
                items: [
                  const DropdownMenuItem(value: '', child: Text('آخرین ابزار')),
                  for (var i = 0; i < p.rows.length; i++)
                    DropdownMenuItem(
                        value: p.rows[i].id,
                        child: Text('ابزار ${faDigits(i + 1)}${p.rows[i].code.isEmpty ? '' : ' (${faDigits(p.rows[i].code)})'}')),
                ],
                onChanged: (v) => _changed(() => p.kodokAfterId = v ?? ''),
              ),
            ),
            TextValueField(key: const ValueKey('kodokTool'), label: 'ابزار ساخت کودوک', value: p.kodokToolCode, width: 130,
                onChanged: (v) => _changed(() => p.kodokToolCode = v)),
            NumField(label: 'تعداد ابزار دور کودوک (۰ = خودکار)', value: p.kodokToolCount.toDouble(), step: 1, width: 150,
                onChanged: (v) => _changed(() => p.kodokToolCount = v.round().clamp(0, 20))),
            TextValueField(key: const ValueKey('kodok'), label: 'تپهٔ وسط کودوک', value: p.kodokCode, width: 120,
                onChanged: (v) => _changed(() => p.kodokCode = v)),
            NumField(label: 'تعداد کودوک', value: p.kodokCount.toDouble(), step: 1,
                onChanged: (v) => _changed(() => p.kodokCount = v.round().clamp(0, 20))),
            NumField(label: 'فاصله کودوک‌ها', value: p.kodokGapMm, allowNegative: true,
                onChanged: (v) => _changed(() => p.kodokGapMm = v)),
          ]),
           Text(
              'ابزارِ «کودوک بعد از آن» بین کودوک‌ها به‌صورت خط افقی از ابتدا تا انتهای کودوک می‌آید؛ مثلاً با ۳ کودوک، ۲ خط.',
              style: TextStyle(color: Ui.muted, fontSize: 12)),
          const SizedBox(height: 8),
          TextValueField(key: const ValueKey('pnote'), label: 'توضیحات پندول', value: p.note, ltr: false,
              onChanged: (v) => _changed(() => p.note = v)),
        ]),
      ],
    ];
  }

  // ------------------------------------------------------------------ ۹. پشت بدن

  List<Widget> _backEditor() {
    return [
      Row(children: [
        Expanded(
          child: NumField(label: 'عمق یقهٔ پشت', suffix: 'cm', value: d.backCollarDepthEff, step: 0.5,
              onChanged: (v) => _changed(() => d.sizes.backCollarLengthCm = v)),
        ),
        FilledButton.tonalIcon(
          onPressed: () => _changed(() => DesignerLogic.backFromFront(d)),
          icon: const Icon(Icons.download),
          label: const Text('رکب و دامن جلو'),
        ),
      ]),
      StageSection(
        title: 'ابزارهای کنار یقهٔ پشت',
        actions: [
          TextButton.icon(
            onPressed: () => _changed(() => DesignerLogic.backCollarFromFrontJig(d)),
            icon: const Icon(Icons.download),
            label: const Text('دریافت از کنار تویی جلو'),
          ),
        ],
        children: [
          RowsEditor(rows: d.backCollarRows, onChanged: () => _changed(), advanced: true, allowCap: false,
              selectedId: _selected, onSelect: (id) => setState(() => _selected = id)),
        ],
      ),
      const SizedBox(height: 8),
      ..._trimEditor(d.backTrim, front: false),
      StageSection(
        title: 'جان‌تک',
        actions: [
          Switch(
              value: d.backJanTak.enabled,
              onChanged: d.tappe.janTak ? (v) => _changed(() {
                    d.backJanTak.enabled = v;
                    if (v && d.backJanTak.code.isEmpty) d.backJanTak = d.sleeve.janTak.clone()..enabled = true;
                  }) : null),
        ],
        children: [if (d.backJanTak.enabled) JanTakEditor(config: d.backJanTak, onChanged: () => _changed())],
      ),
      StageSection(
        title: 'ول',
        actions: [
          Switch(
              value: d.backVol.enabled,
              onChanged: d.tappe.vol ? (v) => _changed(() {
                    d.backVol.enabled = v;
                    if (v && d.backVol.rows.every((r) => r.code.isEmpty)) d.backVol = d.sleeve.vol.clone()..enabled = true;
                  }) : null),
        ],
        children: [if (d.backVol.enabled) VolEditor(config: d.backVol, onChanged: () => _changed())],
      ),
    ];
  }

  // ------------------------------------------------------------------ ۱۱. روسری

  List<Widget> _scarfEditor() => [
        if (!widget.garment.scarf)
           Text('در فاکتور برای این لباس روسری انتخاب نشده است.', style: TextStyle(color: Ui.muted)),
        const SizedBox(height: 8),
        NumField(
          key: const ValueKey('scarf-count'),
          label: 'تعداد گل روسری',
          value: d.scarfFlowerCount.toDouble(),
          width: 140,
          step: 1,
          onChanged: (v) => _changed(() => d.scarfFlowerCount = v.round().clamp(0, 999)),
        ),
        const SizedBox(height: 8),
        TextValueField(key: const ValueKey('scarf'), label: 'توضیحات روسری', value: d.scarfNote, ltr: false, maxLines: 5,
            onChanged: (v) => _changed(() => d.scarfNote = v)),
        const SizedBox(height: 8),
        _moneyField('مبلغ اضافی روسری', d.scarfExtraFee, (v) => _changed(() => d.scarfExtraFee = v)),
      ];

  // ------------------------------------------------------------------ ۱۲. بازبینی

  List<Widget> _reviewEditor() {
    final warnings = DesignerLogic.review(d);
    return [
      StageSection(title: 'خلاصه', children: [
        KeyValue('مدل', '${faDigits(d.modelCode)} ${d.modelName}'),
        KeyValue('اندازهٔ بدن', '${faDigits(fmtNum(d.sizes.bodyWidthCm))} × ${faDigits(fmtNum(d.sizes.bodyLengthCm))}'),
        KeyValue('نوع چاپ', '${d.sizes.printTypeName} ${d.sizes.computerPrint ? '(طراحی کامل)' : '(دستی)'}'),
        KeyValue('تپه', faDigits(d.tappe.code)),
        KeyValue('مبالغ اضافه (جان‌تک، ول، روسری)', money(d.extrasTotal)),
      ]),
      if (warnings.isNotEmpty)
        StageSection(title: 'هشدارها', children: [
          for (final w in warnings) Text('• $w', style: const TextStyle(color: Colors.red)),
        ]),
      StageSection(title: 'خروجی چاپ', children: [
        Text('قطعه‌هایی را که می‌خواهید در خروجی باشند تیک بزنید. قطعه‌ها با ۵ سانتی‌متر فاصله، در عرض کاغذ رول کنار هم چیده و در یک فایل ذخیره می‌شوند. قبل از ساخت فایل پیش‌نمایش نشان داده می‌شود.',
            style: TextStyle(color: Ui.muted)),
        const SizedBox(height: 8),
        ..._exportPicker(),
        const SizedBox(height: 8),
        NumField(label: 'عرض کاغذ رول', suffix: 'cm', value: d.paperWidthCm, width: 150,
            onChanged: (v) => _changed(() => d.paperWidthCm = v)),
        if (d.exportedFiles.isNotEmpty) ...[
          const SizedBox(height: 8),
          for (final f in d.exportedFiles) Text(f, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 12)),
        ],
      ]),
      Row(children: [
        if (d.status == DesignStatus.approved)
          OutlinedButton(
            onPressed: () => _changed(() => d.status = DesignStatus.draft),
            child: const Text('برگرداندن به پیش‌نویس'),
          ),
        const Spacer(),
        FilledButton.icon(
          onPressed: warnings.isEmpty && _exportSel.isNotEmpty ? _previewAndExport : null,
          icon: const Icon(Icons.preview),
          label: const Text('پیش‌نمایش و خروجی چاپ'),
        ),
      ]),
    ];
  }

  /// پاک‌کن‌ها و PNG‌های این بوم را به چیدمان وصل می‌کند
  CanvasLayout _attach(CanvasLayout l) {
    l.erasures = [for (final e in d.erasures) if (e.canvas == l.title) e];
    l.pngs = [for (final g in d.pngs) if (g.canvas == l.title) g];
    final a = _assets;
    if (a != null) {
      for (final g in l.pngs) {
        if (a.png(g.id) == null) {
          a.loadPng(g.id, base64Decode(g.b64)).then((ok) {
            if (ok && mounted) setState(() => _paintTick++);
          });
        } else if (g.whiteBg && a.pngWhite(g.id) == null) {
          a.buildPngWhite(g.id).then((ok) {
            if (ok && mounted) setState(() => _paintTick++);
          });
        }
      }
    }
    return l;
  }

  Future<void> _ensurePngs() async {
    final a = _assets;
    if (a == null) return;
    for (final g in d.pngs) {
      await a.loadPng(g.id, base64Decode(g.b64));
    }
  }

  String _layerLabel(String layer) {
    const fixed = {
      'jig': 'جیگ (همهٔ ابزارها)',
      'jig.tahi': 'تویی',
      'jig.tahiSide': 'ابزارهای کنار تویی',
      'jig.edge': 'ابزارهای کنار زیح',
      'jig.zih': 'تپهٔ اصلی زیح',
      'rekab': 'رکب',
      'daman': 'دامن',
      'pendol.triangle': 'مثلث پندول',
      'pendol.square': 'مربع جیب (با کودوک‌ها)',
      'back.collar': 'ابزارهای یقهٔ پشت',
      'jantak': 'جان‌تک',
      'vol': 'ول',
      'misc': 'سایر',
    };
    final f = fixed[layer];
    if (f != null) return f;
    if (layer.startsWith('png:')) {
      final i = d.pngs.indexWhere((g) => g.layer == layer);
      return 'تصویر PNG ${i + 1}';
    }
    final r = DesignerLogic.rowById(d, layer);
    if (r != null) return 'ابزار ${r.code}';
    return layer;
  }

  Future<void> _addPng(CanvasLayout l) async {
    final f = await openFile(acceptedTypeGroups: const [
      XTypeGroup(label: 'PNG', extensions: ['png', 'PNG']),
    ]);
    if (f == null) return;
    final bytes = await f.readAsBytes();
    final a = _assets;
    if (a == null) return;
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final ok = await a.loadPng(id, bytes);
    if (!ok) {
      if (mounted) showMessage(context, 'این فایل PNG خوانده نشد.', error: true);
      return;
    }
    _changed(() {
      d.pngs.add(PngItem(
        id: id,
        canvas: l.title,
        b64: base64Encode(bytes),
        x: l.widthCm / 2,
        y: l.heightCm / 2,
        widthCm: a.pngCm(id)?.width ?? 5, // اندازهٔ واقعی فایل؛ قابل تغییر نیست
      ));
      _selPng = id;
    });
  }

  /// آینهٔ PNG: تصویر اصلی می‌ماند و یک کپی قرینه (نسبت به خط وسط بوم) ساخته می‌شود
  Future<void> _mirrorPngCopy(CanvasLayout l, String id, bool horizontal) async {
    final g = d.pngs.where((e) => e.id == id).firstOrNull;
    final a = _assets;
    if (g == null || a == null) return;
    final nid = DateTime.now().microsecondsSinceEpoch.toString();
    await a.loadPng(nid, base64Decode(g.b64));
    if (!mounted) return;
    final c = g.copyWithId(nid);
    if (horizontal) {
      c.x = l.widthCm - g.x;
      c.flipH = !g.flipH;
    } else {
      c.y = l.heightCm - g.y;
      c.flipV = !g.flipV;
    }
    c.rotationDeg = (360 - g.rotationDeg) % 360;
    _changed(() {
      d.pngs.add(c);
      _selPng = nid;
    });
  }

  Map<String, CanvasLayout> _allLayouts() {
    final e = _engine;
    final m = <String, CanvasLayout>{'sleeve': _attach(e.stackSection(d.sleeve, 'آستین'))};
    if (d.sizes.computerPrint) {
      m['pants'] = _attach(e.stackSection(d.pants, 'شلوار'));
      m['front'] = _attach(e.front(d));
      m['back'] = _attach(e.back(d));
      m['tak'] = _attach(e.stackSection(d.tak, 'تک'));
    }
    return m;
  }

  // ---- انتخاب قطعه‌های خروجی

  /// کلید قطعه ← (نام، تعداد در خروجی)
  static const _exportParts = <String, (String, int)>{
    'front': ('جلو بدن', 1),
    'back': ('پشت بدن', 1),
    'sleeve': ('آستین', 2),
    'pants': ('شلوار', 2),
    'tak': ('تک', 2),
    'pocket': ('جیب', 1),
  };

  final Set<String> _exportSel = {};

  /// قطعه‌هایی که برای این طرح قابل خروجی‌اند
  List<String> _exportAvailable() {
    final computer = d.sizes.computerPrint;
    final s = d.sizes;
    return [
      if (computer) 'front',
      if (computer) 'back',
      'sleeve',
      if (computer) 'pants',
      if (computer) 'tak',
      if (computer && d.pendol.enabled && s.pocketWidthCm > 0 && s.pocketLengthCm > 0) 'pocket',
    ];
  }

  List<Widget> _exportPicker() {
    final avail = _exportAvailable();
    _exportSel.removeWhere((k) => !avail.contains(k));
    final all = avail.isNotEmpty && avail.every(_exportSel.contains);
    return [
      CheckboxListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: all ? true : (_exportSel.isEmpty ? false : null),
        tristate: true,
        title: const Text('انتخاب همهٔ موارد', style: TextStyle(fontWeight: FontWeight.bold)),
        onChanged: (_) => setState(() {
          if (all) {
            _exportSel.clear();
          } else {
            _exportSel
              ..clear()
              ..addAll(avail);
          }
        }),
      ),
      for (final k in avail)
        CheckboxListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _exportSel.contains(k),
          title: Text('${_exportParts[k]!.$1}  —  ${faDigits(_exportParts[k]!.$2)} عدد در خروجی'),
          onChanged: (v) => setState(() => v == true ? _exportSel.add(k) : _exportSel.remove(k)),
        ),
      if (!d.sizes.computerPrint)
        Text('چاپ دستی: فقط آستین خروجی می‌شود.', style: TextStyle(color: Ui.muted, fontSize: 12)),
    ];
  }

  /// قطعه‌های انتخاب‌شده، هرکدام به تعداد خودش (جیب جدا از جلو بدن و فقط ناحیهٔ خودش)
  List<ExportItem> _exportItems() {
    final e = _engine;
    final s = d.sizes;
    final out = <ExportItem>[];
    for (final k in _exportParts.keys) {
      if (!_exportSel.contains(k)) continue;
      final (name, count) = _exportParts[k]!;
      CanvasLayout l;
      ui.Rect? crop;
      switch (k) {
        case 'front':
          l = _attach(e.front(d, withPendol: false));
        case 'back':
          l = _attach(e.back(d));
        case 'sleeve':
          l = _attach(e.stackSection(d.sleeve, 'آستین'));
          crop = _stackCrop(l, d.sleeve);
        case 'pants':
          l = _attach(e.stackSection(d.pants, 'شلوار'));
          crop = _stackCrop(l, d.pants);
        case 'tak':
          l = _attach(e.stackSection(d.tak, 'تک'));
          crop = _stackCrop(l, d.tak);
        default:
          // جیب: فقط پندول روی بوم بدن ساخته می‌شود و ناحیهٔ خود جیب بریده می‌شود
          l = CanvasLayout(widthCm: s.bodyWidthCm, heightCm: s.bodyLengthCm, title: 'جیب');
          e.pendol(l, d);
          l.finish();
          l.erasures = [for (final x in d.erasures) if (x.canvas == 'جلو بدن' && x.layer.startsWith('pendol')) x];
          final cx = s.bodyWidthCm / 2;
          final bottom = s.bodyLengthCm - d.pendol.floorCm;
          crop = ui.Rect.fromLTWH(cx - s.pocketWidthCm / 2, bottom - s.pocketLengthCm, s.pocketWidthCm, s.pocketLengthCm);
      }
      for (var i = 0; i < count; i++) {
        out.add(ExportItem(name, l, crop: crop));
      }
    }
    return out;
  }

  /// بخش بدون جان‌تک و ول: بالای ابزارها که خالی (سفید) است وارد خروجی نمی‌شود.
  /// اگر جان‌تک یا ول فعال باشد، کل بوم می‌آید.
  ui.Rect? _stackCrop(CanvasLayout l, StackSection s) {
    if (s.janTak.enabled || s.vol.enabled) return null;
    final top = l.contentTop;
    if (top <= 0.01 || top >= l.heightCm - 0.5) return null;
    return ui.Rect.fromLTWH(0, top, l.widthCm, l.heightCm - top);
  }

  Future<void> _previewAndExport() async {
    if (_assets?.printOutputFolder == null) {
      showMessage(context, 'ابتدا پوشهٔ «خروجی چاپ» را در تنظیمات، پوشه‌های طراحی انتخاب کنید.', error: true);
      return;
    }
    if (d.paperWidthCm <= 0) {
      showMessage(context, 'عرض کاغذ رول را در مرحلهٔ بازبینی وارد کنید.', error: true);
      return;
    }
    if (_exportSel.isEmpty) {
      showMessage(context, 'حداقل یک قطعه را برای خروجی تیک بزنید.', error: true);
      return;
    }
    await _ensurePngs();
    final items = _exportItems();
    if (!mounted) return;
    final ok = await showExportPreview(context, items: items, paperWidthCm: d.paperWidthCm, assets: _assets!);
    if (ok && mounted) await _approve(items);
  }

  Future<void> _approve(List<ExportItem> items) async {
    final folder = _assets?.printOutputFolder;
    if (folder == null) {
      showMessage(context, 'ابتدا پوشهٔ «خروجی چاپ» را در تنظیمات، پوشه‌های طراحی انتخاب کنید.', error: true);
      return;
    }
    if (d.paperWidthCm <= 0) {
      showMessage(context, 'عرض کاغذ رول را در مرحلهٔ بازبینی وارد کنید.', error: true);
      return;
    }
    // پنجرهٔ پیشرفت: نوار و درصد تکمیل خروجی
    final progress = ValueNotifier<(double, String)>((0, 'شروع'));
    var dialogOpen = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('در حال ساخت خروجی چاپ'),
          content: SizedBox(
            width: 380,
            child: ValueListenableBuilder<(double, String)>(
              valueListenable: progress,
              builder: (_, v, __) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(v.$2),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(value: v.$1.clamp(0.0, 1.0), minHeight: 14),
                ),
                const SizedBox(height: 8),
                Text('${faDigits((v.$1 * 100).round())}٪', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text('لطفاً تا پایان کار صبر کنید.', textAlign: TextAlign.center, style: TextStyle(color: Ui.muted, fontSize: 12)),
              ]),
            ),
          ),
        ),
      ),
    );
    void closeDialog() {
      if (dialogOpen && mounted) {
        dialogOpen = false;
        Navigator.of(context, rootNavigator: true).pop();
      }
    }

    String? path;
    try {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      progress.value = (0.01, 'بارگذاری تصاویر PNG');
      await _ensurePngs();
      path = await PrintExport.exportCombinedRoll(
        items: items,
        garmentCode: widget.garment.code,
        assets: _assets!,
        folder: folder,
        paperWidthCm: d.paperWidthCm,
        onProgress: (f, stage) => progress.value = (f, stage),
      );
    } catch (e) {
      closeDialog();
      if (mounted) showMessage(context, '$e'.replaceFirst('Exception: ', ''), error: true);
      progress.dispose();
      return;
    }
    closeDialog();
    progress.dispose();
    if (path == null) return;
    _changed(() {
      d.status = DesignStatus.approved;
      d.approvedAt = nowIso();
      d.exportedFiles = [path!];
    });
    await _save(quiet: true);
    if (mounted) showMessage(context, 'فایل چاپ رول ذخیره شد.');
  }

  // ------------------------------------------------------------------ پیش‌نمایش

  Widget _preview() {
    final a = _assets!;
    final e = _engine;
    switch (d.stage) {
      case DesignStage.tappe:
      case DesignStage.scarf:
        return const Center(child: Text('پیش‌نمایش ندارد', style: TextStyle(color: Colors.black45)));
      case DesignStage.review:
        final all = _allLayouts();
        return GridView.extent(
          maxCrossAxisExtent: 320,
          padding: const EdgeInsets.all(12),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          children: [
            for (final l in all.values)
              Column(children: [
                Text(l.title),
                Expanded(child: _CanvasView(layout: l, assets: a, tick: _paintTick)),
              ]),
          ],
        );
      default:
        break;
    }
    if (!DesignerLogic.stageDesigned(d, d.stage)) {
      return const Center(child: Text('در چاپ دستی این بخش طراحی نمی‌شود.', style: TextStyle(color: Colors.black45)));
    }
    final CanvasLayout l;
    void Function(Offset)? drag;
    switch (d.stage) {
      case DesignStage.sizes:
        l = e.front(d, withTrim: false, withPendol: false);
      case DesignStage.model:
      case DesignStage.sleeve:
        l = e.stackSection(d.sleeve, 'آستین');
        if (d.sleeve.janTak.enabled) {
          drag = (o) => _changed(() {
                d.sleeve.janTak.offsetXMm += o.dx * 10;
                DesignerLogic.takFromSleeve(d);
              });
        }
      case DesignStage.pants:
        l = e.stackSection(d.pants, 'شلوار');
        if (d.pants.janTak.enabled) drag = (o) => _changed(() => d.pants.janTak.offsetXMm += o.dx * 10);
      case DesignStage.jig:
        l = e.front(d, withTrim: false, withPendol: false);
      case DesignStage.trim:
        l = e.front(d, withPendol: false);
        drag = (o) => _changed(() => _setRekabTop(d.frontTrim.rekab.topOffsetMm + o.dy * 10));
      case DesignStage.pendol:
        l = e.front(d);
      case DesignStage.back:
        l = e.back(d);
        drag = (o) => _changed(() => _setRekabTop(d.backTrim.rekab.topOffsetMm + o.dy * 10));
      case DesignStage.tak:
        l = e.stackSection(d.tak, 'تک');
      default:
        l = e.front(d);
    }
    _attach(l);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(8),
        child: Text('${l.title} — ${faDigits(fmtNum(l.widthCm))} × ${faDigits(fmtNum(l.heightCm))} سانتی‌متر'),
      ),
      for (final w in l.warnings) Text(w, style: const TextStyle(color: Colors.red)),
      for (final w in _missingCodes(l)) Text(w, style: const TextStyle(color: Colors.deepOrange, fontSize: 12)),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: _CanvasView(
            layout: l,
            assets: a,
            selectedTag: _selected,
            selectedPng: _selPng,
            layerLabel: _layerLabel,
            onStroke: (st) => _changed(() => d.erasures.add(st)),
            onUndoStroke: (layer) => _changed(() {
              final i = d.erasures.lastIndexWhere((e) => e.canvas == l.title && e.layer == layer);
              if (i >= 0) d.erasures.removeAt(i);
            }),
            onClearStrokes: (layer) => _changed(() => d.erasures.removeWhere((e) => e.canvas == l.title && e.layer == layer)),
            onAddPng: () => _addPng(l),
            onSelectPng: (id) => setState(() => _selPng = id),
            onPngChanged: () => _changed(() {}),
            onPngMirror: (id, horizontal) => _mirrorPngCopy(l, id, horizontal),
            onPngDelete: (id) => _changed(() {
              d.pngs.removeWhere((g) => g.id == id);
              d.erasures.removeWhere((e) => e.layer == 'png:$id');
              _assets?.dropPng(id);
              if (_selPng == id) _selPng = '';
            }),
            onDragCm: drag,
            tick: _paintTick,
            onPick: (tag) => setState(() => _selected = tag),
            onErase: (tag) {
              final r = DesignerLogic.rowById(d, tag);
              if (r == null || r.kajkol) return;
              _changed(() {
                DesignerLogic.removeRowById(d, tag);
                if (_selected == tag) _selected = '';
              });
            },
            onMirror: (tag, vertical) {
              final r = DesignerLogic.rowById(d, tag);
              if (r == null) return;
              _changed(() {
                if (vertical) {
                  r.mirroredH = !r.mirroredH;
                } else {
                  r.reversed = !r.reversed;
                }
              });
            },
          ),
        ),
      ),
    ]);
  }
}

enum _CanvasTool { pan, select, layer, mirror, delete, erase }

/// نمایش بوم با زوم (غلتک موس) و جابجایی؛ نوار ابزار سمت چپ مثل برنامهٔ قبلی
class _CanvasView extends StatefulWidget {
  const _CanvasView({
    required this.layout,
    required this.assets,
    this.selectedTag = '',
    this.onDragCm,
    this.tick = 0,
    this.onPick,
    this.onErase,
    this.onMirror,
    this.selectedPng = '',
    this.layerLabel,
    this.onStroke,
    this.onUndoStroke,
    this.onClearStrokes,
    this.onAddPng,
    this.onSelectPng,
    this.onPngChanged,
    this.onPngDelete,
    this.onPngMirror,
  });
  final CanvasLayout layout;
  final AssetLibrary assets;
  final String selectedTag;
  final void Function(Offset deltaCm)? onDragCm;
  final int tick;

  /// کلیک روی یک ردیف (انتخاب / لایهٔ فعال)
  final void Function(String tag)? onPick;

  /// پاک‌کن: حذف ردیف زیر موس
  final void Function(String tag)? onErase;

  /// آینه: (تگ، ردیف عمودی است؟)
  final void Function(String tag, bool vertical)? onMirror;

  final String selectedPng;
  final String Function(String layer)? layerLabel;
  final void Function(EraseStroke)? onStroke;
  final void Function(String layer)? onUndoStroke;
  final void Function(String layer)? onClearStrokes;
  final VoidCallback? onAddPng;
  final void Function(String id)? onSelectPng;
  final VoidCallback? onPngChanged;
  final void Function(String id)? onPngDelete;

  /// آینه: کپی قرینه (true = نسبت به خط عمودی وسط بوم)
  final void Function(String id, bool horizontal)? onPngMirror;

  @override
  State<_CanvasView> createState() => _CanvasViewState();
}

class _CanvasViewState extends State<_CanvasView> {
  double _zoom = 1;
  Offset _pan = Offset.zero;
  _CanvasTool _tool0 = _CanvasTool.pan;
  String _activeLayer = '';
  bool _eraserRound = true;
  bool _eraserMirror = false;
  double _eraserCm = 2;
  Offset? _hover; // مکان موس روی بوم (برای نمایش اندازهٔ پاک‌کن)
  final FocusNode _focus = FocusNode();
  EraseStroke? _live;
  String _dragPng = '';

  // ---- تصویر از پیش‌رسم‌شدهٔ بوم (کاشی‌ها یک بار رسم می‌شوند؛ جابه‌جایی و زوم فقط همین تصویر را می‌کشد)
  ui.Image? _base;
  double _baseScale = 0;
  String _baseKey = '';
  Object? _baseLayout;
  int _baseTick = -1;
  Timer? _baseTimer;
  bool _rendering = false;
  bool _renderAgain = false;
  double _wantScale = 1;

  @override
  void dispose() {
    _baseTimer?.cancel();
    _base?.dispose();
    _focus.dispose();
    super.dispose();
  }

  String _keyOf(CanvasLayout l) => '${l.title}|${l.widthCm}x${l.heightCm}';

  /// مقیاس رسم تصویر (پیکسل بر سانتی‌متر): به اندازهٔ نمایش، با سقف حافظه
  double _renderScaleFor(CanvasLayout l, double shown) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final maxByPixels = math.sqrt(3.0e6 / (l.widthCm * l.heightCm));
    final maxBySide = 4096 / math.max(l.widthCm, l.heightCm);
    return math.min(shown * dpr, math.min(maxByPixels, maxBySide)).clamp(0.5, 100).toDouble();
  }

  /// اگر تصویر قدیمی است یا مقیاس خیلی فرق کرده، رسم دوبارهٔ آن را (با تأخیر کوتاه) زمان‌بندی می‌کند
  void _scheduleBase(double shown) {
    final l = widget.layout;
    if (_base != null && _baseKey != _keyOf(l)) {
      _base = null; // بوم دیگری (مثلاً پشت بدن) است؛ تا آماده شدن مستقیم رسم می‌شود
      _baseLayout = null;
    }
    final rs = _renderScaleFor(l, shown);
    final stale = _base == null ||
        !identical(_baseLayout, l) ||
        _baseTick != widget.tick ||
        rs > _baseScale * 1.3 ||
        rs < _baseScale / 3;
    if (!stale) return;
    _wantScale = rs;
    if (_baseTimer?.isActive ?? false) return;
    _baseTimer = Timer(Duration(milliseconds: _base == null ? 1 : 90), _renderBase);
  }

  Future<void> _renderBase() async {
    if (!mounted) return;
    if (_rendering) {
      _renderAgain = true;
      return;
    }
    _rendering = true;
    final layout = widget.layout;
    final tick = widget.tick;
    final scale = _wantScale;
    try {
      final w = (layout.widthCm * scale).ceil().clamp(1, 4096);
      final h = (layout.heightCm * scale).ceil().clamp(1, 4096);
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec);
      LayoutPainter(layout: layout, assets: widget.assets, scale: scale, layersOnly: true)
          .paint(canvas, Size(w.toDouble(), h.toDouble()));
      final pic = rec.endRecording();
      final img = await pic.toImage(w, h);
      pic.dispose();
      if (!mounted) {
        img.dispose();
        return;
      }
      final old = _base;
      setState(() {
        _base = img;
        _baseScale = scale;
        _baseKey = _keyOf(layout);
        _baseLayout = layout;
        _baseTick = tick;
      });
      if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    } catch (_) {
      // رسم تصویر ناموفق بود: بوم مستقیم رسم می‌شود
    } finally {
      _rendering = false;
      if (mounted && (_renderAgain || !identical(_baseLayout, widget.layout) || _baseTick != widget.tick)) {
        _renderAgain = false;
        _baseTimer?.cancel();
        _baseTimer = Timer(const Duration(milliseconds: 60), _renderBase);
      }
    }
  }

  PngItem? _pngAt(Offset p) {
    for (final g in widget.layout.pngs.reversed) {
      final real = widget.assets.pngCm(g.id);
      if (real == null || real.width <= 0) continue;
      final gw = real.width, h = real.height;
      final a = -g.rotationDeg * math.pi / 180;
      final dx = p.dx - g.x, dy = p.dy - g.y;
      final lx = dx * math.cos(a) - dy * math.sin(a);
      final ly = dx * math.sin(a) + dy * math.cos(a);
      if (lx.abs() <= gw / 2 && ly.abs() <= h / 2) return g;
    }
    return null;
  }

  String? _layerAtPoint(Offset p) {
    final g = _pngAt(p);
    if (g != null) return g.layer;
    return layerAt(widget.layout, p);
  }

  List<String> get _layerNames => [...widget.layout.layerOrder, for (final g in widget.layout.pngs) g.layer];

  String _labelOf(String l) => widget.layerLabel?.call(l) ?? l;

  void _beginStroke(Offset p) {
    if (_activeLayer.isEmpty || !_layerNames.contains(_activeLayer)) {
      final l = _layerAtPoint(p);
      if (l == null) return;
      setState(() => _activeLayer = l);
    }
    setState(() => _live = EraseStroke(
        canvas: widget.layout.title, layer: _activeLayer, round: _eraserRound, sizeCm: _eraserCm, pts: [p], mirror: _eraserMirror));
  }

  void _extendStroke(Offset p) {
    final st = _live;
    if (st == null) return;
    if ((p - st.pts.last).distance < math.max(0.1, st.sizeCm / 8)) return;
    setState(() => st.pts.add(p));
  }

  void _endStroke() {
    final st = _live;
    if (st == null) return;
    setState(() => _live = null);
    widget.onStroke?.call(st);
  }

  void _png(void Function(PngItem g) f) {
    final g = widget.layout.pngs.where((e) => e.id == widget.selectedPng).firstOrNull;
    if (g == null) return;
    f(g);
    widget.onPngChanged?.call();
  }

  Widget _strip() {
    final tool = _tool0;
    final names = _layerNames;
    final active = names.contains(_activeLayer) ? _activeLayer : null;
    final rows = <Widget>[];
    if (tool == _CanvasTool.layer || tool == _CanvasTool.erase) {
      final seen = <String, int>{};
      rows.add(Wrap(spacing: 12, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        const Text('لایهٔ فعال:', style: TextStyle(fontSize: 12)),
        DropdownButton<String>(
          value: active,
          hint: const Text('انتخاب لایه (یا کلیک روی بوم)', style: TextStyle(fontSize: 12)),
          isDense: true,
          items: [
            for (final n in names)
              DropdownMenuItem(value: n, child: Text(() {
                final t = _labelOf(n);
                final c = (seen[t] = (seen[t] ?? 0) + 1);
                return c > 1 ? '$t ($c)' : t;
              }(), style: const TextStyle(fontSize: 12))),
          ],
          onChanged: (v) => setState(() => _activeLayer = v ?? ''),
        ),
        if (tool == _CanvasTool.erase) ...[
          ChoiceChip(label: const Text('گرد'), selected: _eraserRound, onSelected: (_) => setState(() => _eraserRound = true)),
          ChoiceChip(label: const Text('مربعی'), selected: !_eraserRound, onSelected: (_) => setState(() => _eraserRound = false)),
          FilterChip(
            label: const Text('قرینه (خط عمودی وسط بوم)'),
            selected: _eraserMirror,
            onSelected: (v) => setState(() => _eraserMirror = v),
          ),
          const Text('اندازه:', style: TextStyle(fontSize: 12)),
          SizedBox(
            width: 160,
            child: Slider(
              value: _eraserCm.clamp(0.2, 20).toDouble(),
              min: 0.2,
              max: 20,
              onChanged: (v) => setState(() => _eraserCm = double.parse(v.toStringAsFixed(1))),
            ),
          ),
          Text('${faDigits(fmtNum(_eraserCm))} سانتی‌متر', style: const TextStyle(fontSize: 12)),
          TextButton.icon(
            onPressed: active == null ? null : () => widget.onUndoStroke?.call(active),
            icon: const Icon(Icons.undo, size: 16),
            label: const Text('برگرداندن آخرین پاک‌کردن'),
          ),
          TextButton.icon(
            onPressed: active == null ? null : () => widget.onClearStrokes?.call(active),
            icon: const Icon(Icons.restore, size: 16),
            label: const Text('بازگردانی لایه'),
          ),
        ],
      ]));
    }
    final g = widget.layout.pngs.where((e) => e.id == widget.selectedPng).firstOrNull;
    if (g != null) {
      rows.add(Wrap(spacing: 4, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        const Text('تصویر PNG:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        IconButton(
            tooltip: 'چرخش ۴۵ درجه به چپ',
            icon: const Icon(Icons.rotate_left),
            onPressed: () => _png((g) => g.rotationDeg = (g.rotationDeg - 45 + 360) % 360)),
        IconButton(
            tooltip: 'چرخش ۴۵ درجه به راست',
            icon: const Icon(Icons.rotate_right),
            onPressed: () => _png((g) => g.rotationDeg = (g.rotationDeg + 45) % 360)),
        Text('${faDigits('${g.rotationDeg}')}°', style: const TextStyle(fontSize: 12)),
        IconButton(
            tooltip: 'آینهٔ افقی: کپی قرینه نسبت به خط عمودی وسط بوم (اصل می‌ماند)',
            icon: const Icon(Icons.flip),
            onPressed: () => widget.onPngMirror?.call(g.id, true)),
        IconButton(
            tooltip: 'آینهٔ عمودی: کپی قرینه نسبت به خط افقی وسط بوم (اصل می‌ماند)',
            icon: Transform.rotate(angle: math.pi / 2, child: const Icon(Icons.flip)),
            onPressed: () => widget.onPngMirror?.call(g.id, false)),
        Text('اندازهٔ واقعی: ${faDigits(fmtNum(widget.assets.pngCm(g.id)?.width ?? g.widthCm))}×${faDigits(fmtNum(widget.assets.pngCm(g.id)?.height ?? 0))} سانتی‌متر',
            style: const TextStyle(fontSize: 12)),
        FilterChip(
          label: const Text('زمینهٔ سفید (آفست ۴ میلی‌متر)'),
          selected: g.whiteBg,
          onSelected: (v) => _png((g) => g.whiteBg = v),
        ),
        IconButton(
            tooltip: 'حذف تصویر',
            icon: const Icon(Icons.delete_outline, color: Colors.red),
            onPressed: () => widget.onPngDelete?.call(g.id)),
      ]));
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6, left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: Ui.dark ? Ui.panel : Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: Ui.dark ? Ui.gold : Colors.black12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows),
    );
  }

  void _setZoom(double z, [Offset? focal, Size? area]) {
    final nz = z.clamp(0.3, 12.0).toDouble();
    setState(() {
      if (focal != null && area != null) {
        // نقطهٔ زیر موس ثابت بماند
        final c = Offset(area.width / 2, area.height / 2);
        final k = nz / _zoom;
        _pan = (focal - c) - ((focal - c) - _pan) * k;
      }
      _zoom = nz;
    });
  }

  void _reset() => setState(() {
        _zoom = 1;
        _pan = Offset.zero;
      });

  Widget _tool(IconData icon, String label, VoidCallback onTap, {bool active = false}) => Tooltip(
        message: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 52,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: active ? const Color(0xFFFFC107) : null,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 22, color: active ? Colors.black : (Ui.dark ? Colors.white : Colors.black87)),
              Text(label, style: TextStyle(fontSize: 10, color: active ? Colors.black : (Ui.dark ? Colors.white : Colors.black87)), textAlign: TextAlign.center),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final layout = widget.layout;
    if (layout.widthCm <= 0 || layout.heightCm <= 0) {
      return const Center(child: Text('ابتدا اندازه‌ها را وارد کنید.', style: TextStyle(color: Colors.black45)));
    }
    final canEdit = widget.onDragCm != null;
    final canPick = widget.onPick != null;
    final tool = _tool0;
    final toolbar = Container(
      width: 60,
      margin: const EdgeInsets.only(right: 6),
      decoration: BoxDecoration(color: Ui.dark ? Ui.panel : Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: Ui.dark ? Ui.gold : Colors.black12)),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 4),
          _tool(Icons.pan_tool_alt, 'جابجایی بوم', () => setState(() => _tool0 = _CanvasTool.pan), active: tool == _CanvasTool.pan),
          if (canPick || canEdit)
            _tool(Icons.near_me, 'انتخاب و جابجایی', () => setState(() => _tool0 = _CanvasTool.select), active: tool == _CanvasTool.select),
          if (canPick)
            _tool(Icons.layers, 'لایهٔ فعال', () => setState(() => _tool0 = _CanvasTool.layer), active: tool == _CanvasTool.layer),
          if (widget.onMirror != null)
            _tool(Icons.flip, 'آینه', () => setState(() => _tool0 = _CanvasTool.mirror), active: tool == _CanvasTool.mirror),
          if (widget.onErase != null)
            _tool(Icons.delete_outline, 'حذف ردیف', () => setState(() => _tool0 = _CanvasTool.delete), active: tool == _CanvasTool.delete),
          if (widget.onStroke != null)
            _tool(Icons.auto_fix_normal, 'پاک‌کن', () => setState(() => _tool0 = _CanvasTool.erase), active: tool == _CanvasTool.erase),
          if (widget.onAddPng != null) _tool(Icons.add_photo_alternate, 'افزودن PNG', () => widget.onAddPng!()),
          const Divider(height: 10),
          _tool(Icons.add, 'زوم +', () => _setZoom(_zoom * 1.25)),
          _tool(Icons.remove, 'زوم −', () => _setZoom(_zoom / 1.25)),
          _tool(Icons.fit_screen, 'نمایش کامل', _reset),
          const SizedBox(height: 4),
        ]),
      ),
    );
    final view = LayoutBuilder(builder: (context, c) {
      final fit = [c.maxWidth / layout.widthCm, c.maxHeight / layout.heightCm].reduce((a, b) => a < b ? a : b);
      final scale = fit * _zoom;
      final size = Size(layout.widthCm * scale, layout.heightCm * scale);
      final origin = Offset((c.maxWidth - size.width) / 2, (c.maxHeight - size.height) / 2) + _pan;
      _scheduleBase(scale);
      final paint = RepaintBoundary(child: CustomPaint(
        size: size,
        painter: LayoutPainter(
          layout: layout,
          assets: widget.assets,
          base: _base,
          scale: scale,
          selectedTag: widget.selectedTag,
          repaintKey: widget.tick,
          dimOthers: tool == _CanvasTool.layer,
          activeLayer: _layerNames.contains(_activeLayer) ? _activeLayer : '',
          selectedPng: widget.selectedPng,
          liveStroke: _live,
        ),
      ));
      final area = Size(c.maxWidth, c.maxHeight);
      final moves = tool == _CanvasTool.select && canEdit;
      final cursor = switch (tool) {
        _CanvasTool.pan => SystemMouseCursors.grab,
        _CanvasTool.select => canEdit ? SystemMouseCursors.move : SystemMouseCursors.click,
        _CanvasTool.erase => SystemMouseCursors.none,
        _ => SystemMouseCursors.precise,
      };

      Band? bandOf(String tag) {
        for (final b in layout.bands) {
          if (b.tag == tag) return b;
        }
        return null;
      }

      void onTap(Offset local) {
        if (tool == _CanvasTool.pan) return;
        final pt = (local - origin) / scale;
        if (tool == _CanvasTool.erase) {
          _beginStroke(pt);
          _endStroke();
          return;
        }
        if (tool == _CanvasTool.select || tool == _CanvasTool.layer) {
          final g = _pngAt(pt);
          if (g != null) {
            widget.onSelectPng?.call(g.id);
            if (tool == _CanvasTool.layer) setState(() => _activeLayer = g.layer);
            return;
          }
          if (widget.selectedPng.isNotEmpty) widget.onSelectPng?.call('');
          if (tool == _CanvasTool.layer) {
            final l = layerAt(layout, pt);
            if (l != null) setState(() => _activeLayer = l);
          }
        }
        final tag = tagAt(layout, pt);
        if (tag == null) return;
        switch (tool) {
          case _CanvasTool.select:
          case _CanvasTool.layer:
            widget.onPick?.call(tag);
          case _CanvasTool.delete:
            widget.onErase?.call(tag);
          case _CanvasTool.erase:
            break;
          case _CanvasTool.mirror:
            final b = bandOf(tag);
            final vertical = b != null && (b.b.dy - b.a.dy).abs() > (b.b.dx - b.a.dx).abs();
            widget.onMirror?.call(tag, vertical);
          case _CanvasTool.pan:
            break;
        }
      }

      return Focus(
        focusNode: _focus,
        onKeyEvent: (node, e) {
          if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.delete && widget.selectedPng.isNotEmpty) {
            widget.onPngDelete?.call(widget.selectedPng);
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Listener(
        onPointerDown: (_) => _focus.requestFocus(),
        onPointerSignal: (e) {
          if (e is PointerScrollEvent) {
            final f = e.scrollDelta.dy < 0 ? 1.12 : 1 / 1.12;
            _setZoom(_zoom * f, e.localPosition, area);
          }
        },
        child: ClipRect(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => onTap(d.localPosition),
            onPanStart: (dt) {
              final pt = (dt.localPosition - origin) / scale;
              if (tool == _CanvasTool.erase) {
                _beginStroke(pt);
              } else if (tool == _CanvasTool.select) {
                final g = _pngAt(pt);
                _dragPng = g?.id ?? '';
                if (g != null) widget.onSelectPng?.call(g.id);
              }
            },
            onPanEnd: (_) {
              _dragPng = '';
              if (tool == _CanvasTool.erase) _endStroke();
            },
            onPanCancel: () {
              _dragPng = '';
              if (tool == _CanvasTool.erase) _endStroke();
            },
            onPanUpdate: (dt) {
              if (tool == _CanvasTool.erase) {
                _extendStroke((dt.localPosition - origin) / scale);
              } else if (_dragPng.isNotEmpty) {
                final g = layout.pngs.where((e) => e.id == _dragPng).firstOrNull;
                if (g != null) {
                  g.x += dt.delta.dx / scale;
                  g.y += dt.delta.dy / scale;
                  widget.onPngChanged?.call();
                }
              } else if (moves) {
                widget.onDragCm!(dt.delta / scale);
              } else if (tool == _CanvasTool.pan) {
                setState(() => _pan += dt.delta);
              }
            },
            child: MouseRegion(
              cursor: cursor,
              onHover: (e) {
                if (tool == _CanvasTool.erase) setState(() => _hover = e.localPosition);
              },
              onExit: (_) {
                if (_hover != null) setState(() => _hover = null);
              },
              child: SizedBox(
                width: c.maxWidth,
                height: c.maxHeight,
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned(left: origin.dx, top: origin.dy, width: size.width, height: size.height, child: paint),
                  if (tool == _CanvasTool.erase && _hover != null)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _BrushPainter(
                            center: _hover!,
                            sizePx: _eraserCm * scale,
                            round: _eraserRound,
                            mirrorCenter: _eraserMirror ? Offset(2 * (origin.dx + size.width / 2) - _hover!.dx, _hover!.dy) : null,
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        ),
        ),
      );
    });
    return Row(textDirection: TextDirection.ltr, children: [
      toolbar,
      Expanded(child: Directionality(textDirection: TextDirection.rtl, child: Column(children: [_strip(), Expanded(child: Container(color: Ui.dark ? Ui.canvasOuter : null, child: view))]))),
    ]);
  }
}


/// نشانگر پاک‌کن کنار اشاره‌گر موس: دایره یا مربع به اندازهٔ واقعی پاک‌کن (و قرینه‌اش)
class _BrushPainter extends CustomPainter {
  _BrushPainter({required this.center, required this.sizePx, required this.round, this.mirrorCenter});
  final Offset center;
  final double sizePx;
  final bool round;
  final Offset? mirrorCenter;

  void _one(Canvas canvas, Offset c) {
    final fill = Paint()..color = const Color(0x22E53935);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xFFE53935);
    final cross = Paint()
      ..strokeWidth = 1
      ..color = const Color(0xFF263238);
    if (round) {
      canvas.drawCircle(c, sizePx / 2, fill);
      canvas.drawCircle(c, sizePx / 2, line);
    } else {
      final r = Rect.fromCenter(center: c, width: sizePx, height: sizePx);
      canvas.drawRect(r, fill);
      canvas.drawRect(r, line);
    }
    canvas.drawLine(c.translate(-5, 0), c.translate(5, 0), cross);
    canvas.drawLine(c.translate(0, -5), c.translate(0, 5), cross);
  }

  @override
  void paint(Canvas canvas, Size size) {
    _one(canvas, center);
    if (mirrorCenter != null) _one(canvas, mirrorCenter!);
  }

  @override
  bool shouldRepaint(_BrushPainter o) =>
      o.center != center || o.sizePx != sizePx || o.round != round || o.mirrorCenter != mirrorCenter;
}
