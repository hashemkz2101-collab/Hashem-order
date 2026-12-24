// تعریف قفسه‌ها: چند نوع قفسه، هرکدام با تعداد ردیف و ستون و نوع برچسب (عدد یا حرف انگلیسی)
class ShelfUnit {
  ShelfUnit({this.name = '', this.rows = 5, this.cols = 10, this.letters = lettersNone});

  /// برچسب‌گذاری: هر دو عدد
  static const lettersNone = 'none';

  /// ردیف‌ها حرف (A, B, …) و ستون‌ها عدد
  static const lettersRows = 'rows';

  /// ستون‌ها حرف و ردیف‌ها عدد
  static const lettersCols = 'cols';

  /// نام نوع قفسه. اگر خالی باشد کد خانه بدون پیشوند است (مثل ۱-۳)
  String name;
  int rows;
  int cols;
  String letters;

  /// حداکثر تعداد روی محور حرفی (A تا Z)
  static const maxLetters = 26;

  static String letter(int i) => String.fromCharCode(65 + i);

  String rowLabel(int r) => letters == lettersRows ? letter(r) : '${r + 1}';
  String colLabel(int c) => letters == lettersCols ? letter(c) : '${c + 1}';

  /// کد خانه، مثل `1-3` یا `A-3` یا `قفسه۲:B-4`
  String code(int r, int c) => '${name.trim().isEmpty ? '' : '${name.trim()}:'}${rowLabel(r)}-${colLabel(c)}';

  List<String> get allCodes => [
        for (var r = 0; r < rows; r++)
          for (var c = 0; c < cols; c++) code(r, c),
      ];

  /// خطای اعتبارسنجی یا null
  String? validate() {
    if (rows < 1 || cols < 1) return 'تعداد ردیف و ستون باید حداقل ۱ باشد.';
    if (rows > 99 || cols > 99) return 'تعداد ردیف و ستون حداکثر ۹۹ است.';
    if (letters == lettersRows && rows > maxLetters) return 'ردیف‌های حرفی حداکثر ۲۶ تا (A تا Z) است.';
    if (letters == lettersCols && cols > maxLetters) return 'ستون‌های حرفی حداکثر ۲۶ تا (A تا Z) است.';
    return null;
  }

  ShelfUnit copy() => ShelfUnit(name: name, rows: rows, cols: cols, letters: letters);

  Map<String, dynamic> toJson() => {'name': name, 'rows': rows, 'cols': cols, 'letters': letters};

  factory ShelfUnit.fromJson(Map<String, dynamic> j) => ShelfUnit(
        name: '${j['name'] ?? ''}',
        rows: j['rows'] is num ? (j['rows'] as num).toInt() : int.tryParse('${j['rows']}') ?? 5,
        cols: j['cols'] is num ? (j['cols'] as num).toInt() : int.tryParse('${j['cols']}') ?? 10,
        letters: '${j['letters'] ?? lettersNone}',
      );
}
