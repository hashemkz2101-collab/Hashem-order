// مدل دادهٔ بوم طراحی. همهٔ اندازه‌ها به سانتی‌متر است.
import 'dart:convert';

import '../core/format.dart';

double _d(Object? v, [double def = 0]) => v is num ? v.toDouble() : double.tryParse('$v') ?? def;
String _s(Object? v) => v?.toString() ?? '';

/// ۹۶ نقطه در اینچ ← پیکسل در هر سانتی‌متر
const double pxPerCmAt96Dpi = 96 / 2.54;

/// نوع پوشهٔ تصاویر که کد ابزار از آن خوانده می‌شود
enum AssetKind {
  tools('tools', 'ابزارها'),
  tappe('tappe', 'تپه‌ها'),
  cap('cap', 'کپ‌ها'),
  flower('flower', 'گل‌ها'),
  vol('vol', 'ول‌ها'),
  jantak('jantak', 'جان‌تک'),
  rakab('rakab', 'مدل‌های رکب');

  const AssetKind(this.key, this.label);
  final String key;
  final String label;

  static AssetKind fromKey(String k) => AssetKind.values.firstWhere((e) => e.key == k, orElse: () => AssetKind.tools);
}

/// پوشهٔ خروجی چاپ (جدا از پوشه‌های تصاویر)
const String printOutputFolderKey = 'print_output';

/// بخش‌های لباس که هر کدام بوم جداگانه دارند
enum PartKind {
  front('front', 'جلو بدن و پندول', 60, 110),
  back('back', 'پشت بدن', 60, 110),
  skirt('skirt', 'رکب و دامن', 120, 40),
  sleeve('sleeve', 'آستین', 30, 60),
  pants('pants', 'شلوار', 30, 40),
  tak('tak', 'تک', 30, 30),
  scarf('scarf', 'روسری', 100, 100),
  jantak('jantak', 'جان‌تک', 20, 60),
  vol('vol', 'ول', 100, 10);

  const PartKind(this.key, this.label, this.defaultWidth, this.defaultHeight);
  final String key;
  final String label;
  final double defaultWidth;
  final double defaultHeight;

  static PartKind fromKey(String k) => PartKind.values.firstWhere((e) => e.key == k, orElse: () => PartKind.front);
}

/// یک ابزار/تصویر قرارگرفته روی بوم
class PlacedItem {
  PlacedItem({
    required this.id,
    required this.code,
    required this.kind,
    required this.x,
    required this.y,
    required this.widthCm,
    this.rotation = 0,
    this.flipX = false,
    this.group = '',
  });

  final String id;
  String code;
  AssetKind kind;
  double x; // مرکز، سانتی‌متر از چپ
  double y; // مرکز، سانتی‌متر از بالا
  double widthCm;
  double rotation; // درجه
  bool flipX;
  String group; // برای ردیف‌ها و قرینه‌ها

  PlacedItem copyWith({String? id, double? x, double? y, bool? flipX, String? group}) => PlacedItem(
        id: id ?? this.id,
        code: code,
        kind: kind,
        x: x ?? this.x,
        y: y ?? this.y,
        widthCm: widthCm,
        rotation: rotation,
        flipX: flipX ?? this.flipX,
        group: group ?? this.group,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'kind': kind.key,
        'x': x,
        'y': y,
        'w': widthCm,
        'r': rotation,
        'f': flipX,
        'g': group,
      };

  factory PlacedItem.fromJson(Map<String, dynamic> j) => PlacedItem(
        id: _s(j['id']).isEmpty ? newId() : _s(j['id']),
        code: _s(j['code']),
        kind: AssetKind.fromKey(_s(j['kind'])),
        x: _d(j['x']),
        y: _d(j['y']),
        widthCm: _d(j['w'], 5),
        rotation: _d(j['r']),
        flipX: j['f'] == true,
        group: _s(j['g']),
      );
}

/// بوم یک بخش از لباس
class PartDesign {
  PartDesign({
    required this.kind,
    required this.width,
    required this.height,
    this.pendolWidth = 0,
    this.pendolHeight = 0,
    this.neckWidth = 0,
    this.neckDepth = 0,
    List<PlacedItem>? items,
    this.note = '',
    Map<String, dynamic>? auto,
  })  : items = items ?? [],
        auto = auto ?? {};

  factory PartDesign.blank(PartKind k) {
    final p = PartDesign(kind: k, width: k.defaultWidth, height: k.defaultHeight);
    if (k == PartKind.front) {
      p.pendolWidth = 30;
      p.pendolHeight = 60;
      p.neckWidth = 16;
      p.neckDepth = 12;
    } else if (k == PartKind.back) {
      p.neckWidth = 16;
      p.neckDepth = 3;
    }
    return p;
  }

