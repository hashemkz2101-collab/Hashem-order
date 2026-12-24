import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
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

  @override
  void initState() {
    super.initState();
    final s = widget.state.settings;
    _logo = s.logoPath;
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
      'rows': t(faDigits(s.shelfRows)),
      'cols': t(faDigits(s.shelfColumns)),
    };
  }

  Future<void> _save() async {
    final old = widget.state.settings;
    final rows = parseInt(f['rows']!.text) ?? 0;
    final cols = parseInt(f['cols']!.text) ?? 0;
    if (f['branch']!.text.trim().isEmpty) {
      showMessage(context, 'نام شعبه را وارد کنید.', error: true);
      return;
    }
    if (rows < 1 || rows > 26 || cols < 1 || cols > 40) {
      showMessage(context, 'ردیف قفسه بین ۱ تا ۲۶ و ستون بین ۱ تا ۴۰ باشد.', error: true);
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
      scarfPrice: parseInt(f['scarf']!.text) ?? 0,
      jantakPrice: parseInt(f['jantak']!.text) ?? 0,
      cuttingPrice: parseInt(f['cutting']!.text) ?? 0,
      shelfRows: rows,
      shelfColumns: cols,
    );
    await guard(context, () => widget.state.saveSettings(s), success: 'تنظیمات ذخیره شد.');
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
                    decoration: BoxDecoration(border: Border.all(color: Colors.black26)),
                    alignment: Alignment.center,
                    child: _logo.isNotEmpty && File(_logo).existsSync()
                        ? Image.file(File(_logo), fit: BoxFit.contain)
                        : const Text('بدون لوگو', style: TextStyle(color: Colors.black54)),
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
              title: 'قفسه‌ها',
              child: Row(children: [
                Expanded(child: _text('rows', 'تعداد ردیف (۱ تا ۲۶)')),
                const SizedBox(width: 12),
                Expanded(child: _text('cols', 'تعداد ستون')),
              ]),
            ),
            FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save), label: const Text('ذخیره تنظیمات')),
          ]),
        ),
      ),
    ]);
  }
}
