import '../../core/ui_colors.dart';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/shelves.dart';
import '../../models/models.dart';
import '../../widgets/ui.dart';

class BranchTab extends StatefulWidget {
  const BranchTab({super.key, required this.state});
  final AppState state;

  @override
  State<BranchTab> createState() => _BranchTabState();
}

class _BranchTabState extends State<BranchTab> {
  late final Map<String, TextEditingController> f;
  String _logo = '';
  bool _dark = false;
  late List<ShelfUnit> _units;

  @override
  void initState() {
    super.initState();
    final s = widget.state.settings;
    _logo = s.logoPath;
    _dark = s.darkTheme;
    _units = s.shelfUnits.map((e) => e.copy()).toList();
    TextEditingController t(String v) => TextEditingController(text: v);
    TextEditingController m(int v) => TextEditingController(text: v == 0 ? '' : money(v, withUnit: false));
    f = {
      'complex': t(s.complexName),
      'branch': t(s.branchName),
      'phone': t(s.phone),
      'address': t(s.address),
      'footer': t(s.invoiceFooter),
      'scarf': m(s.scarfPrice),
      'jantak': m(s.jantakPrice),
      'cutting': m(s.cuttingPrice),
    };
  }

  Future<void> _save() async {
    final old = widget.state.settings;
    if (f['branch']!.text.trim().isEmpty) {
      showMessage(context, 'نام شعبه را وارد کنید.', error: true);
      return;
    }
    final names = <String>{};
    for (var i = 0; i < _units.length; i++) {
      final u = _units[i];
      final err = u.validate();
      if (err != null) {
        showMessage(context, 'قفسهٔ ${faDigits(i + 1)}: $err', error: true);
        return;
      }
      if (_units.length > 1 && u.name.trim().isEmpty) {
        showMessage(context, 'وقتی بیش از یک نوع قفسه دارید، برای هر کدام نامی بنویسید.', error: true);
        return;
      }
      if (!names.add(u.name.trim())) {
        showMessage(context, 'نام قفسه‌ها نباید تکراری باشد.', error: true);
        return;
      }
    }
    if (_units.isEmpty) {
      showMessage(context, 'حداقل یک نوع قفسه لازم است.', error: true);
      return;
    }
    final s = BranchSettings(
      complexName: f['complex']!.text.trim(),
      branchName: f['branch']!.text.trim(),
      branchCode: old.branchCode,
      phone: f['phone']!.text.trim(),
      address: f['address']!.text.trim(),
      invoiceFooter: f['footer']!.text.trim(),
      logoPath: _logo,
      darkTheme: _dark,
      scarfPrice: parseInt(f['scarf']!.text) ?? 0,
      jantakPrice: parseInt(f['jantak']!.text) ?? 0,
      cuttingPrice: parseInt(f['cutting']!.text) ?? 0,
      shelfRows: _units.first.rows,
      shelfColumns: _units.first.cols,
      shelves: _units,
    );
    await guard(context, () => widget.state.saveSettings(s), success: 'تنظیمات ذخیره شد.');
  }

