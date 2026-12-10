// صفحهٔ طراحی یک لباس: بوم بخش‌ها، ابزارها و خروجی چاپ
import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../models/models.dart';
import '../widgets/ui.dart';
import 'asset_library.dart';
import 'back_auto_layout.dart';
import 'design_models.dart';
import 'folders_dialog.dart';
import 'front_auto_layout.dart';
import 'part_canvas.dart';
import 'print_export.dart';
import 'tool_dialogs.dart';

class DesignerScreen extends StatefulWidget {
  const DesignerScreen({super.key, required this.state, required this.invoice, required this.garment});
  final AppState state;
  final Invoice invoice;
  final Garment garment;

  @override
  State<DesignerScreen> createState() => _DesignerScreenState();
}

class _DesignerScreenState extends State<DesignerScreen> {
  AssetLibrary? _assets;
  GarmentDesign? _design;
  PartKind _kind = PartKind.front;
  Set<String> _selected = {};
  double _zoom = 1;
  bool _dirty = false;
  bool _busy = false;

  // فیلدهای اندازه
  final _w = TextEditingController();
  final _h = TextEditingController();
  final _pw = TextEditingController();
  final _ph = TextEditingController();
  final _nw = TextEditingController();
  final _nd = TextEditingController();

  PartDesign get part => _design!.part(_kind);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = widget.state.db;
    final assets = await AssetLibrary.load(db);
    final json = await db.loadDesignJson(widget.garment.id);
    final design = GarmentDesign.decode(widget.garment.id, json);
    if (!mounted) return;
    setState(() {
      _assets = assets;
      _design = design;
      _kind = design.usedParts.isNotEmpty ? design.usedParts.first : PartKind.front;
    });
    _fillSizeFields();
    await _preload();
  }

  Future<void> _preload() async {
    final a = _assets;
    if (a == null || _design == null) return;
    await a.preload(part.items);
    if (mounted) setState(() {});
  }

  String _num(double v) => v == 0 ? '' : faDigits(v % 1 == 0 ? v.toInt() : v);

  double? _parse(TextEditingController c) {
    final t = enDigits(c.text.trim()).replaceAll('٫', '.').replaceAll('/', '.');
    if (t.isEmpty) return 0;
    return double.tryParse(t);
  }

  void _fillSizeFields() {
    final p = part;
    _w.text = _num(p.width);
    _h.text = _num(p.height);
    _pw.text = _num(p.pendolWidth);
    _ph.text = _num(p.pendolHeight);
    _nw.text = _num(p.neckWidth);
    _nd.text = _num(p.neckDepth);
  }

  void _applySizes() {
    final vals = [_w, _h, _pw, _ph, _nw, _nd].map(_parse).toList();
    if (vals.any((v) => v == null || v < 0)) {
      showMessage(context, 'اندازه‌ها را به سانتی‌متر و به‌صورت عدد معتبر وارد کنید.', error: true);
      return;
    }
    final p = part;
    final backup = p.toJson();
    p
      ..width = vals[0]!
      ..height = vals[1]!
      ..pendolWidth = vals[2]!
      ..pendolHeight = vals[3]!
      ..neckWidth = vals[4]!
      ..neckDepth = vals[5]!;
    final err = p.validate();
    if (err != null) {
      final old = PartDesign.fromJson(backup);
      p
        ..width = old.width
        ..height = old.height
        ..pendolWidth = old.pendolWidth
        ..pendolHeight = old.pendolHeight
        ..neckWidth = old.neckWidth
        ..neckDepth = old.neckDepth;
      showMessage(context, err, error: true);
      return;
    }
    _changed();
    showMessage(context, 'بوم با اندازه‌های واردشده ساخته شد.');
  }

  void _changed() {
    if (_design!.status == DesignStatus.approved) {
      _design!.status = DesignStatus.draft; // هر تغییر پس از تأیید، طرح را به پیش‌نویس برمی‌گرداند
    }
    setState(() => _dirty = true);
  }

  void _switchPart(PartKind k) {
    setState(() {
      _kind = k;
      _selected = {};
    });
    _fillSizeFields();
    _preload();
  }

  Future<void> _save({String? message}) async {
    final d = _design!;
    await widget.state.db.saveDesignJson(
      garmentId: widget.garment.id,
      invoiceId: widget.invoice.id,
      garmentCode: widget.garment.code,
      status: d.status,
      json: d.encode(),
    );
    if (!mounted) return;
    setState(() => _dirty = false);
    showMessage(context, message ?? 'پیش‌نویس ذخیره شد.');
  }

  Future<void> _approveAndExport() async {
    final a = _assets!;
    final d = _design!;
    if (d.usedParts.isEmpty) {
      showMessage(context, 'هنوز هیچ ابزاری روی بوم‌ها قرار نگرفته است.', error: true);
      return;
    }
    for (final k in d.usedParts) {
      final err = d.parts[k]!.validate();
      if (err != null) {
        showMessage(context, '${k.label}: $err', error: true);
        return;
      }
      final missing = d.parts[k]!.items.where((e) => !a.exists(e.kind, e.code)).map((e) => e.code).toSet();
      if (missing.isNotEmpty) {
        showMessage(context, '${k.label}: تصویر این کدها پیدا نشد: ${missing.join('، ')}', error: true);
        return;
      }
    }
    final folder = a.printOutputFolder;
    if (folder == null) {
      showMessage(context, 'پوشه خروجی چاپ تعریف نشده است. از «پوشه‌ها» مسیر خروجی چاپ را انتخاب کنید.', error: true);
      return;
    }
    final ok = await confirm(context, 'تأیید مشتری و خروجی چاپ',
        'طرح ${d.usedParts.map((e) => e.label).join('، ')} تأیید و فایل چاپ ساخته شود؟');
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final files = await guard(
      context,
      () => PrintExport.exportDesign(
        design: d,
        garmentCode: widget.garment.code.isEmpty ? widget.garment.id : widget.garment.code,
        assets: a,
        folder: folder,
      ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (files == null) return;
    d
      ..status = DesignStatus.approved
      ..approvedAt = nowIso()
      ..exportedFiles = files;
    await _save(message: 'تأیید مشتری و فایل چاپ ذخیره شد (${faDigits(files.length)} فایل).');
  }

  Future<void> _openFolders() async {
    final changed = await showFoldersDialog(context, widget.state.db);
    if (changed != true) return;
    final a = await AssetLibrary.load(widget.state.db);
    if (!mounted) return;
    setState(() => _assets = a);
    _preload();
  }

  // ---------------------------------------------------------------- عملیات ابزار
  Future<void> _addTool() async {
    final item = await showAddToolDialog(context, _assets!, part);
    if (item == null) return;
    part.items.add(item);
    await _assets!.image(item.kind, item.code);
    setState(() => _selected = {item.id});
    _changed();
  }

  Future<void> _addRow() async {
    final items = await showAddRowDialog(context, _assets!, part);
    if (items == null || items.isEmpty) return;
    part.items.addAll(items);
    setState(() => _selected = items.map((e) => e.id).toSet());
    _changed();
  }

  Future<void> _autoFront() => _applyAuto(showFrontAutoLayoutDialog(context, _assets!, part));

  Future<void> _autoBack() => _applyAuto(showBackAutoLayoutDialog(context, _assets!, part));

  Future<void> _applyAuto(Future<List<PlacedItem>?> dialog) async {
    final items = await dialog;
    if (items == null || !mounted) return;
    part.items.removeWhere((e) => e.group.startsWith(autoGroupPrefix));
    part.items.addAll(items);
    await _assets!.preload(items);
    if (!mounted) return;
    setState(() => _selected = {});
    _changed();
    showMessage(context, '${faDigits(items.length)} ابزار به‌صورت خودکار چیده شد.');
  }

  List<PlacedItem> get _sel => part.items.where((e) => _selected.contains(e.id)).toList();

  void _mirror() {
    final copies = [
      for (final e in _sel) e.copyWith(id: newId(), x: part.width - e.x, flipX: !e.flipX),
    ];
    part.items.addAll(copies);
    setState(() => _selected = copies.map((e) => e.id).toSet());
    _changed();
  }

  void _duplicate() {
    final copies = [for (final e in _sel) e.copyWith(id: newId(), x: e.x + 1, y: e.y + 1)];
    part.items.addAll(copies);
    setState(() => _selected = copies.map((e) => e.id).toSet());
    _changed();
  }

  void _delete() {
    part.items.removeWhere((e) => _selected.contains(e.id));
    setState(() => _selected = {});
    _changed();
  }

  void _resize(double factor) {
    for (final e in _sel) {
      e.widthCm = (e.widthCm * factor).clamp(0.2, 300).toDouble();
    }
    _changed();
  }

  void _rotate(double deg) {
    for (final e in _sel) {
      e.rotation = (e.rotation + deg) % 360;
    }
    _changed();
  }

  void _flip() {
    for (final e in _sel) {
      e.flipX = !e.flipX;
    }
    _changed();
  }

  void _centerH() {
    for (final e in _sel) {
      e.x = part.width / 2;
    }
    _changed();
  }

  Future<void> _clear() async {
    if (part.items.isEmpty) return;
    final ok = await confirm(context, 'پاک‌کردن بوم', 'همهٔ ابزارهای «${_kind.label}» حذف شود؟', ok: 'پاک‌کردن');
    if (!ok) return;
    part.items.clear();
    setState(() => _selected = {});
    _changed();
  }

  Future<bool> _confirmLeave() async {
    if (!_dirty) return true;
    return confirm(context, 'تغییرات ذخیره نشده', 'طرح ذخیره نشده است. بدون ذخیره خارج می‌شوید؟', ok: 'خروج');
  }

  // ---------------------------------------------------------------- رابط
  @override
  Widget build(BuildContext context) {
    final g = widget.garment;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _confirmLeave()) {
          _dirty = false;
          nav.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('طراحی لباس ${faDigits(g.code)} — ${g.modelName}'
              '${widget.invoice.customer.name.isEmpty ? '' : ' — ${widget.invoice.customer.name}'}'),
          actions: [
            if (_design != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Center(
                  child: StatusChip(DesignStatus.label(_design!.status),
                      color: _design!.status == DesignStatus.approved ? Colors.green.shade700 : Colors.orange.shade800),
                ),
              ),
            TextButton.icon(onPressed: _openFolders, icon: const Icon(Icons.folder_open), label: const Text('پوشه‌ها')),
            TextButton.icon(
              onPressed: _design == null || _busy ? null : () => _save(),
              icon: const Icon(Icons.save_outlined),
              label: const Text('ذخیره پیش‌نویس'),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: _design == null || _busy ? null : _approveAndExport,
              icon: const Icon(Icons.print_outlined),
              label: Text(_busy ? 'در حال آماده‌سازی قطعات چاپ…' : 'تأیید و خروجی چاپ'),
            ),
            const SizedBox(width: 12),
          ],
        ),
        body: _design == null || _assets == null
            ? const Center(child: CircularProgressIndicator())
            : Row(children: [
                SizedBox(width: 190, child: _partList()),
                const VerticalDivider(width: 1),
                Expanded(child: _canvasArea()),
                const VerticalDivider(width: 1),
                SizedBox(width: 320, child: _sidePanel()),
              ]),
      ),
    );
  }

  Widget _partList() {
    return ListView(children: [
      for (final k in PartKind.values)
        ListTile(
          dense: true,
          selected: k == _kind,
          title: Text(k.label),
          trailing: (_design!.parts[k]?.items.isNotEmpty ?? false)
              ? CircleAvatar(radius: 11, child: Text(faDigits(_design!.parts[k]!.items.length), style: const TextStyle(fontSize: 11)))
              : null,
          onTap: () => _switchPart(k),
        ),
      const Divider(),
      if (widget.garment.mainCode.isNotEmpty)
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text('کد تپهٔ فاکتور: ${faDigits(widget.garment.mainCode)}'),
        ),
      if (widget.garment.note.isNotEmpty)
        Padding(padding: const EdgeInsets.all(12), child: Text('توضیحات: ${widget.garment.note}')),
    ]);
  }

  Widget _canvasArea() {
    return Column(children: [
      Material(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            FilledButton.tonalIcon(onPressed: _addTool, icon: const Icon(Icons.add), label: const Text('افزودن ابزار')),
            FilledButton.tonalIcon(onPressed: _addRow, icon: const Icon(Icons.more_horiz), label: const Text('ردیف ابزار')),
            if (_kind == PartKind.front)
              FilledButton.tonalIcon(
                  onPressed: _autoFront, icon: const Icon(Icons.auto_awesome), label: const Text('چیدمان خودکار جیگ')),
            if (_kind == PartKind.back)
              FilledButton.tonalIcon(
                  onPressed: _autoBack, icon: const Icon(Icons.auto_awesome), label: const Text('رکب، دامن و یقه پشت')),
            const SizedBox(width: 8),
            _iconBtn(Icons.flip, 'قرینه (کپی در سمت دیگر)', _selected.isEmpty ? null : _mirror),
            _iconBtn(Icons.copy, 'تکثیر', _selected.isEmpty ? null : _duplicate),
            _iconBtn(Icons.swap_horiz, 'برگرداندن افقی', _selected.isEmpty ? null : _flip),
            _iconBtn(Icons.rotate_left, 'چرخش ۹۰ درجه', _selected.isEmpty ? null : () => _rotate(-90)),
            _iconBtn(Icons.zoom_in_map, 'کوچک‌تر کردن', _selected.isEmpty ? null : () => _resize(1 / 1.05)),
            _iconBtn(Icons.zoom_out_map, 'بزرگ‌تر کردن', _selected.isEmpty ? null : () => _resize(1.05)),
            _iconBtn(Icons.vertical_align_center, 'وسط‌چین افقی', _selected.isEmpty ? null : _centerH),
            _iconBtn(Icons.delete_outline, 'حذف', _selected.isEmpty ? null : _delete),
            _iconBtn(Icons.layers_clear, 'پاک‌کردن بوم', part.items.isEmpty ? null : _clear),
            const SizedBox(width: 12),
            const Icon(Icons.search, size: 18),
            SizedBox(
              width: 140,
              child: Slider(
                value: _zoom,
                min: 0.5,
                max: 4,
                divisions: 14,
                label: '${(_zoom * 100).round()}٪',
                onChanged: (v) => setState(() => _zoom = v),
              ),
            ),
          ]),
        ),
      ),
      const Divider(height: 1),
      Expanded(
        child: Container(
          color: const Color(0xFFECE7E1),
          child: PartCanvas(
            key: ValueKey(_kind),
            part: part,
            assets: _assets!,
            selected: _selected,
            zoom: _zoom,
            onSelect: (ids) => setState(() => _selected = ids),
            onChanged: _changed,
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.all(4),
        child: Text(
          '${_kind.label}: ${faDigits(part.width)} × ${faDigits(part.height)} سانتی‌متر · '
          '${faDigits(part.items.length)} ابزار · کلیدهای جهت برای جابه‌جایی ۱ میلی‌متری (با Shift یک سانتی‌متر)، Delete برای حذف',
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
      ),
    ]);
  }

  Widget _iconBtn(IconData icon, String tip, VoidCallback? onTap) =>
      IconButton(tooltip: tip, icon: Icon(icon), onPressed: onTap);

  Widget _sizeField(TextEditingController c, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
          controller: c,
          textAlign: TextAlign.center,
          decoration: InputDecoration(labelText: label, suffixText: 'سانتی‌متر'),
          onSubmitted: (_) => _applySizes(),
        ),
      );

  Widget _sidePanel() {
    final sel = _sel;
    return ListView(padding: const EdgeInsets.all(12), children: [
      SectionCard(
        title: 'اندازه‌های ${_kind.label}',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: _sizeField(_w, 'عرض')),
            const SizedBox(width: 8),
            Expanded(child: _sizeField(_h, 'طول')),
          ]),
          if (_kind == PartKind.front)
            Row(children: [
              Expanded(child: _sizeField(_pw, 'عرض پندول')),
              const SizedBox(width: 8),
              Expanded(child: _sizeField(_ph, 'طول پندول')),
            ]),
          if (_kind == PartKind.front || _kind == PartKind.back)
            Row(children: [
              Expanded(child: _sizeField(_nw, 'عرض یقه')),
              const SizedBox(width: 8),
              Expanded(child: _sizeField(_nd, 'عمق یقه')),
            ]),
          OutlinedButton(onPressed: _applySizes, child: const Text('اعمال اندازه‌ها')),
        ]),
      ),
      if (sel.length == 1) _itemEditor(sel.first),
      if (sel.length > 1)
        SectionCard(
          title: '${faDigits(sel.length)} ابزار انتخاب شده',
          child: const Text('با کشیدن یا کلیدهای جهت، همه با هم جابه‌جا می‌شوند. با Shift یا Ctrl انتخاب را کم و زیاد کنید.'),
        ),
      SectionCard(
        title: 'پوشه‌های تصاویر',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final k in AssetKind.values)
            Text('${k.label}: ${_assets!.folder(k) == null ? 'انتخاب نشده' : '${faDigits(_assets!.count(k))} تصویر'}',
                style: TextStyle(color: _assets!.folder(k) == null ? Colors.grey : null)),
          Text('خروجی چاپ: ${_assets!.printOutputFolder ?? 'انتخاب نشده'}',
              style: TextStyle(color: _assets!.printOutputFolder == null ? Colors.red : null)),
        ]),
      ),
      if (_design!.exportedFiles.isNotEmpty && _design!.status == DesignStatus.approved)
        SectionCard(
          title: 'فایل‌های چاپ',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final f in _design!.exportedFiles)
              SelectableText(f, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 11)),
          ]),
        ),
    ]);
  }

  Widget _itemEditor(PlacedItem item) {
    return SectionCard(
      title: 'ابزار ${faDigits(item.code)} (${item.kind.label})',
      child: _ItemFields(
        key: ValueKey('${item.id}-${item.x}-${item.y}-${item.widthCm}-${item.rotation}'),
        item: item,
        missing: !_assets!.exists(item.kind, item.code),
        onApply: () async {
          await _assets!.image(item.kind, item.code);
          _changed();
        },
      ),
    );
  }
}

