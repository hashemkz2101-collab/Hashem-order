import 'package:shamsi_date/shamsi_date.dart';

const _fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

/// تبدیل ارقام لاتین به فارسی
String faDigits(Object? value) {
  final s = value?.toString() ?? '';
  final b = StringBuffer();
  for (final ch in s.runes) {
    if (ch >= 48 && ch <= 57) {
      b.write(_fa[ch - 48]);
    } else {
      b.writeCharCode(ch);
    }
  }
  return b.toString();
}

/// تبدیل ارقام فارسی/عربی به لاتین (برای ورودی کاربر)
String enDigits(String s) {
  final b = StringBuffer();
  for (final ch in s.runes) {
    if (ch >= 0x06F0 && ch <= 0x06F9) {
      b.writeCharCode(48 + ch - 0x06F0);
    } else if (ch >= 0x0660 && ch <= 0x0669) {
      b.writeCharCode(48 + ch - 0x0660);
    } else {
      b.writeCharCode(ch);
    }
  }
  return b.toString();
}

/// خواندن عدد صحیح از ورودی (ارقام فارسی و جداکننده‌ها پذیرفته می‌شوند)
int? parseInt(String s) {
  final clean = enDigits(s).replaceAll(RegExp(r'[,٬،\s]'), '');
  if (clean.isEmpty) return null;
  return int.tryParse(clean);
}

/// قالب‌بندی مبلغ با جداکنندهٔ هزارگان
String money(int value, {bool withUnit = true}) {
  final neg = value < 0;
  final digits = value.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) b.write('٬');
    b.write(digits[i]);
  }
  final out = faDigits('${neg ? '-' : ''}$b');
  return withUnit ? '$out تومان' : out;
}

String jalaliDate(DateTime d) {
  final j = Jalali.fromDateTime(d.toLocal());
  final m = j.month.toString().padLeft(2, '0');
  final day = j.day.toString().padLeft(2, '0');
  return faDigits('${j.year}/$m/$day');
}

String jalaliDateTime(DateTime d) {
  final l = d.toLocal();
  final hh = l.hour.toString().padLeft(2, '0');
  final mm = l.minute.toString().padLeft(2, '0');
  return '${jalaliDate(l)} ${faDigits('$hh:$mm')}';
}

String jalaliFromIso(String? iso) {
  if (iso == null || iso.isEmpty) return '';
  final d = DateTime.tryParse(iso);
  return d == null ? '' : jalaliDate(d);
}

String nowIso() => DateTime.now().toUtc().toIso8601String();

/// شناسهٔ یکتای ساده
String newId() {
  final t = DateTime.now().microsecondsSinceEpoch;
  _seq = (_seq + 1) % 100000;
  return '${t.toRadixString(36)}${_seq.toRadixString(36)}';
}

int _seq = 0;

/// متن قابل جست‌وجو: یکسان‌سازی ی/ک و حذف فاصله‌های اضافه
String searchKey(String s) => enDigits(s)
    .replaceAll('ي', 'ی')
    .replaceAll('ك', 'ک')
    .replaceAll('‌', ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim()
    .toLowerCase();
