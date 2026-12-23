import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'win_native.dart';

/// شناسهٔ دستگاه: سه مؤلفهٔ جدا (هرکدام هش). تطبیق = حداقل ۲ از ۳ برابر.
class DeviceId {
  DeviceId(this.hashes);

  /// ۳ رشتهٔ ۱۶ نویسه‌ای هگز، به ترتیب smbios, vol, guid
  final List<String> hashes;

  static String hashComponent(String name, String? value) {
    final v = (value == null || value.trim().isEmpty) ? 'unavailable' : value.trim().toLowerCase();
    return sha256.convert(utf8.encode('kodel-dev-v1|$name|$v')).toString().substring(0, 16);
  }

  static DeviceId collect() => DeviceId([
        hashComponent('smbios', WinNative.smbiosUuid()),
        hashComponent('vol', WinNative.systemVolumeSerial()),
        hashComponent('guid', WinNative.machineGuid()),
      ]);

  /// برای نمایش به مشتری و ارسال به مالک (کد مهلت): سه هش با خط تیره
  String get displayCode => hashes.join('-');

  /// تعداد مؤلفه‌های مشترک
  static int matchCount(List<String> a, List<String> b) {
    final sb = b.toSet();
    return a.toSet().where(sb.contains).length;
  }

  bool matches(List<String> other) => matchCount(hashes, other) >= 2;
}
