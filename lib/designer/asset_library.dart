// پیدا کردن و بارگذاری تصاویر ابزار از پوشه‌های انتخاب‌شده، از روی کد
import 'dart:io';
import 'dart:ui' as ui;

import 'package:path/path.dart' as p;

import '../core/format.dart';
import '../data/database.dart';
import 'design_models.dart';

class AssetLibrary {
  AssetLibrary(this.folders);

  /// نام پوشه (AssetKind.key یا print_output) → مسیر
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

  /// یکسان‌سازی کد: ارقام لاتین، حروف کوچک، بدون فاصله
  static String normalizeCode(String code) =>
      enDigits(code).trim().toLowerCase().replaceAll(RegExp(r'\s+'), '').replaceAll('ي', 'ی').replaceAll('ك', 'ک');

  /// ساخت فهرست فایل‌های PNG هر پوشه: کد (نام فایل بدون پسوند) → مسیر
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
          // «211-x» یا «211 کپ» هم با کد ۲۱۱ پیدا شود، اگر فایل دقیق‌تری نبود
          final lead = RegExp(r'^\d+').firstMatch(code)?.group(0);
          if (lead != null) map.putIfAbsent(lead, () => e.path);
        }
      }
      _index[k] = map;
    }
  }

  int count(AssetKind k) => _index[k]?.length ?? 0;

  List<String> codes(AssetKind k) {
    final list = (_index[k]?.keys ?? const <String>[]).toList();
    list.sort((a, b) {
      final ai = int.tryParse(a), bi = int.tryParse(b);
      if (ai != null && bi != null) return ai.compareTo(bi);
      return a.compareTo(b);
    });
    return list;
  }

  String? pathFor(AssetKind k, String code) => _index[k]?[normalizeCode(code)];

  bool exists(AssetKind k, String code) => pathFor(k, code) != null;

  ui.Image? cached(AssetKind k, String code) {
    final path = pathFor(k, code);
    return path == null ? null : _images[path];
  }

  /// بارگذاری تصویر (با حافظهٔ موقت)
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

  /// عرض طبیعی تصویر به سانتی‌متر (با فرض ۹۶ DPI)
  Future<double?> naturalWidthCm(AssetKind k, String code) async {
    final img = await image(k, code);
    return img == null ? null : img.width / pxPerCmAt96Dpi;
  }

  /// بارگذاری همهٔ تصاویر یک بخش
  Future<void> preload(Iterable<PlacedItem> items) async {
    await Future.wait(items.map((e) => image(e.kind, e.code)));
  }
}