  Widget _unitEditor(int i) {
    final u = _units[i];
    final sample = u.rows > 0 && u.cols > 0 ? faDigits('${u.code(0, 0)}  …  ${u.code(u.rows - 1, u.cols - 1)}') : '';
    return Container(
      key: ObjectKey(u),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(border: Border.all(color: Ui.line2), borderRadius: BorderRadius.circular(8)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(
            width: 180,
            child: TextFormField(
              initialValue: u.name,
              decoration: const InputDecoration(labelText: 'نام قفسه'),
              onChanged: (v) => setState(() => u.name = v),
            ),
          ),
          SizedBox(
            width: 110,
            child: TextFormField(
              initialValue: faDigits(u.rows),
              decoration: const InputDecoration(labelText: 'تعداد ردیف'),
              onChanged: (v) => setState(() => u.rows = parseInt(v) ?? 0),
            ),
          ),
          SizedBox(
            width: 110,
            child: TextFormField(
              initialValue: faDigits(u.cols),
              decoration: const InputDecoration(labelText: 'تعداد ستون'),
              onChanged: (v) => setState(() => u.cols = parseInt(v) ?? 0),
            ),
          ),
          SizedBox(
            width: 250,
            child: DropdownButtonFormField<String>(
              value: u.letters,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'نوع برچسب'),
              items: const [
                DropdownMenuItem(value: ShelfUnit.lettersNone, child: Text('ردیف عدد، ستون عدد')),
                DropdownMenuItem(value: ShelfUnit.lettersRows, child: Text('ردیف حرف، ستون عدد')),
                DropdownMenuItem(value: ShelfUnit.lettersCols, child: Text('ردیف عدد، ستون حرف')),
              ],
              onChanged: (v) => setState(() => u.letters = v ?? ShelfUnit.lettersNone),
            ),
          ),
          if (_units.length > 1)
            IconButton(
              tooltip: 'حذف این قفسه',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => setState(() => _units.removeAt(i)),
            ),
        ]),
        const SizedBox(height: 6),
        Text('نمونه کد خانه‌ها: $sample', style:  TextStyle(color: Ui.muted, fontSize: 12)),
      ]),
    );
  }

  Widget _text(String key, String label, {int lines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(controller: f[key], maxLines: lines, decoration: InputDecoration(labelText: label)),
      );

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      Align(
        alignment: Alignment.topRight,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SectionCard(
              title: 'اطلاعات شعبه',
              child: Column(children: [
                _text('complex', 'نام مجموعه'),
                _text('branch', 'نام شعبه *'),
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    enabled: false,
                    controller: TextEditingController(text: widget.state.settings.branchCode),
                    decoration: const InputDecoration(
                        labelText: 'کد شعبه', helperText: 'کد شعبه بعد از راه‌اندازی قابل تغییر نیست.'),
                  ),
                ),
                _text('phone', 'تلفن'),
                _text('address', 'آدرس', lines: 2),
                _text('footer', 'متن پایین فاکتور', lines: 2),
                Row(children: [
                  Container(
                    width: 96,
                    height: 64,
                    decoration: BoxDecoration(border: Border.all(color: Ui.line)),
                    alignment: Alignment.center,
                    child: _logo.isNotEmpty && File(_logo).existsSync()
                        ? Image.file(File(_logo), fit: BoxFit.contain)
                        :  Text('بدون لوگو', style: TextStyle(color: Ui.muted)),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final x = await openFile(acceptedTypeGroups: const [
                        XTypeGroup(label: 'تصویر', extensions: ['png', 'jpg', 'jpeg']),
                      ]);
                      if (x != null) setState(() => _logo = x.path);
                    },
                    icon: const Icon(Icons.image),
                    label: const Text('انتخاب لوگوی فروشگاه (برای چاپ فاکتور)'),
                  ),
                  if (_logo.isNotEmpty)
                    IconButton(
                      tooltip: 'حذف لوگو',
                      onPressed: () => setState(() => _logo = ''),
                      icon: const Icon(Icons.close),
                    ),
                ]),
              ]),
            ),
            SectionCard(
              title: 'قیمت گزینه‌های لباس',
              child: Column(children: [
                MoneyField(controller: f['scarf']!, label: 'مبلغ اضافی روسری'),
                const SizedBox(height: 10),
                MoneyField(controller: f['jantak']!, label: 'مبلغ جان‌تک'),
                const SizedBox(height: 10),
                MoneyField(controller: f['cutting']!, label: 'مبلغ برش'),
              ]),
            ),
            SectionCard(
              title: 'ظاهر برنامه',
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('تم تاریک (سرمه‌ای و طلایی)'),
                subtitle: const Text('بعد از «ذخیره» اعمال می‌شود و برنامه به صفحهٔ خانه برمی‌گردد.'),
                value: _dark,
                onChanged: (v) => setState(() => _dark = v),
              ),
            ),
            SectionCard(
              title: 'قفسه‌ها',
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                 Text(
                    'هر نوع قفسه ردیف و ستون خودش را دارد. یکی از ردیف یا ستون می‌تواند حرف انگلیسی (A، B، …) باشد و دیگری عدد.',
                    style: TextStyle(color: Ui.muted)),
                const SizedBox(height: 8),
                for (var i = 0; i < _units.length; i++) _unitEditor(i),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _units.add(ShelfUnit(name: 'قفسه ${faDigits(_units.length + 1)}'))),
                    icon: const Icon(Icons.add),
                    label: const Text('افزودن نوع قفسه'),
                  ),
                ),
              ]),
            ),
            FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save), label: const Text('ذخیره تنظیمات')),
          ]),
        ),
      ),
    ]);
  }
}
