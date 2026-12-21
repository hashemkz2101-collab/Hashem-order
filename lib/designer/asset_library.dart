// پیدا کردن و بارگذاری تصاویر ابزار از پوشه‌های انتخاب‌شده، از روی کد
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:path/path.dart' as p;

import '../core/format.dart';
import '../data/database.dart';
import 'design_models.dart';

/// اندازهٔ واقعی یک تصویر روی پارچه (DecorationImageMetrics برنامهٔ قبلی)
class ImageMetrics {
  const ImageMetrics(this.widthCm, this.heightCm);
  final double widthCm;
  final double heightCm;

  /// پوشهٔ ابزارها مقیاس مخصوص دارد؛ بقیه ۹۶ DPI
  factory ImageMetrics.of(ui.Size px, AssetKind kind) {
    if (kind == AssetKind.tools) {
      return ImageMetrics(px.width * 0.1968 / 8, px.height * 2.199 / 84);
    }
    return ImageMetrics(px.width / pxPerCmAt96Dpi, px.height / pxPerCmAt96Dpi);
  }
}

class AssetLibrary {
  AssetLibrary(this.folders);

  final Map<String, String> folders;
  final Map<AssetKind, Map<String, String>> _index = {};
  /// نسخهٔ کوچک‌شدهٔ تصاویر برای نمایش روی صفحه (حافظهٔ کم‌تر و رسم سریع‌تر)
  final Map<String, ui.Image> _images = {};

  /// اندازهٔ واقعی (پیکسل) فایل اصلی؛ مقیاس‌ها از این حساب می‌شود نه از نسخهٔ کوچک‌شده
  final Map<String, ui.Size> _origSize = {};

  /// نسخهٔ کامل فقط هنگام ساخت خروجی چاپ
  final Map<String, ui.Image> _full = {};
  bool printMode = false;

  /// بلندترین ضلع نسخهٔ نمایشی
  static const screenMaxSide = 1024;
  final Map<String, Future<ui.Image?>> _pending = {};

  static Future<AssetLibrary> load(LocalDatabase db) async {
    final lib = AssetLibrary(await db.workstationFolders());
    lib.rescan();
    return lib;
  }

  String? folder(AssetKind k) {
    final f = folders[k.key];
    return (f == null || f.isEmpty) ? null : f;
  }

  String? get printOutputFolder {
    final f = folders[printOutputFolderKey];
    return (f == null || f.isEmpty) ? null : f;
  }

