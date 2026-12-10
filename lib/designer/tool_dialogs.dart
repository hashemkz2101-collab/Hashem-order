// پنجره‌های افزودن ابزار و ردیف ابزار
import 'package:flutter/material.dart';

import '../core/format.dart';
import '../widgets/ui.dart';
import 'asset_library.dart';
import 'design_models.dart';

double? _num(String s) {
  final t = enDigits(s.trim()).replaceAll('٫', '.');
  if (t.isEmpty) return null;
  return double.tryParse(t);
}

String _fmt(double v) => faDigits(v.toStringAsFixed(1));

/// انتخاب نوع پوشه و کد، با نمایش وضعیت پیدا شدن تصویر
class _CodePicker extends StatefulWidget {
  const _CodePicker({required this.assets, required this.kind, required this.code, required this.onKind});
  final AssetLibrary assets;
  final AssetKind kind;
  final TextEditingController code;
  final ValueChanged<AssetKind> onKind;

  @override
  State<_CodePicker> createState() => _CodePickerState();
}

class _CodePickerState extends State<_CodePicker> {
  @override
  Widget build(BuildContext context) {
    final a = widget.assets;
    final found = widget.code.text.trim().isNotEmpty && a.exists(widget.kind, widget.code.text);
    final suggestions = a.codes(widget.kind);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DropdownButtonFormField<AssetKind>(
        value: widget.kind,
        decoration: const InputDecoration(labelText: 'منبع'),
        items: [
          for (final k in AssetKind.values)
            DropdownMenuItem(
              value: k,
              child: Text('${k.label} (${a.folder(k) == null ? 'پوشه انتخاب نشده' : '${faDigits(a.count(k))} تصویر'})'),
            ),
        ],
        onChanged: (k) {
          if (k != null) widget.onKind(k);
        },
      ),
      const SizedBox(height: 10),
      TextField(
        controller: widget.code,
        autofocus: true,
        textDirection: TextDirection.ltr,
        decoration: InputDecoration(
          labelText: 'کد ابزار',
          suffixIcon: widget.code.text.trim().isEmpty
              ? null
              : Icon(found ? Icons.check_circle : Icons.error_outline, color: found ? Colors.green : Colors.red),
          helperText: widget.code.text.trim().isEmpty || found ? null : 'این کد در پوشهٔ انتخاب‌شده پیدا نشد.',
        ),
        onChanged: (_) => setState(() {}),
      ),
      if (suggestions.isNotEmpty) ...[
        const SizedBox(height: 6),
        SizedBox(
          height: 86,
          child: SingleChildScrollView(
            child: Wrap(spacing: 4, runSpacing: 4, children: [
              for (final c in suggestions.take(200))
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(c, textDirection: TextDirection.ltr),
                  onPressed: () => setState(() => widget.code.text = c),
                ),
            ]),
          ),
        ),
      ],
    ]);
  }
}

/// افزودن یک ابزار به بوم
Future<PlacedItem?> showAddToolDialog(BuildContext context, AssetLibrary assets, PartDesign part) {
  final code = TextEditingController();
  final x = TextEditingController(text: _fmt(part.width / 2));
  final y = TextEditingController(text: _fmt(part.height / 2));
  final w = TextEditingController();
  var kind = AssetKind.tools;
  return showDialog<PlacedItem>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (d, setLocal) => AlertDialog(
        title: const Text('افزودن ابزار'),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _CodePicker(assets: assets, kind: kind, code: code, onKind: (k) => setLocal(() => kind = k)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: TextField(controller: x, decoration: const InputDecoration(labelText: 'x مرکز (از چپ)'))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: y, decoration: const InputDecoration(labelText: 'y مرکز (از بالا)'))),
                const SizedBox(width: 8),
                Expanded(
                    child: TextField(
                        controller: w,
                        decoration: const InputDecoration(labelText: 'عرض', hintText: 'اندازهٔ اصلی'))),
              ]),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('انصراف')),
          FilledButton(
            onPressed: () async {
              final c = code.text.trim();
              if (c.isEmpty) {
                showMessage(d, 'کد ابزار را وارد کنید.', error: true);
                return;
              }
              if (!assets.exists(kind, c)) {
                showMessage(d, 'این کد در پوشهٔ انتخاب‌شده پیدا نشد.', error: true);
                return;
              }
              final natural = await assets.naturalWidthCm(kind, c) ?? 5;
              final width = _num(w.text) ?? natural;
              if (!d.mounted) return;
              Navigator.pop(
                d,
                PlacedItem(
                  id: newId(),
                  code: enDigits(c),
                  kind: kind,
                  x: _num(x.text) ?? part.width / 2,
                  y: _num(y.text) ?? part.height / 2,
                  widthCm: width,
                ),
              );
            },
            child: const Text('افزودن'),
          ),
        ],
      ),
    ),
  );
}

