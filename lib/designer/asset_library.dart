// پیدا کردن و بارگذاری تصاویر ابزار از پوشه‌های انتخاب‌شده، از روی کد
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
  static const screenMaxSide = 640;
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

  /// مسیر تصویرهایی که زمینهٔ شفاف دارند (برای نوارهای بدون زمینه مثل رکب)
  final Set<String> _alpha = {};

  /// آیا این تصویر زمینهٔ شفاف دارد؟ تصویر با زمینهٔ سفید/رنگی «زمینه دارد» حساب می‌شود
  bool hasAlpha(AssetKind k, String code) {
    final path = pathFor(k, code);
    return path != null && _alpha.contains(path);
  }

  /// بخش قابل‌توجهی از پیکسل‌ها (حداقل ۱۰٪) شفاف باشد
  static Future<bool> detectAlpha(ui.Image img) async {
    final bd = await img.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    if (bd == null) return false;
    final n = img.width * img.height;
    if (n == 0) return false;
    var clear = 0;
    for (var i = 3; i < n * 4; i += 4) {
      if (bd.getUint8(i) < 128) clear++;
    }
    return clear >= n * 0.1;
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
        if (await detectAlpha(img.$1)) _alpha.add(path);
        _origSize[path] = img.$2;
        return img.$1;
      } catch (_) {
        return null;
      } finally {
        _pending.remove(path);
      }
    });
  }

  // ---- تصویرهای PNG واردشده توسط کاربر (کلید = شناسهٔ PngItem)
  final Map<String, ui.Image> _png = {};

  ui.Image? png(String id) => _png[id];

  ui.Size? pngSize(String id) {
    final i = _png[id];
    return i == null ? null : ui.Size(i.width.toDouble(), i.height.toDouble());
  }

  /// رمزگشایی PNG از بایت‌ها (بلندترین ضلع حداکثر [maxSide])؛ true = تازه بارگذاری شد
  Future<bool> loadPng(String id, Uint8List bytes, {int maxSide = 2400}) async {
    if (_png.containsKey(id)) return false;
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      final desc = await ui.ImageDescriptor.encoded(buffer);
      try {
        final w = desc.width, h = desc.height;
        int? tw, th;
        if (w > maxSide || h > maxSide) {
          if (w >= h) {
            tw = maxSide;
          } else {
            th = maxSide;
          }
        }
        final codec = await desc.instantiateCodec(targetWidth: tw, targetHeight: th);
        final frame = await codec.getNextFrame();
        _png[id] = frame.image;
        return true;
      } finally {
        desc.dispose();
        buffer.dispose();
      }
    } catch (_) {
      return false;
    }
  }

  void dropPng(String id) => _png.remove(id)?.dispose();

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
      if (img != null) _full[path] = img.$1;
    }
    printMode = true;
  }

  void endPrint() {
    printMode = false;
    for (final i in _full.values) {
      i.dispose();
    }
    _full.clear();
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