  static String normalizeCode(String code) => enDigits(code)
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), '')
      .replaceAll('ي', 'ی')
      .replaceAll('ك', 'ک');

  void rescan() {
    _index.clear();
    for (final k in AssetKind.values) {
      final dir = folder(k);
      final map = <String, String>{};
      if (dir != null && Directory(dir).existsSync()) {
        for (final e in Directory(dir).listSync(followLinks: false)) {
          if (e is! File) continue;
          final ext = p.extension(e.path).toLowerCase();
          if (ext != '.png' && ext != '.jpg' && ext != '.jpeg') continue;
          final code = normalizeCode(p.basenameWithoutExtension(e.path));
          map.putIfAbsent(code, () => e.path);
        }
      }
      _index[k] = map;
    }
  }

  int count(AssetKind k) => _index[k]?.length ?? 0;

  /// مسیر تصویر فقط در همان پوشهٔ خواسته‌شده و دقیقاً با همان کدی که وارد شده است
  /// (نام فایل بدون پسوند). اگر نبود null؛ هرگز از پوشهٔ دیگر برنمی‌دارد.
  String? pathFor(AssetKind k, String code) {
    final c = normalizeCode(code);
    if (c.isEmpty) return null;
    return _index[k]?[c];
  }

  /// پوشه‌ای که تصویر در آن پیدا شد (فقط خود پوشهٔ خواسته‌شده)
  AssetKind? kindFound(AssetKind k, String code) => pathFor(k, code) == null ? null : k;

  bool exists(AssetKind k, String code) => pathFor(k, code) != null;

  /// نسخهٔ بدون زمینهٔ تیره (برای نوارهای بدون زمینه مثل رکب)؛ فقط برای تصویرهایی که لبه‌هایشان تیره است
  final Map<String, ui.Image> _keyed = {};
  final Map<String, ui.Image> _fullKeyed = {};

  ui.Image? keyedCached(AssetKind k, String code) {
    final path = pathFor(k, code);
    if (path == null) return null;
    return printMode ? (_fullKeyed[path] ?? _keyed[path]) : _keyed[path];
  }

  /// اگر لبهٔ تصویر همه‌جا مشکی (کدر) باشد، زمینهٔ مشکیِ متصل به لبه را شفاف می‌کند؛ وگرنه null
  static Future<ui.Image?> removeDarkBackground(ui.Image img) async {
    final w = img.width, h = img.height;
    if (w < 3 || h < 3) return null;
    final bd = await img.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    if (bd == null) return null;
    final px = bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
    double lum(int i) => (px[i] * 0.299 + px[i + 1] * 0.587 + px[i + 2] * 0.114) / 255;
    bool dark(int x, int y) {
      final i = (y * w + x) * 4;
      return px[i + 3] > 200 && lum(i) < 0.18;
    }

    var border = 0, darkBorder = 0;
    void probe(int x, int y) {
      border++;
      if (dark(x, y)) darkBorder++;
    }

    for (var x = 0; x < w; x++) {
      probe(x, 0);
      probe(x, h - 1);
    }
    for (var y = 1; y < h - 1; y++) {
      probe(0, y);
      probe(w - 1, y);
    }
    if (darkBorder < border * 0.9) return null;

    final bg = Uint8List(w * h);
    final stack = <int>[];
    void seed(int x, int y) {
      final k = y * w + x;
      if (bg[k] == 0 && dark(x, y)) {
        bg[k] = 1;
        stack.add(k);
      }
    }

    for (var x = 0; x < w; x++) {
      seed(x, 0);
      seed(x, h - 1);
    }
    for (var y = 0; y < h; y++) {
      seed(0, y);
      seed(w - 1, y);
    }
    while (stack.isNotEmpty) {
      final k = stack.removeLast();
      final x = k % w, y = k ~/ w;
      if (x > 0) seed(x - 1, y);
      if (x < w - 1) seed(x + 1, y);
      if (y > 0) seed(x, y - 1);
      if (y < h - 1) seed(x, y + 1);
    }
    final out = Uint8List.fromList(px);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final k = y * w + x;
        final i = k * 4;
        if (bg[k] == 1) {
          out[i + 3] = 0;
          continue;
        }
        // پیکسل‌های کنار زمینه: لبهٔ نرم با روشنایی (هالهٔ تیره نماند)
        var near = false;
        for (var dy = -1; dy <= 1 && !near; dy++) {
          for (var dx = -1; dx <= 1; dx++) {
            final nx = x + dx, ny = y + dy;
            if (nx >= 0 && ny >= 0 && nx < w && ny < h && bg[ny * w + nx] == 1) {
              near = true;
              break;
            }
          }
        }
        if (near) {
          final a = (lum(i) / 0.5).clamp(0.0, 1.0);
          out[i + 3] = (out[i + 3] * a).round();
        }
      }
    }
    final c = Completer<ui.Image>();
    ui.decodeImageFromPixels(out, w, h, ui.PixelFormat.rgba8888, c.complete);
    return c.future;
  }

  ui.Image? cached(AssetKind k, String code) {
    final path = pathFor(k, code);
    if (path == null) return null;
    return printMode ? (_full[path] ?? _images[path]) : _images[path];
  }

  ImageMetrics? metrics(AssetKind k, String code) {
    final path = pathFor(k, code);
    final px = path == null ? null : _origSize[path];
    if (px == null) return null;
    return ImageMetrics.of(px, kindFound(k, code) ?? k);
  }

  Future<ui.Image?> image(AssetKind k, String code) {
    final path = pathFor(k, code);
    if (path == null) return Future.value(null);
    final hit = _images[path];
    if (hit != null) return Future.value(hit);
    return _pending.putIfAbsent(path, () async {
      try {
        final img = await _decode(path, maxSide: screenMaxSide);
        if (img == null) return null;
        _images[path] = img.$1;
        final kd = await removeDarkBackground(img.$1);
        if (kd != null) _keyed[path] = kd;
        _origSize[path] = img.$2;
        return img.$1;
      } catch (_) {
        return null;
      } finally {
        _pending.remove(path);
      }
    });
  }

  /// رمزگشایی با کوچک‌سازی هنگام خواندن (بدون ساخت نسخهٔ کامل در حافظه)
  Future<(ui.Image, ui.Size)?> _decode(String path, {int? maxSide}) async {
    final bytes = await File(path).readAsBytes();
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final desc = await ui.ImageDescriptor.encoded(buffer);
    try {
      final w = desc.width, h = desc.height;
      final orig = ui.Size(w.toDouble(), h.toDouble());
      int? tw, th;
      if (maxSide != null && (w > maxSide || h > maxSide)) {
        if (w >= h) {
          tw = maxSide;
        } else {
          th = maxSide;
        }
      }
      final codec = await desc.instantiateCodec(targetWidth: tw, targetHeight: th);
      final frame = await codec.getNextFrame();
      return (frame.image, orig);
    } finally {
      desc.dispose();
      buffer.dispose();
    }
  }

  /// آماده‌سازی نسخهٔ کامل تصاویر برای خروجی چاپ (اندازهٔ واقعی)
  Future<void> beginPrint(Iterable<(AssetKind, String)> refs) async {
    await preload(refs);
    for (final r in refs) {
      if (r.$2.trim().isEmpty) continue;
      final path = pathFor(r.$1, r.$2);
      if (path == null || _full.containsKey(path)) continue;
      final img = await _decode(path);
      if (img != null) {
        _full[path] = img.$1;
        final kd = await removeDarkBackground(img.$1);
        if (kd != null) _fullKeyed[path] = kd;
      }
    }
    printMode = true;
  }

  void endPrint() {
    printMode = false;
    for (final i in _full.values) {
      i.dispose();
    }
    _full.clear();
    for (final i in _fullKeyed.values) {
      i.dispose();
    }
    _fullKeyed.clear();
  }

  /// بارگذاری همهٔ کدهای لازم؛ فقط وقتی تصویر تازه‌ای واقعاً بارگذاری شد true برمی‌گرداند
  Future<bool> preload(Iterable<(AssetKind, String)> refs) async {
    final todo = <Future<ui.Image?>>[];
    for (final r in refs) {
      if (r.$2.trim().isEmpty) continue;
      final path = pathFor(r.$1, r.$2);
      if (path == null || _images.containsKey(path)) continue;
      todo.add(image(r.$1, r.$2));
    }
    if (todo.isEmpty) return false;
    final got = await Future.wait(todo);
    return got.any((e) => e != null);
  }
}
