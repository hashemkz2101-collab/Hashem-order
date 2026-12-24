// دیتابیس محلی SQLite و همهٔ عملیات داده
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../brand.dart';
import '../core/format.dart';
import '../models/models.dart';

class AppException implements Exception {
  final String message;
  AppException(this.message);
  @override
  String toString() => message;
}

class LocalDatabase {
  LocalDatabase._(this.db, this.path);
  final Database db;
  final String path;

  static const int schemaVersion = 3;

  static Future<LocalDatabase> open() async {
    sqfliteFfiInit();
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, Brand.dataFolder));
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final path = p.join(dir.path, Brand.databaseFile);
    final db = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (d) async {
          await d.execute('PRAGMA foreign_keys = ON');
          await d.rawQuery('PRAGMA busy_timeout = 8000');
        },
        onCreate: (d, v) async {
          await _createSchema(d);
          await _createDesignerSchema(d);
          await _createDesignKvSchema(d);
        },
        onUpgrade: (d, from, to) async {
          if (from < 2) await _createDesignerSchema(d);
          if (from < 3) await _createDesignKvSchema(d);
        },
      ),
    );
    return LocalDatabase._(db, path);
  }

  /// جدول‌های بوم طراحی (نسخهٔ ۲)
  static Future<void> _createDesignerSchema(Database d) async {
    await d.execute('''CREATE TABLE IF NOT EXISTS designs (
      garment_id TEXT PRIMARY KEY, invoice_id TEXT NOT NULL, garment_code TEXT NOT NULL,
      status TEXT NOT NULL, json TEXT NOT NULL, updated_at TEXT NOT NULL)''');
    await d.execute('CREATE INDEX IF NOT EXISTS designs_invoice ON designs(invoice_id)');
    await d.execute('CREATE TABLE IF NOT EXISTS workstation_folders (name TEXT PRIMARY KEY, path TEXT NOT NULL)');
  }

  /// تنظیمات طراحی و تعریف مدل‌های طراحی (نسخهٔ ۳)
  static Future<void> _createDesignKvSchema(Database d) async {
    await d.execute('CREATE TABLE IF NOT EXISTS design_kv (key TEXT PRIMARY KEY, json TEXT NOT NULL)');
  }

  static Future<void> _createSchema(Database d) async {
    final b = d.batch();
    b.execute('CREATE TABLE settings (id INTEGER PRIMARY KEY CHECK(id=1), json TEXT NOT NULL)');
    b.execute('CREATE TABLE counters (name TEXT PRIMARY KEY, value INTEGER NOT NULL)');
    b.execute('''CREATE TABLE users (
      id TEXT PRIMARY KEY, username TEXT NOT NULL UNIQUE, display_name TEXT NOT NULL,
      role TEXT NOT NULL, active INTEGER NOT NULL DEFAULT 1,
      password_hash TEXT NOT NULL, salt TEXT NOT NULL)''');
    b.execute('''CREATE TABLE accounts (
      id TEXT PRIMARY KEY, title TEXT NOT NULL, kind TEXT NOT NULL, active INTEGER NOT NULL DEFAULT 1)''');
    b.execute('''CREATE TABLE model_categories (
      id TEXT PRIMARY KEY, name TEXT NOT NULL, sort_order INTEGER NOT NULL DEFAULT 0,
      active INTEGER NOT NULL DEFAULT 1)''');
    b.execute('''CREATE TABLE models (
      id TEXT PRIMARY KEY, category_id TEXT NOT NULL, code TEXT NOT NULL, name TEXT NOT NULL,
      normal_price INTEGER NOT NULL DEFAULT 0, urgent_price INTEGER NOT NULL DEFAULT 0,
      has_scarf INTEGER NOT NULL DEFAULT 0, has_jantak INTEGER NOT NULL DEFAULT 0,
      active INTEGER NOT NULL DEFAULT 1)''');
    b.execute('''CREATE TABLE print_types (
      id TEXT PRIMARY KEY, name TEXT NOT NULL, extra_price INTEGER NOT NULL DEFAULT 0,
      active INTEGER NOT NULL DEFAULT 1)''');
    b.execute('''CREATE TABLE workers (
      id TEXT PRIMARY KEY, name TEXT NOT NULL, phone TEXT NOT NULL DEFAULT '',
      share_percent INTEGER NOT NULL DEFAULT 0, active INTEGER NOT NULL DEFAULT 1)''');
    b.execute('''CREATE TABLE customers (
      customer_key TEXT PRIMARY KEY, name TEXT NOT NULL, phone TEXT NOT NULL,
      search_name TEXT NOT NULL, updated_at TEXT NOT NULL)''');
    b.execute('CREATE INDEX customers_phone ON customers(phone)');
    b.execute('''CREATE TABLE invoices (
      id TEXT PRIMARY KEY, invoice_no TEXT, status TEXT NOT NULL, json TEXT NOT NULL,
      search TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL, updated_at TEXT NOT NULL)''');
    b.execute('CREATE INDEX invoices_number ON invoices(invoice_no)');
    b.execute('CREATE INDEX invoices_page ON invoices(status, updated_at DESC)');
    b.execute('''CREATE TABLE receipts (
      id TEXT PRIMARY KEY, kind TEXT NOT NULL, ref_no TEXT NOT NULL, account_id TEXT NOT NULL,
      account_title TEXT NOT NULL, amount INTEGER NOT NULL, note TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL, user_name TEXT NOT NULL DEFAULT '')''');
    b.execute('CREATE INDEX receipts_date ON receipts(created_at)');
    b.execute('''CREATE TABLE shelf_occupancy (
      garment_code TEXT PRIMARY KEY, shelf_code TEXT NOT NULL UNIQUE, invoice_id TEXT NOT NULL,
      stored_at TEXT NOT NULL, worker_id TEXT)''');
    b.execute('''CREATE TABLE small_works (
      id TEXT PRIMARY KEY, no TEXT NOT NULL, customer_name TEXT NOT NULL, phone TEXT NOT NULL,
      description TEXT NOT NULL, amount INTEGER NOT NULL, paid_amount INTEGER NOT NULL,
      worker_id TEXT NOT NULL DEFAULT '', worker_name TEXT NOT NULL DEFAULT '',
      worker_share INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL, user_name TEXT NOT NULL DEFAULT '')''');
    b.insert('settings', {'id': 1, 'json': jsonEncode(BranchSettings().toJson())});
    await b.commit(noResult: true);

    // داده‌های اولیهٔ پیشنهادی (قابل ویرایش در تنظیمات)
    await d.insert('print_types', PrintType(id: newId(), name: 'چاپ کامپیوتری').toRow());
    await d.insert('print_types', PrintType(id: newId(), name: 'چاپ دستی').toRow());
    await d.insert('accounts', MoneyAccount(id: newId(), title: 'صندوق شعبه', kind: 'cash').toRow());
    var order = 0;
    for (final name in ['لباس', 'شلوار', 'روسری', 'چادر']) {
      await d.insert('model_categories', ModelCategory(id: newId(), name: name, sortOrder: order++).toRow());
    }
  }

  // ---------------------------------------------------------------- تنظیمات
  Future<BranchSettings> loadSettings() async {
    final rows = await db.query('settings', where: 'id=1');
    if (rows.isEmpty) return BranchSettings();
    return BranchSettings.fromJson(jsonDecode(rows.first['json'] as String) as Map<String, dynamic>);
  }

  Future<void> saveSettings(BranchSettings s) async {
    await db.insert('settings', {'id': 1, 'json': jsonEncode(s.toJson())},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---------------------------------------------------------------- کاربران
  static String _hash(String password, String salt) =>
      sha256.convert(utf8.encode('$salt::$password::hashem-order')).toString();

  static String _newSalt() {
    final r = Random.secure();
    return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  Future<int> userCount() async =>
      _firstInt(await db.rawQuery('SELECT COUNT(*) FROM users')) ?? 0;

  Future<List<AppUser>> users() async =>
      (await db.query('users', orderBy: 'username')).map(AppUser.fromRow).toList();

  Future<AppUser> createUser({
    required String username,
    required String displayName,
    required String password,
    required String role,
  }) async {
    final u = username.trim().toLowerCase();
    if (u.isEmpty) throw AppException('نام کاربری را وارد کنید.');
    if (password.length < 4) throw AppException('رمز عبور باید حداقل ۴ نویسه باشد.');
    final exists = await db.query('users', where: 'username=?', whereArgs: [u]);
    if (exists.isNotEmpty) throw AppException('این نام کاربری قبلاً ثبت شده است.');
    final salt = _newSalt();
    final user = AppUser(
      id: newId(),
      username: u,
      displayName: displayName.trim().isEmpty ? u : displayName.trim(),
      role: role,
      active: true,
      passwordHash: _hash(password, salt),
      salt: salt,
    );
    await db.insert('users', user.toRow());
    return user;
  }

  Future<void> updateUser(AppUser user, {String? newPassword}) async {
    if (newPassword != null && newPassword.isNotEmpty) {
      if (newPassword.length < 4) throw AppException('رمز عبور باید حداقل ۴ نویسه باشد.');
      user.salt = _newSalt();
      user.passwordHash = _hash(newPassword, user.salt);
    }
    if (!user.isAdmin || !user.active) {
      final admins = _firstInt(await db.rawQuery(
              "SELECT COUNT(*) FROM users WHERE role='admin' AND active=1 AND id<>?", [user.id])) ??
          0;
      if (admins == 0) throw AppException('حداقل یک مدیر فعال باید باقی بماند.');
    }
    await db.update('users', user.toRow(), where: 'id=?', whereArgs: [user.id]);
  }

  Future<AppUser> login(String username, String password) async {
    final rows = await db.query('users', where: 'username=?', whereArgs: [username.trim().toLowerCase()]);
    if (rows.isEmpty) throw AppException('نام کاربری یا رمز عبور صحیح نیست.');
    final user = AppUser.fromRow(rows.first);
    if (_hash(password, user.salt) != user.passwordHash) {
      throw AppException('نام کاربری یا رمز عبور صحیح نیست.');
    }
    if (!user.active) throw AppException('این حساب کاربری غیرفعال است.');
    return user;
  }

  // ---------------------------------------------------------------- اطلاعات پایه
  Future<List<MoneyAccount>> accounts({bool onlyActive = false}) async => (await db.query('accounts',
          where: onlyActive ? 'active=1' : null, orderBy: 'kind, title'))
      .map(MoneyAccount.fromRow)
      .toList();

  Future<void> saveAccount(MoneyAccount a) async =>
      db.insert('accounts', a.toRow(), conflictAlgorithm: ConflictAlgorithm.replace);

  Future<List<ModelCategory>> categories({bool onlyActive = false}) async => (await db.query(
          'model_categories',
          where: onlyActive ? 'active=1' : null,
          orderBy: 'sort_order, name'))
      .map(ModelCategory.fromRow)
      .toList();

  Future<void> saveCategory(ModelCategory c) async =>
      db.insert('model_categories', c.toRow(), conflictAlgorithm: ConflictAlgorithm.replace);

  Future<List<GarmentModel>> models({bool onlyActive = false}) async =>
      (await db.query('models', where: onlyActive ? 'active=1' : null, orderBy: 'code, name'))
          .map(GarmentModel.fromRow)
          .toList();

  Future<void> saveModel(GarmentModel m) async {
    final dup = await db.query('models',
        where: 'code=? AND id<>? AND category_id=?', whereArgs: [m.code.trim(), m.id, m.categoryId]);
    if (m.code.trim().isNotEmpty && dup.isNotEmpty) {
      throw AppException('کد مدل در این دسته تکراری است.');
    }
    await db.insert('models', m.toRow(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<PrintType>> printTypes({bool onlyActive = false}) async =>
      (await db.query('print_types', where: onlyActive ? 'active=1' : null, orderBy: 'name'))
          .map(PrintType.fromRow)
          .toList();

  Future<void> savePrintType(PrintType t) async =>
      db.insert('print_types', t.toRow(), conflictAlgorithm: ConflictAlgorithm.replace);

  Future<List<Worker>> workers({bool onlyActive = false}) async =>
      (await db.query('workers', where: onlyActive ? 'active=1' : null, orderBy: 'name'))
          .map(Worker.fromRow)
          .toList();

  Future<void> saveWorker(Worker w) async =>
      db.insert('workers', w.toRow(), conflictAlgorithm: ConflictAlgorithm.replace);

  // ---------------------------------------------------------------- مشتری‌ها
  Future<void> rememberCustomer(Customer c) async {
    final name = c.name.trim();
    if (name.isEmpty) return;
    final phone = enDigits(c.phone.trim());
    final key = phone.isNotEmpty ? 'p:$phone' : 'n:${searchKey(name)}';
    await db.insert(
      'customers',
      {'customer_key': key, 'name': name, 'phone': phone, 'search_name': searchKey(name), 'updated_at': nowIso()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Customer>> findCustomers(String query) async {
    final q = searchKey(query);
    if (q.isEmpty) return [];
    final rows = await db.query('customers',
        where: 'search_name LIKE ? OR phone LIKE ?',
        whereArgs: ['%$q%', '%$q%'],
        orderBy: 'updated_at DESC',
        limit: 12);
    return rows.map((r) => Customer(name: r['name'] as String, phone: r['phone'] as String)).toList();
  }

  // ---------------------------------------------------------------- فاکتورها
  Future<int> _nextCounter(DatabaseExecutor ex, String name) async {
    await ex.rawInsert('INSERT OR IGNORE INTO counters(name,value) VALUES(?,0)', [name]);
    await ex.rawUpdate('UPDATE counters SET value=value+1 WHERE name=?', [name]);
    return _firstInt(await ex.rawQuery('SELECT value FROM counters WHERE name=?', [name])) ?? 1;
  }

  Future<void> _writeInvoice(DatabaseExecutor ex, Invoice inv) async {
    inv.updatedAt = nowIso();
    if (inv.createdAt.isEmpty) inv.createdAt = inv.updatedAt;
    await ex.insert(
      'invoices',
      {
        'id': inv.id,
        'invoice_no': inv.invoiceNo,
        'status': inv.status,
        'json': jsonEncode(inv.toJson()),
        'search': inv.searchText,
        'created_at': inv.createdAt,
        'updated_at': inv.updatedAt,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// ذخیرهٔ فاکتور موقت (بدون شماره)
  Future<void> saveDraft(Invoice inv) async {
    if (!inv.isDraft) throw AppException('فاکتور دائم را باید از مسیر ثبت دائم ذخیره کرد.');
    await _writeInvoice(db, inv);
  }

  /// ثبت دائم: شماره‌گذاری فاکتور و لباس‌ها + ثبت پرداخت اولیه
  Future<Invoice> finalizeInvoice(
    Invoice inv, {
    required String branchCode,
    required String userName,
    int newPayment = 0,
    MoneyAccount? account,
  }) async {
    if (inv.customer.name.trim().isEmpty) throw AppException('نام مشتری را وارد کنید.');
    if (inv.garments.isEmpty) throw AppException('حداقل یک لباس به فاکتور اضافه کنید.');
    for (final g in inv.garments) {
      if (g.modelId.isEmpty) throw AppException('مدل همهٔ لباس‌ها را انتخاب کنید.');
    }
    if (newPayment < 0) throw AppException('مبلغ پرداخت نمی‌تواند منفی باشد.');
    if (newPayment > 0 && account == null) {
      throw AppException('برای دریافت وجه حساب کارت یا صندوق شعبه را انتخاب کنید.');
    }
    await db.transaction((tx) async {
      if (inv.invoiceNo.isEmpty) {
        final n = await _nextCounter(tx, 'invoice');
        inv.invoiceNo = '$branchCode-$n';
        inv.registeredBy = userName;
      }
      // شماره‌گذاری لباس‌های جدید با ادامهٔ بزرگ‌ترین ردیف موجود
      var maxIndex = 0;
      for (final g in inv.garments) {
        final parts = g.code.split('-');
        final idx = parts.length > 1 ? int.tryParse(parts.last) ?? 0 : 0;
        if (g.code.startsWith('${inv.invoiceNo}-') && idx > maxIndex) maxIndex = idx;
      }
      for (final g in inv.garments) {
        if (!g.code.startsWith('${inv.invoiceNo}-')) {
          maxIndex++;
          g.code = '${inv.invoiceNo}-$maxIndex';
        }
      }
      if (inv.status != InvoiceStatus.returned) inv.status = InvoiceStatus.finalized;
      if (inv.finalizedAt.isEmpty) inv.finalizedAt = nowIso();
      if (newPayment > 0) {
        inv.paidAmount += newPayment;
        await tx.insert(
            'receipts',
            Receipt(
              id: newId(),
              kind: 'invoice',
              refNo: inv.invoiceNo,
              accountId: account!.id,
              accountTitle: account.title,
              amount: newPayment,
              createdAt: nowIso(),
              userName: userName,
            ).toRow());
      }
      await _writeInvoice(tx, inv);
    });
    await rememberCustomer(inv.customer);
    return inv;
  }

  Future<void> deleteDraft(String id) async {
    final rows = await db.query('invoices', columns: ['status'], where: 'id=?', whereArgs: [id]);
    if (rows.isNotEmpty && rows.first['status'] != InvoiceStatus.draft) {
      throw AppException('فقط فاکتور موقت قابل حذف است.');
    }
    await db.delete('invoices', where: 'id=?', whereArgs: [id]);
  }

  Future<Invoice?> invoiceById(String id) async {
    final rows = await db.query('invoices', where: 'id=?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Invoice.fromJson(jsonDecode(rows.first['json'] as String) as Map<String, dynamic>);
  }

  Future<Invoice?> invoiceByNo(String no) async {
    final rows = await db.query('invoices', where: 'invoice_no=?', whereArgs: [enDigits(no.trim())]);
    if (rows.isEmpty) return null;
    return Invoice.fromJson(jsonDecode(rows.first['json'] as String) as Map<String, dynamic>);
  }

  /// پیدا کردن فاکتور از روی شمارهٔ فاکتور یا شمارهٔ لباس
  Future<Invoice?> invoiceByAnyCode(String code) async {
    final c = enDigits(code.trim());
    if (c.isEmpty) return null;
    final direct = await invoiceByNo(c);
    if (direct != null) return direct;
    final parts = c.split('-');
    if (parts.length >= 3) {
      return invoiceByNo(parts.sublist(0, parts.length - 1).join('-'));
    }
    return null;
  }

  Future<List<Invoice>> invoices({
    List<String> statuses = const [InvoiceStatus.finalized, InvoiceStatus.returned],
    String query = '',
    int limit = 50,
    int offset = 0,
  }) async {
    final where = <String>['status IN (${List.filled(statuses.length, '?').join(',')})'];
    final args = <Object?>[...statuses];
    final q = searchKey(query);
    if (q.isNotEmpty) {
      where.add('search LIKE ?');
      args.add('%$q%');
    }
    final rows = await db.query('invoices',
        where: where.join(' AND '),
        whereArgs: args,
        orderBy: 'updated_at DESC',
        limit: limit,
        offset: offset);
    return rows
        .map((r) => Invoice.fromJson(jsonDecode(r['json'] as String) as Map<String, dynamic>))
        .toList();
  }

  /// دریافت وجه برای فاکتور دائم
  Future<Invoice> addPayment(Invoice inv, int amount, MoneyAccount account, String userName,
      {String kind = 'invoice', String note = ''}) async {
    if (amount <= 0) throw AppException('مبلغ صحیح وارد کنید.');
    await db.transaction((tx) async {
      inv.paidAmount += amount;
      await tx.insert(
          'receipts',
          Receipt(
                  id: newId(),
                  kind: kind,
                  refNo: inv.invoiceNo,
                  accountId: account.id,
                  accountTitle: account.title,
                  amount: amount,
                  note: note,
                  createdAt: nowIso(),
                  userName: userName)
              .toRow());
      await _writeInvoice(tx, inv);
    });
    return inv;
  }

  /// برگشت کل فاکتور یا بازپرداخت/برگشت تعدادی لباس
  Future<Invoice> registerReturn(
    Invoice inv, {
    required Set<String> garmentIds,
    required bool wholeInvoice,
    required int refund,
    MoneyAccount? account,
    required String reason,
    required String userName,
  }) async {
    if (reason.trim().isEmpty) throw AppException('دلیل برگشت را وارد کنید.');
    if (refund < 0 || refund > inv.paidAmount) {
      throw AppException('مبلغ باید بین صفر و ${money(inv.paidAmount)} باشد.');
    }
    if (refund > 0 && account == null) throw AppException('حساب پرداخت وجه را انتخاب کنید.');
    await db.transaction((tx) async {
      for (final g in inv.garments) {
        if (wholeInvoice || garmentIds.contains(g.id)) {
          if (g.shelfCode.isNotEmpty) {
            await tx.delete('shelf_occupancy', where: 'garment_code=?', whereArgs: [g.code]);
            g.shelfCode = '';
          }
          g.status = GarmentStatus.returned;
        }
      }
      if (wholeInvoice) inv.status = InvoiceStatus.returned;
      inv.returnReason = reason.trim();
      if (refund > 0) {
        inv.paidAmount -= refund;
        inv.refundedAmount += refund;
        await tx.insert(
            'receipts',
            Receipt(
                    id: newId(),
                    kind: 'refund',
                    refNo: inv.invoiceNo,
                    accountId: account!.id,
                    accountTitle: account.title,
                    amount: -refund,
                    note: reason.trim(),
                    createdAt: nowIso(),
                    userName: userName)
                .toRow());
      }
      await _writeInvoice(tx, inv);
    });
    return inv;
  }

  // ---------------------------------------------------------------- قفسه و تحویل
  Future<Map<String, String>> shelfMap() async {
    final rows = await db.query('shelf_occupancy');
    return {for (final r in rows) r['shelf_code'] as String: r['garment_code'] as String};
  }

  /// قرار دادن لباس آماده در قفسه (بایگانی)
  Future<Invoice> storeOnShelf(Invoice inv, String garmentId, String shelf, {String workerId = ''}) async {
    final g = inv.garments.firstWhere((x) => x.id == garmentId);
    if (inv.isDraft) throw AppException('فاکتور هنوز دائم نشده است.');
    if (g.status == GarmentStatus.delivered) throw AppException('این لباس قبلاً تحویل شده است.');
    if (g.status == GarmentStatus.returned) throw AppException('این لباس برگشت داده شده است.');
    await db.transaction((tx) async {
      final busy = await tx.query('shelf_occupancy', where: 'shelf_code=?', whereArgs: [shelf]);
      if (busy.isNotEmpty && busy.first['garment_code'] != g.code) {
        throw AppException('خانهٔ $shelf پر است.');
      }
      await tx.delete('shelf_occupancy', where: 'garment_code=?', whereArgs: [g.code]);
      await tx.insert('shelf_occupancy', {
        'garment_code': g.code,
        'shelf_code': shelf,
        'invoice_id': inv.id,
        'stored_at': nowIso(),
        'worker_id': workerId,
      });
      g.status = GarmentStatus.ready;
      if (g.readyAt.isEmpty) g.readyAt = nowIso();
      g.shelfCode = shelf;
      if (workerId.isNotEmpty) g.workerId = workerId;
      await _writeInvoice(tx, inv);
    });
    return inv;
  }

  /// همهٔ خانه‌های خالی قفسه‌ها به ترتیب (قفسهٔ اول، ردیف به ردیف)
  Future<List<String>> freeShelves(BranchSettings s) async {
    final used = (await shelfMap()).keys.toSet();
    return [
      for (final u in s.shelfUnits)
        for (final code in u.allCodes)
          if (!used.contains(code)) code,
    ];
  }

  /// اولین خانهٔ خالی قفسه
  Future<String?> firstFreeShelf(BranchSettings s) async => (await freeShelves(s)).firstOrNull;

  /// فاکتورهایی که شمارهٔ آن‌ها با ورودی (با یا بدون کد شعبه) شروع می‌شود؛ تطبیق کامل اول می‌آید
  Future<List<Invoice>> findInvoices(String input, String branchCode) async {
    final c = enDigits(input.trim());
    if (c.isEmpty) return [];
    final out = <Invoice>[];
    final seen = <String>{};
    void add(Invoice? i) {
      if (i != null && !i.isDraft && seen.add(i.id)) out.add(i);
    }

    final full = c.startsWith('$branchCode-') ? c : '$branchCode-$c';
    // شمارهٔ فاکتور (کامل یا بدون کد شعبه) یا شمارهٔ لباس (فاکتور-ردیف)
    add(await invoiceByNo(full));
    add(await invoiceByNo(c));
    final parts = full.split('-');
    if (parts.length >= 3) add(await invoiceByNo(parts.sublist(0, parts.length - 1).join('-')));
    final rows = await db.query('invoices',
        where: "invoice_no LIKE ? AND status != 'draft'",
        whereArgs: ['$full%'],
        orderBy: 'updated_at DESC',
        limit: 30);
    for (final r in rows) {
      add(Invoice.fromJson(jsonDecode(r['json'] as String) as Map<String, dynamic>));
    }
    return out;
  }

  /// تحویل لباس‌های انتخاب‌شده به مشتری همراه با دریافت وجه
  Future<Invoice> deliver(Invoice inv, Set<String> garmentIds,
      {int payment = 0, MoneyAccount? account, required String userName}) async {
    if (garmentIds.isEmpty) throw AppException('لباس‌های آماده‌ای را که مشتری تحویل می‌گیرد انتخاب کنید.');
    if (payment < 0) throw AppException('مبلغ پرداخت نمی‌تواند منفی باشد.');
    if (payment > 0 && account == null) throw AppException('حساب کارت یا صندوق را انتخاب کنید.');
    await db.transaction((tx) async {
      final now = nowIso();
      for (final g in inv.garments.where((x) => garmentIds.contains(x.id))) {
        if (g.status == GarmentStatus.returned || g.status == GarmentStatus.delivered) continue;
        await tx.delete('shelf_occupancy', where: 'garment_code=?', whereArgs: [g.code]);
        g.status = GarmentStatus.delivered;
        g.shelfCode = '';
        g.deliveredAt = now;
      }
      if (payment > 0) {
        inv.paidAmount += payment;
        await tx.insert(
            'receipts',
            Receipt(
                    id: newId(),
                    kind: 'invoice',
                    refNo: inv.invoiceNo,
                    accountId: account!.id,
                    accountTitle: account.title,
                    amount: payment,
                    note: 'تحویل',
                    createdAt: now,
                    userName: userName)
                .toRow());
      }
      await _writeInvoice(tx, inv);
    });
    return inv;
  }

  // ---------------------------------------------------------------- خرده‌کاری
  Future<SmallWork> createSmallWork(SmallWork w, MoneyAccount? account) async {
    if (w.customerName.trim().isEmpty) throw AppException('نام مشتری را وارد کنید.');
    if (w.amount <= 0) throw AppException('مبلغ صحیح وارد کنید.');
    if (w.paidAmount < 0 || w.paidAmount > w.amount) {
      throw AppException('مبلغ پرداخت باید بین صفر و مبلغ کار باشد.');
    }
    if (w.paidAmount > 0 && account == null) throw AppException('حساب دریافت وجه را انتخاب کنید.');
    await db.transaction((tx) async {
      final n = await _nextCounter(tx, 'small_work');
      w.no = 'خ-$n';
      await tx.insert('small_works', w.toRow());
      if (w.paidAmount > 0) {
        await tx.insert(
            'receipts',
            Receipt(
                    id: newId(),
                    kind: 'small_work',
                    refNo: w.no,
                    accountId: account!.id,
                    accountTitle: account.title,
                    amount: w.paidAmount,
                    createdAt: w.createdAt,
                    userName: w.userName)
                .toRow());
      }
    });
    await rememberCustomer(Customer(name: w.customerName, phone: w.phone));
    return w;
  }

  Future<void> paySmallWork(SmallWork w, int amount, MoneyAccount account, String userName) async {
    if (amount <= 0 || amount > w.remaining) throw AppException('مبلغ صحیح وارد کنید.');
    await db.transaction((tx) async {
      w.paidAmount += amount;
      await tx.update('small_works', {'paid_amount': w.paidAmount}, where: 'id=?', whereArgs: [w.id]);
      await tx.insert(
          'receipts',
          Receipt(
                  id: newId(),
                  kind: 'small_work',
                  refNo: w.no,
                  accountId: account.id,
                  accountTitle: account.title,
                  amount: amount,
                  createdAt: nowIso(),
                  userName: userName)
              .toRow());
    });
  }

  Future<List<SmallWork>> smallWorks({String query = '', int limit = 100}) async {
    final q = searchKey(query);
    final rows = await db.query('small_works',
        where: q.isEmpty ? null : '(customer_name LIKE ? OR phone LIKE ? OR no LIKE ? OR description LIKE ?)',
        whereArgs: q.isEmpty ? null : ['%$q%', '%$q%', '%$q%', '%$q%'],
        orderBy: 'created_at DESC',
        limit: limit);
    return rows.map(SmallWork.fromRow).toList();
  }

  // ---------------------------------------------------------------- گزارش‌ها
  Future<List<Receipt>> receipts(DateTime from, DateTime to) async {
    final start = DateTime(from.year, from.month, from.day).toUtc().toIso8601String();
    final end = DateTime(to.year, to.month, to.day).add(const Duration(days: 1)).toUtc().toIso8601String();
    final rows = await db.query('receipts',
        where: 'created_at >= ? AND created_at < ?', whereArgs: [start, end], orderBy: 'created_at DESC');
    return rows.map(Receipt.fromRow).toList();
  }

  Future<Map<String, int>> dashboardStats() async {
    Future<int> count(String sql, [List<Object?>? args]) async =>
        _firstInt(await db.rawQuery(sql, args)) ?? 0;
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day).toUtc().toIso8601String();
    return {
      'drafts': await count("SELECT COUNT(*) FROM invoices WHERE status='draft'"),
      'todayInvoices':
          await count("SELECT COUNT(*) FROM invoices WHERE status<>'draft' AND created_at >= ?", [start]),
      'onShelf': await count('SELECT COUNT(*) FROM shelf_occupancy'),
      'todayIncome': await count('SELECT COALESCE(SUM(amount),0) FROM receipts WHERE created_at >= ?', [start]),
    };
  }

  // ---------------------------------------------------------------- طراحی
  Future<Map<String, String>> workstationFolders() async {
    final rows = await db.query('workstation_folders');
    return {for (final r in rows) r['name'] as String: r['path'] as String};
  }

  Future<void> saveWorkstationFolder(String name, String path) async {
    if (path.isEmpty) {
      await db.delete('workstation_folders', where: 'name=?', whereArgs: [name]);
    } else {
      await db.insert('workstation_folders', {'name': name, 'path': path},
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  /// متن JSON طرح یک لباس، یا null اگر هنوز طراحی نشده
  Future<String?> loadDesignJson(String garmentId) async {
    final rows = await db.query('designs', columns: ['json'], where: 'garment_id=?', whereArgs: [garmentId]);
    return rows.isEmpty ? null : rows.first['json'] as String;
  }

  Future<void> saveDesignJson({
    required String garmentId,
    required String invoiceId,
    required String garmentCode,
    required String status,
    required String json,
  }) async {
    await db.insert(
      'designs',
      {
        'garment_id': garmentId,
        'invoice_id': invoiceId,
        'garment_code': garmentCode,
        'status': status,
        'json': json,
        'updated_at': nowIso(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// وضعیت طرح لباس‌های یک فاکتور: garmentId → status
  Future<Map<String, String>> designStatuses(String invoiceId) async {
    final rows = await db.query('designs', columns: ['garment_id', 'status'], where: 'invoice_id=?', whereArgs: [invoiceId]);
    return {for (final r in rows) r['garment_id'] as String: r['status'] as String};
  }

  Future<String?> designKv(String key) async {
    final rows = await db.query('design_kv', columns: ['json'], where: 'key=?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['json'] as String;
  }

  Future<void> saveDesignKv(String key, String json) async {
    await db.insert('design_kv', {'key': key, 'json': json}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---------------------------------------------------------------- پشتیبان
  static const _backupTables = [
    'settings',
    'counters',
    'users',
    'accounts',
    'model_categories',
    'models',
    'print_types',
    'workers',
    'customers',
    'invoices',
    'receipts',
    'shelf_occupancy',
    'small_works',
    'designs',
    'design_kv',
  ];

  Future<String> exportBackup() async {
    final data = <String, dynamic>{
      'app': Brand.latinName,
      'schema': schemaVersion,
      'createdAt': nowIso(),
    };
    final tables = <String, dynamic>{};
    for (final t in _backupTables) {
      tables[t] = await db.query(t);
    }
    data['tables'] = tables;
    return jsonEncode(data);
  }

  /// بازگردانی کامل پشتیبان (همهٔ اطلاعات فعلی جایگزین می‌شود)
  Future<void> importBackup(String json) async {
    final Map<String, dynamic> data;
    try {
      data = jsonDecode(json) as Map<String, dynamic>;
    } catch (_) {
      throw AppException('فایل پشتیبان معتبر نیست.');
    }
    if (!Brand.backupAppIds.contains(data['app']) || data['tables'] is! Map) {
      throw AppException('این فایل پشتیبانِ این برنامه نیست.');
    }
    final fileSchema = data['schema'];
    if (fileSchema is int && fileSchema > schemaVersion) {
      throw AppException('این پشتیبان با نسخهٔ جدیدتری از برنامه ساخته شده؛ برنامه را به‌روز کنید.');
    }
    final tables = Map<String, dynamic>.from(data['tables'] as Map);
    if ((tables['users'] as List?)?.isEmpty ?? true) {
      throw AppException('فایل پشتیبان کاربر ندارد و قابل بازگردانی نیست.');
    }
    await db.transaction((tx) async {
      for (final t in _backupTables) {
        await tx.delete(t);
        final rows = (tables[t] as List?) ?? const []; // پشتیبان قدیمی ممکن است جدول طرح نداشته باشد
        for (final r in rows) {
          await tx.insert(t, Map<String, Object?>.from(r as Map));
        }
      }
    });
  }
}

int? _firstInt(List<Map<String, Object?>> rows) {
  if (rows.isEmpty || rows.first.isEmpty) return null;
  final v = rows.first.values.first;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse('$v');
}
