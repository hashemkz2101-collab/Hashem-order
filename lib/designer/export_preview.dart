// پیش‌نمایش خروجی چاپ: همان چیدمان رول (قطعه‌های انتخاب‌شده با تعدادشان) قبل از ساخت فایل
import 'package:flutter/material.dart';

import '../core/format.dart';
import 'asset_library.dart';
import 'layout_painter.dart';
import 'print_export.dart';

/// true یعنی کاربر «تأیید و ساخت فایل» را زده است
Future<bool> showExportPreview(
  BuildContext context, {
  required List<ExportItem> items,
  required double paperWidthCm,
  required AssetLibrary assets,
}) async {
  final RollArrangement arr;
  try {
    arr = PrintExport.arrange(items, paperWidthCm);
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))));
    return false;
  }
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 980, maxHeight: 760),
        child: _ExportPreview(arr: arr, paperWidthCm: paperWidthCm, assets: assets),
      ),
    ),
  );
  return ok == true;
}

class _ExportPreview extends StatelessWidget {
  const _ExportPreview({required this.arr, required this.paperWidthCm, required this.assets});
  final RollArrangement arr;
  final double paperWidthCm;
  final AssetLibrary assets;

  @override
  Widget build(BuildContext context) {
    final names = <String, int>{};
    for (final (it, _) in arr.placed) {
      names[it.name] = (names[it.name] ?? 0) + 1;
    }
    final summary = names.entries.map((e) => '${e.key} ${faDigits(e.value)}').join(' + ');
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Expanded(
            child: Text(
              'پیش‌نمایش خروجی: $summary\nکاغذ ${faDigits(paperWidthCm.toStringAsFixed(0))} سانتی‌متر عرض · '
              'طول فایل ${faDigits(arr.heightCm.toStringAsFixed(1))} سانتی‌متر',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('انصراف')),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.print),
            label: const Text('تأیید و ساخت فایل'),
          ),
        ]),
      ),
      const Divider(height: 1),
      Expanded(
        child: Container(
          color: Colors.grey.shade400,
          child: LayoutBuilder(builder: (context, c) {
            // مقیاس: کل رول در عرض پنجره جا شود؛ با زوم/جابه‌جایی می‌شود جزئیات را دید
            final scale = ((c.maxWidth - 24) / paperWidthCm).clamp(1.0, 40.0);
            final size = Size(paperWidthCm * scale, arr.heightCm * scale);
            return InteractiveViewer(
              constrained: false,
              minScale: 0.4,
              maxScale: 6,
              boundaryMargin: const EdgeInsets.all(400),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: size.width,
                  height: size.height,
                  child: CustomPaint(painter: _RollPainter(arr, assets, scale, paperWidthCm)),
                ),
              ),
            );
          }),
        ),
      ),
    ]);
  }
}

class _RollPainter extends CustomPainter {
  _RollPainter(this.arr, this.assets, this.scale, this.paperWidthCm);
  final RollArrangement arr;
  final AssetLibrary assets;
  final double scale;
  final double paperWidthCm;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    for (final (part, offset) in arr.placed) {
      canvas.save();
      canvas.translate(offset.dx * scale, offset.dy * scale);
      final crop = part.crop;
      if (crop != null) {
        canvas.clipRect(Rect.fromLTWH(0, 0, crop.width * scale, crop.height * scale));
        canvas.translate(-crop.left * scale, -crop.top * scale);
      }
      LayoutPainter(layout: part.layout, assets: assets, scale: scale)
          .paint(canvas, Size(part.layout.widthCm * scale, part.layout.heightCm * scale));
      canvas.restore();
      // قاب نازک دور هر قطعه برای دیدن جای آن
      final r = Rect.fromLTWH(offset.dx * scale, offset.dy * scale, part.widthCm * scale, part.heightCm * scale);
      canvas.drawRect(r, Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0x55000000)
        ..strokeWidth = 0.8);
      final tp = TextPainter(
        text: TextSpan(text: part.name, style: const TextStyle(color: Color(0xFF666666), fontSize: 11)),
        textDirection: TextDirection.rtl,
      )..layout();
      tp.paint(canvas, r.topLeft + const Offset(3, 2));
    }
  }

  @override
  bool shouldRepaint(covariant _RollPainter old) => true;
}
