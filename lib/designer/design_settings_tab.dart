// تنظیمات طراحی: رنج اندازه‌ها، نوع چاپ، مبالغ، کاتالوگ ابزارهای ثابت و تعریف مدل‌ها
import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../models/models.dart';
import '../widgets/ui.dart';
import 'model_catalog.dart';
import 'model_preset_dialog.dart';
import 'size_rules.dart';
import 'stages/common.dart';

class DesignSettingsTab extends StatefulWidget {
  const DesignSettingsTab({super.key, required this.state});
  final AppState state;

  @override
  State<DesignSettingsTab> createState() => _DesignSettingsTabState();
}

class _DesignSettingsTabState extends State<DesignSettingsTab> {
  late final DesignStore _store = DesignStore(widget.state.db);
  DesignSettings? _s;
  List<PrintType> _printTypes = [];
  List<GarmentModel> _models = [];
  Set<String> _defined = {};
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await _store.settings();
    final pt = await widget.state.db.printTypes();
    final ms = await widget.state.db.models();
    final defined = <String>{};
    for (final m in ms) {
      if (await _store.hasPreset(m.id)) defined.add(m.id);
    }
    if (!mounted) return;
    setState(() {
      _s = s;
      _printTypes = pt;
      _models = ms;
      _defined = defined;
      _dirty = false;
    });
  }

  void _set(void Function() f) => setState(() {
        f();
        _dirty = true;
      });

  Future<void> _save() async {
    await guard(context, () => _store.saveSettings(_s!), success: 'تنظیمات طراحی ذخیره شد.');
    if (mounted) setState(() => _dirty = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    if (s == null) return const Center(child: CircularProgressIndicator());
    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [
        const Expanded(child: Text('این تنظیمات در برنامهٔ قبلی از پنل مرکزی می‌آمد.')),
        FilledButton.icon(onPressed: _dirty ? _save : null, icon: const Icon(Icons.save), label: const Text('ذخیره')),
      ]),
      const SizedBox(height: 12),
      SectionCard(
        title: 'رنج اندازه‌ها بر اساس طول بدن (سانتی‌متر)',
        actions: [
          TextButton(
            onPressed: () => _set(() {
              s.ranges
                ..clear()
                ..addAll(PartSizeRange.defaults());
            }),
            child: const Text('پیش‌فرض'),
          ),
          TextButton(
            onPressed: () => _set(() => s.ranges.add(PartSizeRange.fromJson({
                  'minBodyLengthCm': s.ranges.isEmpty ? 0 : s.ranges.last.maxBodyLengthCm,
                  'maxBodyLengthCm': (s.ranges.isEmpty ? 0 : s.ranges.last.maxBodyLengthCm) + 30,
                }))),
            child: const Text('افزودن رنج'),
          ),
        ],
        child: Column(children: [
          for (var i = 0; i < s.ranges.length; i++) _rangeRow(s, i),
        ]),
      ),
      SectionCard(
        title: 'انواع چاپ',
        child: Column(children: [
          for (final p in _printTypes)
            SwitchListTile(
              title: Text(p.name),
              subtitle: const Text('روشن: طراحی کامل (کامپیوتری) — خاموش: فقط آستین (دستی)'),
              value: s.isComputer(p.id, p.name),
              onChanged: (v) => _set(() => s.computerPrintTypes[p.id] = v),
            ),
          if (_printTypes.isEmpty) const Text('ابتدا در زبانهٔ «انواع چاپ» نوع چاپ تعریف کنید (قیمت‌ها همان‌جاست).'),
        ]),
      ),
      SectionCard(
        title: 'مبالغ پیش‌فرض',
        child: wrapFields([
          NumField(label: 'جان‌تک', suffix: 'تومان', width: 170, value: s.janTakFee.toDouble(),
              onChanged: (v) => _set(() => s.janTakFee = v.round())),
          NumField(label: 'ول', suffix: 'تومان', width: 170, value: s.volFee.toDouble(),
              onChanged: (v) => _set(() => s.volFee = v.round())),
          NumField(label: 'مبلغ اضافی روسری', suffix: 'تومان', width: 170, value: s.scarfFee.toDouble(),
              onChanged: (v) => _set(() => s.scarfFee = v.round())),
        ]),
      ),
      SectionCard(
        title: 'کاتالوگ کد ابزارهای ثابت',
        actions: [TextButton(onPressed: () => _set(() => s.catalog = FixedToolCatalog.defaults()), child: const Text('پیش‌فرض'))],
        child: Column(children: [
          for (final k in FixedToolKind.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: TextValueField(
                key: ValueKey('cat-${k.name}-${s.catalog.hashCode}'),
                label: '${k.label} (با ویرگول جدا کنید)',
                value: s.catalog.codes[k]!.join(', '),
                onChanged: (v) => _set(() => s.catalog.codes[k] =
                    v.split(RegExp(r'[,،\s]+')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList()),
              ),
            ),
        ]),
      ),
      SectionCard(
        title: 'تعریف ابزارهای مدل‌ها',
        child: Column(children: [
          for (final m in _models)
            ListTile(
              dense: true,
              leading: Icon(_defined.contains(m.id) ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: _defined.contains(m.id) ? Colors.green : Colors.grey),
              title: Text('${faDigits(m.code)} — ${m.name}'),
              subtitle: Text(_defined.contains(m.id) ? 'تعریف شده' : 'تعریف نشده (پیش‌فرض دسته استفاده می‌شود)'),
              trailing: OutlinedButton(onPressed: () => _editModel(m), child: const Text('ویرایش')),
            ),
          if (_models.isEmpty) const Text('ابتدا در زبانهٔ «مدل‌ها» مدل تعریف کنید.'),
        ]),
      ),
    ]);
  }

  Widget _rangeRow(DesignSettings s, int i) {
    final r = s.ranges[i];
    Widget f(String label, double v, void Function(double) set) =>
        NumField(key: ValueKey('r$i-$label-${s.ranges.length}'), label: label, value: v, width: 92, onChanged: (x) => _set(() => set(x)));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Expanded(
          child: wrapFields([
            f('از طول', r.minBodyLengthCm, (x) => r.minBodyLengthCm = x),
            f('تا طول', r.maxBodyLengthCm, (x) => r.maxBodyLengthCm = x),
            f('عرض آستین', r.sleeveWidthCm, (x) => r.sleeveWidthCm = x),
            f('طول آستین', r.sleeveLengthCm, (x) => r.sleeveLengthCm = x),
            f('عرض شلوار', r.pantsWidthCm, (x) => r.pantsWidthCm = x),
            f('طول شلوار', r.pantsLengthCm, (x) => r.pantsLengthCm = x),
            f('عرض تک', r.takWidthCm, (x) => r.takWidthCm = x),
            f('طول تک', r.takLengthCm, (x) => r.takLengthCm = x),
            f('طول زیح', r.jigLengthCm, (x) => r.jigLengthCm = x),
            f('عرض یقه', r.collarWidthCm, (x) => r.collarWidthCm = x),
            f('طول یقه', r.collarLengthCm, (x) => r.collarLengthCm = x),
          ]),
        ),
        IconButton(
          onPressed: s.ranges.length <= 1 ? null : () => _set(() => s.ranges.removeAt(i)),
          icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
        ),
      ]),
    );
  }

  Future<void> _editModel(GarmentModel m) async {
    final p = await _store.preset(m.id, hint: m.name);
    if (!mounted) return;
    final res = await showModelPresetDialog(context, preset: p, title: m.name, catalog: _s!.catalog);
    if (res == null) return;
    await _store.savePreset(res);
    if (mounted) setState(() => _defined.add(m.id));
  }
}