/// افزودن یک ردیف افقی از یک ابزار با فاصلهٔ ثابت
Future<List<PlacedItem>?> showAddRowDialog(BuildContext context, AssetLibrary assets, PartDesign part) {
  final code = TextEditingController();
  final count = TextEditingController(text: '۵');
  final gap = TextEditingController(text: '۰');
  final y = TextEditingController(text: _fmt(part.height / 2));
  final startX = TextEditingController();
  final w = TextEditingController();
  var kind = AssetKind.tools;
  var centered = true;
  return showDialog<List<PlacedItem>>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (d, setLocal) => AlertDialog(
        title: const Text('ردیف ابزار'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _CodePicker(assets: assets, kind: kind, code: code, onKind: (k) => setLocal(() => kind = k)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: TextField(controller: count, decoration: const InputDecoration(labelText: 'تعداد'))),
                const SizedBox(width: 8),
                Expanded(
                    child: TextField(
                        controller: gap, decoration: const InputDecoration(labelText: 'فاصله بین ابزارها (سانتی‌متر)'))),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                    child: TextField(controller: y, decoration: const InputDecoration(labelText: 'فاصله از بالا (y مرکز)'))),
                const SizedBox(width: 8),
                Expanded(
                    child: TextField(
                        controller: w,
                        decoration: const InputDecoration(labelText: 'عرض هر ابزار', hintText: 'اندازهٔ اصلی'))),
              ]),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('وسط‌چین نسبت به خط وسط'),
                value: centered,
                onChanged: (v) => setLocal(() => centered = v),
              ),
              if (!centered)
                TextField(
                    controller: startX,
                    decoration: const InputDecoration(labelText: 'شروع از چپ (x مرکز اولین ابزار)')),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('انصراف')),
          FilledButton(
            onPressed: () async {
              final c = code.text.trim();
              final n = (_num(count.text) ?? 0).round();
              final g = _num(gap.text) ?? 0;
              if (c.isEmpty || !assets.exists(kind, c)) {
                showMessage(d, 'یک کد معتبر از منبع انتخاب‌شده وارد کنید.', error: true);
                return;
              }
              if (n < 1 || n > 200) {
                showMessage(d, 'تعداد باید بین ۱ تا ۲۰۰ باشد.', error: true);
                return;
              }
              final natural = await assets.naturalWidthCm(kind, c) ?? 5;
              final width = _num(w.text) ?? natural;
              final step = width + g;
              final total = n * width + (n - 1) * g;
              final first = centered ? (part.width - total) / 2 + width / 2 : (_num(startX.text) ?? width / 2);
              final group = newId();
              final cy = _num(y.text) ?? part.height / 2;
              final items = [
                for (var i = 0; i < n; i++)
                  PlacedItem(
                    id: newId(),
                    code: enDigits(c),
                    kind: kind,
                    x: first + i * step,
                    y: cy,
                    widthCm: width,
                    group: group,
                  ),
              ];
              if (!d.mounted) return;
              Navigator.pop(d, items);
            },
            child: const Text('افزودن ردیف'),
          ),
        ],
      ),
    ),
  );
}
