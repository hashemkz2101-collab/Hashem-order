// رنگ‌های وابسته به تم (روشن/تاریک) برای جاهایی که رنگ ثابت در کد نوشته شده بود.
import 'package:flutter/material.dart';

class Ui {
  /// با هر ساخت برنامه از تنظیمات شعبه مقدار می‌گیرد (تغییر تم کل برنامه را دوباره می‌سازد)
  static bool dark = false;

  static const Color gold = Color(0xFFD9A441);
  static const Color goldLight = Color(0xFFE8C36A);
  static const Color navy = Color(0xFF031A33);
  static const Color panel = Color(0xFF0A2A4D);
  static const Color blue = Color(0xFF0B4A7A);
  static const Color canvasOuter = Color(0xFF0D3B6B);
  static const Color patternLine = Color(0xFF14497A);

  static Color get muted => dark ? Colors.white70 : Colors.black54;
  static Color get faint => dark ? Colors.white54 : Colors.black45;
  static Color get line => dark ? Colors.white24 : Colors.black26;
  static Color get line2 => dark ? Colors.white12 : Colors.black12;
}

/// شبکهٔ هندسی زمینهٔ تم تاریک: خطوط شطرنجی با گره‌های دایره‌ای و لوزی
class GeoPatternPainter extends CustomPainter {
  const GeoPatternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const s = 150.0;
    final line = Paint()
      ..color = Ui.patternLine.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final soft = Paint()
      ..color = Ui.patternLine.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    // خطوط افقی و عمودی شبکه
    for (var x = 0.0; x <= size.width + s; x += s) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), soft);
    }
    for (var y = 0.0; y <= size.height + s; y += s) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), soft);
    }
    const d = s * 0.2; // نصف قطر لوزی گره
    for (var x = 0.0; x <= size.width + s; x += s) {
      for (var y = 0.0; y <= size.height + s; y += s) {
        final c = Offset(x, y);
        // گرهٔ اصلی: لوزی + دایره + دایرهٔ کوچک مرکزی
        final diamond = Path()
          ..moveTo(c.dx, c.dy - d)
          ..lineTo(c.dx + d, c.dy)
          ..lineTo(c.dx, c.dy + d)
          ..lineTo(c.dx - d, c.dy)
          ..close();
        canvas.drawPath(diamond, line);
        canvas.drawCircle(c, s * 0.115, line);
        canvas.drawCircle(c, s * 0.03, line);
        // مرکز خانه: دایره و چهار شاخهٔ مورب تا گوشه‌ها
        final m = Offset(x + s / 2, y + s / 2);
        canvas.drawCircle(m, s * 0.07, soft);
        for (final k in const [Offset(-1, -1), Offset(1, -1), Offset(-1, 1), Offset(1, 1)]) {
          final from = m + k * (s * 0.07 / 1.4142);
          final to = m + k * (s * 0.5 - d * 0.7) / 1.0;
          canvas.drawLine(from, Offset(m.dx + k.dx * (s / 2 - d * 0.5), m.dy + k.dy * (s / 2 - d * 0.5)), soft);
          // شاخهٔ کوچک (Y) نزدیک گره
          final t = Offset(m.dx + k.dx * (s / 2 - d * 0.5), m.dy + k.dy * (s / 2 - d * 0.5));
          canvas.drawLine(t, t + Offset(-k.dx * 8, 0), soft);
          canvas.drawLine(t, t + Offset(0, -k.dy * 8), soft);
          if (to == from) continue;
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
