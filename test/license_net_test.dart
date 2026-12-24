import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hashem_order/license/license_net.dart';

void main() {
  group('آدرس API', () {
    test('پایه بدون /v1', () {
      expect(licenseUrl('https://mahroch.ir/kodel-order', '/v1/activate'), 'https://mahroch.ir/kodel-order/v1/activate');
    });
    test('/ انتهایی نادیده گرفته می‌شود', () {
      expect(licenseUrl('https://mahroch.ir/kodel-order/', '/v1/trial'), 'https://mahroch.ir/kodel-order/v1/trial');
    });
    test('/v1 دوبار اضافه نمی‌شود', () {
      expect(licenseUrl('https://mahroch.ir/kodel-order/v1', '/v1/refresh'), 'https://mahroch.ir/kodel-order/v1/refresh');
    });
  });

  group('طبقه‌بندی پاسخ', () {
    const u = 'https://mahroch.ir/kodel-order/v1/activate';
    test('JSON معتبر (حتی با خطای برنامه‌ای)', () {
      final o = classifyResponse(403, '{"ok":false,"error":"blocked"}', u);
      expect(o.failure, isNull);
      expect(o.body['error'], 'blocked');
    });
    test('۵۰۰ غیر JSON', () {
      expect(classifyResponse(500, '<html>x</html>', u).failure, contains('HTTP 500'));
    });
    test('۴۰۴', () {
      expect(classifyResponse(404, 'Not Found', u).failure, contains('404'));
    });
    test('بدنهٔ غیر JSON با ۲۰۰', () {
      expect(classifyResponse(200, '<html>', u).failure, contains('JSON'));
    });
  });

  group('تفکیک خطای اتصال', () {
    const u = 'https://mahroch.ir/kodel-order/v1/activate';
    test('DNS', () {
      final e = SocketException('Failed host lookup: mahroch.ir', osError: OSError('No such host is known.', 11001));
      expect(describeNetworkError(e, u), contains('DNS'));
    });
    test('Connection refused', () {
      final e = SocketException('Connection failed', osError: OSError('refused', 10061));
      expect(describeNetworkError(e, u), contains('نپذیرفت'));
    });
    test('Timeout', () {
      expect(describeNetworkError(TimeoutException('x'), u), contains('Timeout'));
    });
    test('SSL', () {
      expect(describeNetworkError(const HandshakeException('CERTIFICATE_VERIFY_FAILED'), u), contains('SSL'));
    });
    test('بدون شبکه', () {
      final e = SocketException('Connection failed', osError: OSError('unreachable', 10051));
      expect(describeNetworkError(e, u), contains('اینترنت'));
    });
  });
}