/// ویرایش دقیق عددی یک ابزار
class _ItemFields extends StatefulWidget {
  const _ItemFields({super.key, required this.item, required this.missing, required this.onApply});
  final PlacedItem item;
  final bool missing;
  final VoidCallback onApply;

  @override
  State<_ItemFields> createState() => _ItemFieldsState();
}

class _ItemFieldsState extends State<_ItemFields> {
  late final _code = TextEditingController(text: widget.item.code);
  late final _x = TextEditingController(text: faDigits(widget.item.x.toStringAsFixed(1)));
  late final _y = TextEditingController(text: faDigits(widget.item.y.toStringAsFixed(1)));
  late final _w = TextEditingController(text: faDigits(widget.item.widthCm.toStringAsFixed(1)));
  late final _r = TextEditingController(text: faDigits(widget.item.rotation.toStringAsFixed(0)));

  double? _p(TextEditingController c) => double.tryParse(enDigits(c.text.trim()).replaceAll('٫', '.'));

  void _apply() {
    final x = _p(_x), y = _p(_y), w = _p(_w), r = _p(_r);
    if (x == null || y == null || w == null || w <= 0 || r == null || _code.text.trim().isEmpty) {
      showMessage(context, 'مقادیر را به‌صورت عدد معتبر وارد کنید.', error: true);
      return;
    }
    widget.item
      ..code = enDigits(_code.text.trim())
      ..x = x
      ..y = y
      ..widthCm = w
      ..rotation = r;
    widget.onApply();
  }

  Widget _f(TextEditingController c, String label) => Expanded(
        child: TextField(
          controller: c,
          textAlign: TextAlign.center,
          decoration: InputDecoration(labelText: label),
          onSubmitted: (_) => _apply(),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.missing)
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text('این کد در پوشهٔ انتخاب‌شده پیدا نشد.', style: TextStyle(color: Colors.red)),
        ),
      Row(children: [_f(_code, 'کد ابزار'), const SizedBox(width: 8), _f(_r, 'چرخش °')]),
      const SizedBox(height: 8),
      Row(children: [_f(_x, 'x از چپ'), const SizedBox(width: 8), _f(_y, 'y از بالا')]),
      const SizedBox(height: 8),
      Row(children: [_f(_w, 'عرض (سانتی‌متر)'), const SizedBox(width: 8), const Spacer()]),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: _apply, child: const Text('اعمال')),
    ]);
  }
}
