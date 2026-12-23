import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// توکن امضاشده: KDL1.<payload>.<sig>.<certPayload>.<certSig>
class LicenseToken {
  LicenseToken(this.raw, this.p);
  final String raw;
  final Map<String, dynamic> p;

  String get typ => '${p['typ']}';
  String get lid => '${p['lid'] ?? ''}';
  String get plan => '${p['plan'] ?? ''}';
  String get customer => '${p['cust'] ?? ''}';
  int? get nbf => _i('nbf');
  int? get exp => _i('exp');
  int get iat => _i('iat') ?? 0;
  int? get chk => _i('chk');
  int get cg => _i('cg') ?? 3;
  int get seq => _i('seq') ?? 0;
  List<String> get dev => [for (final e in (p['dev'] as List? ?? const [])) '$e'];

  int? _i(String k) {
    final v = p[k];
    return v is num ? v.toInt() : null;
  }
}

class TokenVerifier {
  static Uint8List _unb64u(String s) => Uint8List.fromList(base64Url.decode(base64Url.normalize(s)));

  static Map<String, dynamic>? _json(String b64u) {
    try {
      final v = jsonDecode(utf8.decode(_unb64u(b64u)));
      return v is Map<String, dynamic> ? v : null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> _verify(String message, Uint8List sig, Uint8List pk) async {
    if (sig.length != 64 || pk.length != 32) return false;
    try {
      return await Ed25519().verify(
        utf8.encode(message),
        signature: Signature(sig, publicKey: SimplePublicKey(pk, type: KeyPairType.ed25519)),
      );
    } catch (_) {
      return false;
    }
  }

  /// بررسی کامل: امضای گواهی با کلید ریشه، بازهٔ گواهی در لحظهٔ صدور توکن، امضای توکن با کلید گواهی.
  /// null = نامعتبر.
  static Future<LicenseToken?> verify(String raw, Uint8List rootPublicKey) async {
    final x = raw.trim().split('.');
    if (x.length != 5 || x[0] != 'KDL1') return null;
    try {
      final payloadStr = x[1];
      final certStr = x[3];
      if (!await _verify(certStr, _unb64u(x[4]), rootPublicKey)) return null;
      final cert = _json(certStr);
      final p = _json(payloadStr);
      if (cert == null || p == null) return null;
      final pk = _unb64u('${cert['pk']}');
      if (!await _verify(payloadStr, _unb64u(x[2]), pk)) return null;
      if ('${p['kid']}' != '${cert['kid']}') return null;
      final iat = p['iat'];
      final nbf = cert['nbf'];
      final exp = cert['exp'];
      if (iat is! num || nbf is! num || exp is! num) return null;
      if (iat < nbf || iat > exp) return null;
      return LicenseToken(raw.trim(), p);
    } catch (_) {
      return null;
    }
  }
}
