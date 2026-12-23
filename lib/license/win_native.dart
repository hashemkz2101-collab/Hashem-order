// فراخوانی‌های ویندوز با dart:ffi: DPAPI، جدول SMBIOS، سریال حجم، رجیستری.
// روی سیستم‌عامل‌های دیگر همه‌چیز «در دسترس نیست» برمی‌گرداند (برای آزمون).
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

final class _DataBlob extends Struct {
  @Uint32()
  external int cbData;
  external Pointer<Uint8> pbData;
}

typedef _CryptProtectN = Int32 Function(Pointer<_DataBlob>, Pointer<Utf16>, Pointer<_DataBlob>, Pointer<Void>,
    Pointer<Void>, Uint32, Pointer<_DataBlob>);
typedef _CryptProtectD = int Function(Pointer<_DataBlob>, Pointer<Utf16>, Pointer<_DataBlob>, Pointer<Void>,
    Pointer<Void>, int, Pointer<_DataBlob>);
typedef _CryptUnprotectN = Int32 Function(Pointer<_DataBlob>, Pointer<Pointer<Utf16>>, Pointer<_DataBlob>,
    Pointer<Void>, Pointer<Void>, Uint32, Pointer<_DataBlob>);
typedef _CryptUnprotectD = int Function(Pointer<_DataBlob>, Pointer<Pointer<Utf16>>, Pointer<_DataBlob>,
    Pointer<Void>, Pointer<Void>, int, Pointer<_DataBlob>);
typedef _LocalFreeN = Pointer<Void> Function(Pointer<Void>);
typedef _LocalFreeD = Pointer<Void> Function(Pointer<Void>);
typedef _GetFwN = Uint32 Function(Uint32, Uint32, Pointer<Void>, Uint32);
typedef _GetFwD = int Function(int, int, Pointer<Void>, int);
typedef _VolInfoN = Int32 Function(
    Pointer<Utf16>, Pointer<Utf16>, Uint32, Pointer<Uint32>, Pointer<Uint32>, Pointer<Uint32>, Pointer<Utf16>, Uint32);
typedef _VolInfoD = int Function(
    Pointer<Utf16>, Pointer<Utf16>, int, Pointer<Uint32>, Pointer<Uint32>, Pointer<Uint32>, Pointer<Utf16>, int);
typedef _RegGetN = Int32 Function(IntPtr, Pointer<Utf16>, Pointer<Utf16>, Uint32, Pointer<Uint32>, Pointer<Void>, Pointer<Uint32>);
typedef _RegGetD = int Function(int, Pointer<Utf16>, Pointer<Utf16>, int, Pointer<Uint32>, Pointer<Void>, Pointer<Uint32>);

class WinNative {
  static bool get available => Platform.isWindows;

  static final Uint8List _entropy = Uint8List.fromList('kodel-license-v1'.codeUnits);

  // ---------------------------------------------------------------- DPAPI

  /// رمز کردن با DPAPI (وابسته به کاربر و دستگاه). خارج از ویندوز: بدون تغییر.
  static Uint8List protect(Uint8List data) {
    if (!available) return data;
    final crypt = DynamicLibrary.open('crypt32.dll');
    final kernel = DynamicLibrary.open('kernel32.dll');
    final fn = crypt.lookupFunction<_CryptProtectN, _CryptProtectD>('CryptProtectData');
    final free = kernel.lookupFunction<_LocalFreeN, _LocalFreeD>('LocalFree');
    final inBlob = calloc<_DataBlob>();
    final entBlob = calloc<_DataBlob>();
    final outBlob = calloc<_DataBlob>();
    final inBuf = calloc<Uint8>(data.length);
    final entBuf = calloc<Uint8>(_entropy.length);
    try {
      inBuf.asTypedList(data.length).setAll(0, data);
      entBuf.asTypedList(_entropy.length).setAll(0, _entropy);
      inBlob.ref.cbData = data.length;
      inBlob.ref.pbData = inBuf;
      entBlob.ref.cbData = _entropy.length;
      entBlob.ref.pbData = entBuf;
      final ok = fn(inBlob, nullptr, entBlob, nullptr, nullptr, 0x1, outBlob);
      if (ok == 0) throw StateError('DPAPI protect failed');
      final res = Uint8List.fromList(outBlob.ref.pbData.asTypedList(outBlob.ref.cbData));
      free(outBlob.ref.pbData.cast<Void>());
      return res;
    } finally {
      calloc.free(inBlob);
      calloc.free(entBlob);
      calloc.free(outBlob);
      calloc.free(inBuf);
      calloc.free(entBuf);
    }
  }

