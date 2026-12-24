import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// ساخت آدرس کامل درخواست؛ «/v1» هرگز دوبار اضافه نمی‌شود و / انتهایی آدرس پایه نادیده گرفته می‌شود.
String licenseUrl(String base, String path) {
  var b = base.trim();
  while (b.endsWith('/')) {
    b = b.substring(0, b.length - 1);
  }
  var p = path.startsWith('/') ? path : '/$path';
  if (b.endsWith('/v1') && p.startsWith('/v1/')) p = p.substring(3);
  return '$b$p';
}

/// نتیجهٔ طبقه‌بندی‌شدهٔ یک درخواست
class NetOutcome {
  NetOutcome({this.status = 0, this.body = const {}, this.failure});
  final int status;
  final Map<String, dynamic> body;

  /// پیام فارسی دقیق برای خطاهای شبکه/پروتکل (null = پاسخ JSON معتبر دریافت شد)
  final String? failure;
}

String _host(String url) => Uri.tryParse(url)?.host ?? url;

/// تفکیک خطاهای اتصال: DNS، رد اتصال، نبود شبکه، Timeout، SSL و پاسخ نامعتبر
String describeNetworkError(Object e, String url) {
  final host = _host(url);
  if (e is TimeoutException) {
    return 'سرور لایسنس ($host) در مهلت مقرر پاسخ نداد (Timeout). اینترنت را بررسی کنید و دوباره تلاش کنید.';
  }
  if (e is HandshakeException || e is TlsException) {
    final t = '$e';
    final hint = t.contains('CERTIFICATE_VERIFY_FAILED') || t.contains('certificate')
        ? 'گواهی SSL سرور معتبر یا کامل نیست (یا تاریخ ویندوز اشتباه است).'
        : 'برقراری ارتباط امن SSL/TLS با سرور شکست خورد.';
    return '$hint [$host]';
  }
  if (e is SocketException) {
    final code = e.osError?.errorCode;
    final text = '${e.message} ${e.osError?.message ?? ''}'.toLowerCase();
    if (text.contains('failed host lookup') ||
        text.contains('no address associated') ||
        text.contains('name or service not known') ||
        {11001, 11002, 11004, -2, -5, -3}.contains(code)) {
      return 'نام دامنهٔ سرور لایسنس ($host) پیدا نشد (خطای DNS). اینترنت یا آدرس سرور را بررسی کنید.';
    }
    if ({10061, 111, 61}.contains(code) || text.contains('refused')) {
      return 'سرور لایسنس ($host) اتصال را نپذیرفت (Connection refused).';
    }
    if ({10060, 110, 60}.contains(code) || text.contains('timed out') || text.contains('timeout')) {
      return 'اتصال به سرور لایسنس ($host) زمان‌بر شد (Timeout).';
    }
    if ({10050, 10051, 10065, 101, 113}.contains(code) || text.contains('unreachable')) {
      return 'شبکه یا اینترنت در دسترس نیست؛ اتصال کامپیوتر را بررسی کنید.';
    }
    return 'اتصال به سرور لایسنس ($host) برقرار نشد: ${e.message}${code == null ? '' : ' (کد $code)'}';
  }
  if (e is HttpException) return 'پاسخ HTTP نامعتبر از سرور لایسنس: ${e.message}';
  if (e is FormatException) return 'پاسخ سرور لایسنس خوانا نیست (قالب نامعتبر).';
  return 'خطای نامشخص در ارتباط با سرور لایسنس: $e';
}

/// تبدیل پاسخ HTTP به نتیجه؛ پاسخ غیر JSON با کد وضعیت دقیق گزارش می‌شود
NetOutcome classifyResponse(int status, String text, String url) {
  Object? j;
  try {
    j = jsonDecode(text);
  } catch (_) {
    j = null;
  }
  if (j is Map<String, dynamic>) return NetOutcome(status: status, body: j);
  final path = Uri.tryParse(url)?.path ?? url;
  if (status == 404) return NetOutcome(status: status, failure: 'آدرس API روی سرور پیدا نشد (HTTP 404): $path');
  if (status == 401 || status == 403) {
    return NetOutcome(status: status, failure: 'سرور دسترسی را رد کرد (HTTP $status). تنظیمات هاست/فایروال را بررسی کنید.');
  }
  if (status >= 500) {
    return NetOutcome(status: status, failure: 'خطای داخلی هاست (HTTP $status) و پاسخ JSON نیست؛ error_log هاست را ببینید.');
  }
  if (status >= 300 && status < 400) {
    return NetOutcome(status: status, failure: 'سرور درخواست را به آدرس دیگری هدایت کرد (HTTP $status)؛ آدرس سرور را بررسی کنید.');
  }
  return NetOutcome(status: status, failure: 'پاسخ سرور JSON معتبر نیست (HTTP $status).');
}
