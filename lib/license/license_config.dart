// تنظیمات سیستم لایسنس. کلید عمومی ریشه فقط برای «بررسی» امضا است و محرمانه نیست.
// کلید خصوصی ریشه هرگز در برنامه یا مخزن قرار نمی‌گیرد.
class LicenseConfig {
  /// آدرس سرور لایسنس (بدون / انتهایی). هنگام ساخت می‌توان با
  /// --dart-define=LICENSE_SERVER=https://... عوض کرد.
  static const String serverUrl = String.fromEnvironment(
    'LICENSE_SERVER',
    defaultValue: 'https://mahroch.ir/kodel-order',
  );

  /// کلید عمومی Ed25519 ریشه (Base64، ۳۲ بایت)
  static const String rootPublicKeyB64 = 'mk2PK0kKToln7dVJQ4EWXvH0v4LHn45pKCfL2uNubL8=';

  static const String appVersion = '1.0.0';

  /// تحمل اختلاف ساعت (ثانیه) بین ساعت سیستم و زمان‌های ثبت‌شده
  static const int clockToleranceSec = 900;

  /// چند روز مانده به پایان مهلت هم‌گام‌سازی هشدار داده شود
  static const int syncWarnDays = 5;

  /// چند روز مانده به مهلت هم‌گام‌سازی تلاش خودکار (بی‌صدا) شروع شود
  static const int autoSyncDays = 10;

  /// بعد از پایان اعتبار در حین کار، چند ثانیه مهلت ذخیرهٔ کار قبل از قفل شدن
  static const int midSessionLockSec = 300;
}
