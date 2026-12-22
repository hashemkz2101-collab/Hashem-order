// همهٔ نام‌ها و رنگ‌های برند فقط در این فایل تعریف شده‌اند.
// برای تغییر برند، فقط همین فایل را ویرایش کنید.
//
// تم فعلی از برنامهٔ «کودل» (مخزن Cashok) گرفته شده: سرمه‌ای تیره + طلایی + فیروزه‌ای،
// مطابق آیکون و تصویر زمینهٔ ورود آن برنامه (assets/brand/kodel_*).
//
// نکتهٔ مهم: databaseFile / dataFolder / backupPrefix عمداً تغییر نکرده‌اند، چون این‌ها
// مسیر فایل پایگاه‌دادهٔ محلی و پشتیبان‌های کاربران فعلی روی کامپیوترشان هستند؛ تغییرشان
// یعنی برنامه دیگر اطلاعات قبلی را پیدا نمی‌کند. اگر واقعاً باید عوض شوند، باید یک مرحلهٔ
// مهاجرت (کپی از پوشهٔ قدیم به جدید) هم نوشته شود.
import 'package:flutter/material.dart';

class Brand {
  static const String appTitle = 'ثبت سفارش کودل';
  static const String shortName = 'کودل';
  static const String latinName = 'Kodel Order';
  static const String tagline = 'طراحی و چاپ لباس بلوچی';
  static const String databaseFile = 'hashem_order.db';
  static const String dataFolder = 'HashemOrder';
  static const String backupPrefix = 'hashem-backup';

  /// نام‌هایی که در سرآیند فایل پشتیبان پذیرفته می‌شوند: پشتیبان‌های قدیمی با نام قبلی برنامه
  /// ساخته شده‌اند و با تغییر نام برند نباید رد شوند.
  static const List<String> backupAppIds = ['Kodel Order', 'Hashem Order'];

  static const String iconAsset = 'assets/brand/kodel_app_icon.png';
  static const String loginBackgroundAsset =
      'assets/brand/kodel_login_background.png';

  static const Color primary = Color(
    0xFF0B4A7A,
  ); // سرمه‌ای (رنگ اصلی برند کودل)
  static const Color primaryDark = Color(
    0xFF001B39,
  ); // سرمه‌ای خیلی تیره (پس‌زمینهٔ آیکون/لوگو)
  static const Color appBarColor = Color(0xFF052746); // نوار بالای برنامهٔ کودل
  static const Color secondary = Color(
    0xFFD9A441,
  ); // طلایی (دکمه‌های اصلی، مثل حروف KODEL)
  static const Color tertiary = Color(
    0xFF0E7490,
  ); // فیروزه‌ای (لهجهٔ دوم، مثل خط موجی لوگو)
  static const Color surface = Color(0xFFF7F8FA);
}