  final PartKind kind;
  double width;
  double height;
  double pendolWidth; // پندول: مستطیل وسط پایین بدن جلو
  double pendolHeight;
  double neckWidth; // دهانهٔ یقه
  double neckDepth;
  final List<PlacedItem> items;
  String note;

  /// تنظیمات آخرین چیدمان خودکار این بخش (کدهای باند، فاصله‌ها، اندازهٔ جیگ)
  Map<String, dynamic> auto;

  bool get hasPendol => kind == PartKind.front && pendolWidth > 0 && pendolHeight > 0;
  bool get hasNeck => (kind == PartKind.front || kind == PartKind.back) && neckWidth > 0 && neckDepth > 0;

  /// بررسی اندازه‌ها؛ متن خطا یا null
  String? validate() {
    if (width <= 0 || height <= 0 || width > 300 || height > 300) {
      return 'عرض و طول باید عددی مثبت و حداکثر ۳۰۰ سانتی‌متر باشند.';
    }
    if (kind == PartKind.front || kind == PartKind.back) {
      if (height > 180) return 'طول بدن حداکثر ۱۸۰ سانتی‌متر باشد.';
    }
    if (hasPendol && (pendolWidth >= width || pendolHeight >= height)) {
      return 'پندول باید داخل اندازهٔ بدن باشد.';
    }
    if (hasNeck && (neckWidth >= width || neckDepth >= height)) {
      return 'دهانهٔ یقه باید داخل اندازهٔ بدن باشد.';
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'kind': kind.key,
        'width': width,
        'height': height,
        'pendolWidth': pendolWidth,
        'pendolHeight': pendolHeight,
        'neckWidth': neckWidth,
        'neckDepth': neckDepth,
        'items': items.map((e) => e.toJson()).toList(),
        'note': note,
        'auto': auto,
      };

  factory PartDesign.fromJson(Map<String, dynamic> j) {
    final k = PartKind.fromKey(_s(j['kind']));
    return PartDesign(
      kind: k,
      width: _d(j['width'], k.defaultWidth),
      height: _d(j['height'], k.defaultHeight),
      pendolWidth: _d(j['pendolWidth']),
      pendolHeight: _d(j['pendolHeight']),
      neckWidth: _d(j['neckWidth']),
      neckDepth: _d(j['neckDepth']),
      items: ((j['items'] as List?) ?? const [])
          .map((e) => PlacedItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      note: _s(j['note']),
      auto: j['auto'] is Map ? Map<String, dynamic>.from(j['auto'] as Map) : null,
    );
  }
}

class DesignStatus {
  static const draft = 'draft'; // پیش‌نویس
  static const approved = 'approved'; // تأیید مشتری و خروجی چاپ

  static String label(String s) => s == approved ? 'تأییدشده' : 'پیش‌نویس';
}

/// طرح کامل یک لباس
class GarmentDesign {
  GarmentDesign({required this.garmentId, this.status = DesignStatus.draft, Map<PartKind, PartDesign>? parts})
      : parts = parts ?? {};

  final String garmentId;
  String status;
  final Map<PartKind, PartDesign> parts;
  String approvedAt = '';
  List<String> exportedFiles = [];

  PartDesign part(PartKind k) => parts.putIfAbsent(k, () => PartDesign.blank(k));

  /// بخش‌هایی که حداقل یک ابزار دارند
  List<PartKind> get usedParts => PartKind.values.where((k) => (parts[k]?.items.isNotEmpty ?? false)).toList();

  String encode() => jsonEncode({
        'garmentId': garmentId,
        'status': status,
        'approvedAt': approvedAt,
        'exportedFiles': exportedFiles,
        'parts': [for (final p in parts.values) p.toJson()],
      });

  static GarmentDesign decode(String garmentId, String? json) {
    if (json == null || json.isEmpty) return GarmentDesign(garmentId: garmentId);
    final j = jsonDecode(json) as Map<String, dynamic>;
    final d = GarmentDesign(garmentId: garmentId, status: _s(j['status']).isEmpty ? DesignStatus.draft : _s(j['status']));
    d.approvedAt = _s(j['approvedAt']);
    d.exportedFiles = ((j['exportedFiles'] as List?) ?? const []).map((e) => '$e').toList();
    for (final p in (j['parts'] as List?) ?? const []) {
      final part = PartDesign.fromJson(Map<String, dynamic>.from(p as Map));
      d.parts[part.kind] = part;
    }
    return d;
  }
}