  /// null = رمزگشایی ممکن نشد (فایل دستکاری‌شده یا از کاربر/دستگاه دیگر)
  static Uint8List? unprotect(Uint8List data) {
    if (!available) return data;
    final crypt = DynamicLibrary.open('crypt32.dll');
    final kernel = DynamicLibrary.open('kernel32.dll');
    final fn = crypt.lookupFunction<_CryptUnprotectN, _CryptUnprotectD>('CryptUnprotectData');
    final free = kernel.lookupFunction<_LocalFreeN, _LocalFreeD>('LocalFree');
    final inBlob = calloc<_DataBlob>();
    final entBlob = calloc<_DataBlob>();
    final outBlob = calloc<_DataBlob>();
    final inBuf = calloc<Uint8>(data.length);
    final entBuf = calloc<Uint8>(_entropy.length);
    try {
      inBuf.asTypedList(data.length).setAll(0, data);
      entBuf.asTypedList(_entropy.length).setAll(0, _entropy);
      inBlob.ref.cbData = data.length;
      inBlob.ref.pbData = inBuf;
      entBlob.ref.cbData = _entropy.length;
      entBlob.ref.pbData = entBuf;
      final ok = fn(inBlob, nullptr, entBlob, nullptr, nullptr, 0x1, outBlob);
      if (ok == 0) return null;
      final res = Uint8List.fromList(outBlob.ref.pbData.asTypedList(outBlob.ref.cbData));
      free(outBlob.ref.pbData.cast<Void>());
      return res;
    } finally {
      calloc.free(inBlob);
      calloc.free(entBlob);
      calloc.free(outBlob);
      calloc.free(inBuf);
      calloc.free(entBuf);
    }
  }

  // ---------------------------------------------------------------- مؤلفه‌های دستگاه

  /// UUID فریمور (SMBIOS نوع ۱) به‌صورت هگز؛ null اگر نبود
  static String? smbiosUuid() {
    if (!available) return null;
    try {
      final k = DynamicLibrary.open('kernel32.dll');
      final fn = k.lookupFunction<_GetFwN, _GetFwD>('GetSystemFirmwareTable');
      const sig = 0x52534D42; // 'RSMB'
      final size = fn(sig, 0, nullptr, 0);
      if (size < 16) return null;
      final buf = calloc<Uint8>(size);
      try {
        final got = fn(sig, 0, buf.cast<Void>(), size);
        if (got == 0 || got > size) return null;
        final bytes = Uint8List.fromList(buf.asTypedList(got));
        return parseSmbiosUuid(bytes);
      } finally {
        calloc.free(buf);
      }
    } catch (_) {
      return null;
    }
  }

  /// RawSMBIOSData: [۸ بایت سرآیند][جدول‌ها]. هر ساختار: type, length, handle(2) + رشته‌ها تا دو صفر.
  static String? parseSmbiosUuid(Uint8List raw) {
    if (raw.length < 12) return null;
    final tableLen = raw[4] | (raw[5] << 8) | (raw[6] << 16) | (raw[7] << 24);
    final end = (8 + tableLen) < raw.length ? 8 + tableLen : raw.length;
    var i = 8;
    while (i + 4 <= end) {
      final type = raw[i];
      final len = raw[i + 1];
      if (len < 4) return null;
      if (type == 1 && len >= 0x19 && i + 8 + 16 <= end) {
        final u = raw.sublist(i + 8, i + 8 + 16);
        final allZero = u.every((b) => b == 0);
        final allFf = u.every((b) => b == 0xFF);
        if (allZero || allFf) return null;
        return u.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      }
      if (type == 127) return null;
      var j = i + len;
      while (j + 1 < end && !(raw[j] == 0 && raw[j + 1] == 0)) {
        j++;
      }
      i = j + 2;
    }
    return null;
  }

  /// شمارهٔ سریال حجم درایو سیستم (هگز ۸ رقمی)
  static String? systemVolumeSerial() {
    if (!available) return null;
    try {
      final k = DynamicLibrary.open('kernel32.dll');
      final fn = k.lookupFunction<_VolInfoN, _VolInfoD>('GetVolumeInformationW');
      final drive = (Platform.environment['SystemDrive'] ?? 'C:').substring(0, 2);
      final root = '$drive\\'.toNativeUtf16();
      final serial = calloc<Uint32>();
      try {
        final ok = fn(root, nullptr, 0, serial, nullptr, nullptr, nullptr, 0);
        if (ok == 0) return null;
        return serial.value.toRadixString(16).padLeft(8, '0');
      } finally {
        calloc.free(root);
        calloc.free(serial);
      }
    } catch (_) {
      return null;
    }
  }

  /// HKLM\SOFTWARE\Microsoft\Cryptography\MachineGuid
  static String? machineGuid() {
    if (!available) return null;
    try {
      final a = DynamicLibrary.open('advapi32.dll');
      final fn = a.lookupFunction<_RegGetN, _RegGetD>('RegGetValueW');
      final sub = 'SOFTWARE\\Microsoft\\Cryptography'.toNativeUtf16();
      final val = 'MachineGuid'.toNativeUtf16();
      final size = calloc<Uint32>();
      try {
        const hklm = -2147483646; // 0x80000002 با گسترش علامت
        const flags = 0x2 | 0x00010000; // RRF_RT_REG_SZ | RRF_SUBKEY_WOW6464KEY
        var rc = fn(hklm, sub, val, flags, nullptr, nullptr, size);
        if (rc != 0 || size.value < 2) return null;
        final buf = calloc<Uint8>(size.value);
        try {
          rc = fn(hklm, sub, val, flags, nullptr, buf.cast<Void>(), size);
          if (rc != 0) return null;
          return buf.cast<Utf16>().toDartString().trim().toLowerCase();
        } finally {
          calloc.free(buf);
        }
      } finally {
        calloc.free(sub);
        calloc.free(val);
        calloc.free(size);
      }
    } catch (_) {
      return null;
    }
  }
}
