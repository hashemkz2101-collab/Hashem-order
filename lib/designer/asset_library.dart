// پیدا کردن و بارگذاری تصاویر ابزار از پوشه‌های انتخاب‌شده، از روی کد
import 'dart:io';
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
  factory ImageMetrics.of(ui.Image img, AssetKind kind) {
    if (kind == AssetKind.tools) {
      return ImageMetrics(img.width * 0.1968 / 8, img.height * 2.199 / 84);
    }
    return ImageMetrics(img.width / pxPerCmAt96Dpi, img.height / pxPerCmAt96Dpi);
  }
}

class AssetLibrary {
  AssetLibrary(this.folders);

  final Map<String, String> folders;
  final Map<AssetKind, Map<String, String>> _index = {};
  final Map<String, ui.Image> _images = {};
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
          final lead = RegExp(r'^\d+').firstMatch(code)?.group(0);
          if (lead != null) map.putIfAbsent(lead, () => e.path);
        }
      }
      _index[k] = map;
    }
  }

  int count(AssetKind k) => _index[k]?.length ?? 0;

  /// مسیر تصویر؛ اول در پوشهٔ خواسته‌شده، بعد بقیهٔ پوشه‌ها
  String? pathFor(AssetKind k, String code) {
    final c = normalizeCode(code);
    if (c.isEmpty) return null;
    final direct = _index[k]?[c];
    if (direct != null) return direct;
    for (final other in AssetKind.values) {
      final hit = _index[other]?[c];
      if (hit != null) return hit;
    }
    return null;
  }

  /// پوشه‌ای که تصویر واقعاً در آن پیدا شد (برای مقیاس درست)
  AssetKind? kindFound(AssetKind k, String code) {
    final c = normalizeCode(code);
    if (_index[k]?[c] != null) return k;
    for (final other in AssetKind.values) {
      if (_index[other]?[c] != null) return other;
    }
    return null;
  }

  bool exists(AssetKind k, String code) => pathFor(k, code) != null;

  ui.Image? cached(AssetKind k, String code) {
    final path = pathFor(k, code);
    return path == null ? null : _images[path];
  }

  ImageMetrics? metrics(AssetKind k, String code) {
    final img = cached(k, code);
    if (img == null) return null;
    return ImageMetrics.of(img, kindFound(k, code) ?? k);
  }

  Future<ui.Image?> image(AssetKind k, String code) {
    final path = pathFor(k, code);
    if (path == null) return Future.value(null);
    final hit = _images[path];
    if (hit != null) return Future.value(hit);
    return _pending.putIfAbsent(path, () async {
      try {
        final bytes = await File(path).readAsBytes();
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        _images[path] = frame.image;
        return frame.image;
      } catch (_) {
        return null;
      } finally {
        _pending.remove(path);
      }
    });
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
