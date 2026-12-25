// مدل‌های دادهٔ برنامه
import '../core/format.dart';
import '../core/shelves.dart';

int _i(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);
String _s(Object? v) => v?.toString() ?? '';
bool _b(Object? v) => v == true || v == 1 || v == '1' || v == 'true';

/// تنظیمات شعبه
class BranchSettings {
  String complexName;
  String branchName;
  String branchCode;
  String phone;
  String address;
  String invoiceFooter;
  String logoPath; // لوگوی فروشگاه برای چاپ فاکتور
  bool darkTheme; // تم تاریک برنامه
  int scarfPrice; // روسری
  int jantakPrice; // جان‌تک
  int cuttingPrice; // برش
  int shelfRows;
  int shelfColumns;

  /// انواع قفسه؛ اگر خالی باشد از shelfRows × shelfColumns یک قفسهٔ عددی ساخته می‌شود
  List<ShelfUnit> shelves;

  BranchSettings({
    this.complexName = '',
    this.branchName = '',
    this.branchCode = '',
    this.phone = '',
    this.address = '',
    this.invoiceFooter = '',
    this.logoPath = '',
    this.darkTheme = false,
    this.scarfPrice = 0,
    this.jantakPrice = 0,
    this.cuttingPrice = 0,
    this.shelfRows = 5,
    this.shelfColumns = 10,
    List<ShelfUnit>? shelves,
  }) : shelves = shelves ?? [];

  List<ShelfUnit> get shelfUnits =>
      shelves.isNotEmpty ? shelves : [ShelfUnit(rows: shelfRows, cols: shelfColumns)];

  bool get isConfigured => branchName.isNotEmpty && branchCode.isNotEmpty;

  Map<String, dynamic> toJson() => {
        'complexName': complexName,
        'branchName': branchName,
        'branchCode': branchCode,
        'phone': phone,
        'address': address,
        'invoiceFooter': invoiceFooter,
        'logoPath': logoPath,
        'darkTheme': darkTheme,
        'scarfPrice': scarfPrice,
        'jantakPrice': jantakPrice,
        'cuttingPrice': cuttingPrice,
        'shelfRows': shelfRows,
        'shelfColumns': shelfColumns,
        'shelves': shelves.map((e) => e.toJson()).toList(),
      };

  factory BranchSettings.fromJson(Map<String, dynamic> j) => BranchSettings(
        complexName: _s(j['complexName']),
        branchName: _s(j['branchName']),
        branchCode: _s(j['branchCode']),
        phone: _s(j['phone']),
        address: _s(j['address']),
        invoiceFooter: _s(j['invoiceFooter']),
        logoPath: _s(j['logoPath']),
        darkTheme: _b(j['darkTheme']),
        scarfPrice: _i(j['scarfPrice']),
        jantakPrice: _i(j['jantakPrice']),
        cuttingPrice: _i(j['cuttingPrice']),
        shelfRows: _i(j['shelfRows'] ?? 5),
        shelfColumns: _i(j['shelfColumns'] ?? 10),
        shelves: ((j['shelves'] as List?) ?? const [])
            .map((e) => ShelfUnit.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class AppUser {
  final String id;
  String username;
  String displayName;
  String role; // admin | user
  bool active;
  String passwordHash;
  String salt;

  AppUser({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    required this.active,
    required this.passwordHash,
    required this.salt,
  });

  bool get isAdmin => role == 'admin';

  Map<String, dynamic> toRow() => {
        'id': id,
        'username': username,
        'display_name': displayName,
        'role': role,
        'active': active ? 1 : 0,
        'password_hash': passwordHash,
        'salt': salt,
      };

  factory AppUser.fromRow(Map<String, dynamic> r) => AppUser(
        id: _s(r['id']),
        username: _s(r['username']),
        displayName: _s(r['display_name']),
        role: _s(r['role']),
        active: _b(r['active']),
        passwordHash: _s(r['password_hash']),
        salt: _s(r['salt']),
      );
}

/// حساب دریافت/پرداخت وجه: صندوق یا کارت بانکی
class MoneyAccount {
  final String id;
  String title;
  String kind; // cash | bank
  bool active;

  MoneyAccount({required this.id, required this.title, required this.kind, this.active = true});

  String get kindLabel => kind == 'cash' ? 'صندوق' : 'بانک / کارت';

  Map<String, dynamic> toRow() => {'id': id, 'title': title, 'kind': kind, 'active': active ? 1 : 0};
  factory MoneyAccount.fromRow(Map<String, dynamic> r) =>
      MoneyAccount(id: _s(r['id']), title: _s(r['title']), kind: _s(r['kind']), active: _b(r['active']));
}

class ModelCategory {
  final String id;
  String name;
  int sortOrder;
  bool active;

  ModelCategory({required this.id, required this.name, this.sortOrder = 0, this.active = true});

  Map<String, dynamic> toRow() => {'id': id, 'name': name, 'sort_order': sortOrder, 'active': active ? 1 : 0};
  factory ModelCategory.fromRow(Map<String, dynamic> r) => ModelCategory(
      id: _s(r['id']), name: _s(r['name']), sortOrder: _i(r['sort_order']), active: _b(r['active']));
}

/// مدل لباس با قیمت عادی و فوری
class GarmentModel {
  final String id;
  String categoryId;
  String code;
  String name;
  int normalPrice;
  int urgentPrice;
  bool hasScarf; // امکان روسری
  bool hasJantak; // امکان جان‌تک
  bool active;

  GarmentModel({
    required this.id,
    required this.categoryId,
    required this.code,
    required this.name,
    this.normalPrice = 0,
    this.urgentPrice = 0,
    this.hasScarf = false,
    this.hasJantak = false,
    this.active = true,
  });

  Map<String, dynamic> toRow() => {
        'id': id,
        'category_id': categoryId,
        'code': code,
        'name': name,
        'normal_price': normalPrice,
        'urgent_price': urgentPrice,
        'has_scarf': hasScarf ? 1 : 0,
        'has_jantak': hasJantak ? 1 : 0,
        'active': active ? 1 : 0,
      };

  factory GarmentModel.fromRow(Map<String, dynamic> r) => GarmentModel(
        id: _s(r['id']),
        categoryId: _s(r['category_id']),
        code: _s(r['code']),
        name: _s(r['name']),
        normalPrice: _i(r['normal_price']),
        urgentPrice: _i(r['urgent_price']),
        hasScarf: _b(r['has_scarf']),
        hasJantak: _b(r['has_jantak']),
        active: _b(r['active']),
      );
}

/// نوع چاپ (کامپیوتری، دستی، ...) با مبلغ اضافه
class PrintType {
  final String id;
  String name;
  int extraPrice;
  bool active;

  PrintType({required this.id, required this.name, this.extraPrice = 0, this.active = true});

  Map<String, dynamic> toRow() => {'id': id, 'name': name, 'extra_price': extraPrice, 'active': active ? 1 : 0};
  factory PrintType.fromRow(Map<String, dynamic> r) =>
      PrintType(id: _s(r['id']), name: _s(r['name']), extraPrice: _i(r['extra_price']), active: _b(r['active']));
}

class Worker {
  final String id;
  String name;
  String phone;
  int sharePercent;
  bool active;

  Worker({required this.id, required this.name, this.phone = '', this.sharePercent = 0, this.active = true});

  Map<String, dynamic> toRow() =>
      {'id': id, 'name': name, 'phone': phone, 'share_percent': sharePercent, 'active': active ? 1 : 0};
  factory Worker.fromRow(Map<String, dynamic> r) => Worker(
      id: _s(r['id']),
      name: _s(r['name']),
      phone: _s(r['phone']),
      sharePercent: _i(r['share_percent']),
      active: _b(r['active']));
}

class Customer {
  String name;
  String phone;
  Customer({this.name = '', this.phone = ''});

  Map<String, dynamic> toJson() => {'name': name, 'phone': phone};
  factory Customer.fromJson(Map<String, dynamic> j) => Customer(name: _s(j['name']), phone: _s(j['phone']));
}

/// وضعیت لباس
class GarmentStatus {
  static const registered = 'registered'; // ثبت‌شده / در حال تولید
  static const ready = 'ready'; // آماده، داخل قفسه
  static const delivered = 'delivered'; // تحویل‌شده
  static const returned = 'returned'; // برگشتی

  static String label(String s) {
    switch (s) {
      case ready:
        return 'آماده تحویل';
      case delivered:
        return 'تحویل‌شده';
      case returned:
        return 'برگشتی';
      default:
        return 'در حال کار';
    }
  }
}

class Garment {
  String id;
  String code; // شمارهٔ لباس: شماره‌فاکتور-ردیف
  String categoryName;
  String modelId;
  String modelCode;
  String modelName;
  String printTypeId;
  String printTypeName;
  bool urgent;
  int copies;
  String mainCode; // کد طرح/تپه
  bool scarf;
  bool jantak;
  bool cutting;
  int unitPrice; // قیمت مدل (عادی یا فوری)
  int printExtra;
  int optionsPrice; // روسری + جان‌تک + برش
  int extraFee;
  String note;
  String status;
  String shelfCode;
  String workerId;
  String deliveredAt;

  /// اولین زمانی که لباس آمادهٔ تحویل شد (قرار گرفتن در قفسه)
  String readyAt;

  Garment({
    required this.id,
    this.code = '',
    this.categoryName = '',
    this.modelId = '',
    this.modelCode = '',
    this.modelName = '',
    this.printTypeId = '',
    this.printTypeName = '',
    this.urgent = false,
    this.copies = 1,
    this.mainCode = '',
    this.scarf = false,
    this.jantak = false,
    this.cutting = false,
    this.unitPrice = 0,
    this.printExtra = 0,
    this.optionsPrice = 0,
    this.extraFee = 0,
    this.note = '',
    this.status = GarmentStatus.registered,
    this.shelfCode = '',
    this.workerId = '',
    this.deliveredAt = '',
    this.readyAt = '',
  });

  int get total => (unitPrice + printExtra + optionsPrice) * (copies < 1 ? 1 : copies) + extraFee;

  Garment copy() => Garment.fromJson(toJson());

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'categoryName': categoryName,
        'modelId': modelId,
        'modelCode': modelCode,
        'modelName': modelName,
        'printTypeId': printTypeId,
        'printTypeName': printTypeName,
        'urgent': urgent,
        'copies': copies,
        'mainCode': mainCode,
        'scarf': scarf,
        'jantak': jantak,
        'cutting': cutting,
        'unitPrice': unitPrice,
        'printExtra': printExtra,
        'optionsPrice': optionsPrice,
        'extraFee': extraFee,
        'note': note,
        'status': status,
        'shelfCode': shelfCode,
        'workerId': workerId,
        'deliveredAt': deliveredAt,
        'readyAt': readyAt,
      };

  factory Garment.fromJson(Map<String, dynamic> j) => Garment(
        id: _s(j['id']),
        code: _s(j['code']),
        categoryName: _s(j['categoryName']),
        modelId: _s(j['modelId']),
        modelCode: _s(j['modelCode']),
        modelName: _s(j['modelName']),
        printTypeId: _s(j['printTypeId']),
        printTypeName: _s(j['printTypeName']),
        urgent: _b(j['urgent']),
        copies: _i(j['copies'] ?? 1),
        mainCode: _s(j['mainCode']),
        scarf: _b(j['scarf']),
        jantak: _b(j['jantak']),
        cutting: _b(j['cutting']),
        unitPrice: _i(j['unitPrice']),
        printExtra: _i(j['printExtra']),
        optionsPrice: _i(j['optionsPrice']),
        extraFee: _i(j['extraFee']),
        note: _s(j['note']),
        status: _s(j['status']).isEmpty ? GarmentStatus.registered : _s(j['status']),
        shelfCode: _s(j['shelfCode']),
        workerId: _s(j['workerId']),
        deliveredAt: _s(j['deliveredAt']),
        readyAt: _s(j['readyAt']),
      );
}

/// رسید دریافت یا بازپرداخت وجه
class Receipt {
  final String id;
  String kind; // invoice | refund | small_work
  String refNo; // شماره فاکتور یا خرده‌کاری
  String accountId;
  String accountTitle;
  int amount; // بازپرداخت با مقدار منفی ذخیره می‌شود
  String note;
  String createdAt;
  String userName;

  Receipt({
    required this.id,
    required this.kind,
    required this.refNo,
    required this.accountId,
    required this.accountTitle,
    required this.amount,
    this.note = '',
    required this.createdAt,
    this.userName = '',
  });

  String get kindLabel {
    switch (kind) {
      case 'refund':
        return 'بازپرداخت به مشتری';
      case 'small_work':
        return 'خرده‌کاری';
      default:
        return 'فاکتور';
    }
  }

  Map<String, dynamic> toRow() => {
        'id': id,
        'kind': kind,
        'ref_no': refNo,
        'account_id': accountId,
        'account_title': accountTitle,
        'amount': amount,
        'note': note,
        'created_at': createdAt,
        'user_name': userName,
      };

  factory Receipt.fromRow(Map<String, dynamic> r) => Receipt(
        id: _s(r['id']),
        kind: _s(r['kind']),
        refNo: _s(r['ref_no']),
        accountId: _s(r['account_id']),
        accountTitle: _s(r['account_title']),
        amount: _i(r['amount']),
        note: _s(r['note']),
        createdAt: _s(r['created_at']),
        userName: _s(r['user_name']),
      );
}

class InvoiceStatus {
  static const draft = 'draft'; // موقت
  static const finalized = 'final'; // دائم
  static const returned = 'returned'; // برگشت‌خورده

  static String label(String s) {
    switch (s) {
      case finalized:
        return 'دائم';
      case returned:
        return 'برگشت‌خورده';
      default:
        return 'موقت';
    }
  }
}

class Invoice {
  String id;
  String invoiceNo;
  String status;
  Customer customer;
  List<Garment> garments;
  int discount;
  int paidAmount; // جمع دریافتی منهای بازپرداخت‌ها
  int refundedAmount;
  String note;
  String deliveryDate;
  String registeredBy;
  String returnReason;
  String createdAt;
  String updatedAt;
  String finalizedAt;

  Invoice({
    required this.id,
    this.invoiceNo = '',
    this.status = InvoiceStatus.draft,
    Customer? customer,
    List<Garment>? garments,
    this.discount = 0,
    this.paidAmount = 0,
    this.refundedAmount = 0,
    this.note = '',
    this.deliveryDate = '',
    this.registeredBy = '',
    this.returnReason = '',
    this.createdAt = '',
    this.updatedAt = '',
    this.finalizedAt = '',
  })  : customer = customer ?? Customer(),
        garments = garments ?? [];

  int get subtotal => garments.fold(0, (a, g) => a + (g.status == GarmentStatus.returned ? 0 : g.total));
  int get payable => (subtotal - discount).clamp(0, 1 << 52).toInt();
  int get remaining => payable - paidAmount;
  bool get isDraft => status == InvoiceStatus.draft;

  String get paymentLabel {
    if (paidAmount <= 0) return 'پرداخت‌نشده';
    if (remaining <= 0) return 'تسویه';
    return 'بخشی پرداخت شده';
  }

  Invoice copy() => Invoice.fromJson(toJson());

  Map<String, dynamic> toJson() => {
        'id': id,
        'invoiceNo': invoiceNo,
        'status': status,
        'customer': customer.toJson(),
        'garments': garments.map((g) => g.toJson()).toList(),
        'discount': discount,
        'paidAmount': paidAmount,
        'refundedAmount': refundedAmount,
        'note': note,
        'deliveryDate': deliveryDate,
        'registeredBy': registeredBy,
        'returnReason': returnReason,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'finalizedAt': finalizedAt,
      };

  factory Invoice.fromJson(Map<String, dynamic> j) => Invoice(
        id: _s(j['id']),
        invoiceNo: _s(j['invoiceNo']),
        status: _s(j['status']).isEmpty ? InvoiceStatus.draft : _s(j['status']),
        customer: Customer.fromJson(Map<String, dynamic>.from((j['customer'] as Map?) ?? const {})),
        garments: ((j['garments'] as List?) ?? const [])
            .map((e) => Garment.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        discount: _i(j['discount']),
        paidAmount: _i(j['paidAmount']),
        refundedAmount: _i(j['refundedAmount']),
        note: _s(j['note']),
        deliveryDate: _s(j['deliveryDate']),
        registeredBy: _s(j['registeredBy']),
        returnReason: _s(j['returnReason']),
        createdAt: _s(j['createdAt']),
        updatedAt: _s(j['updatedAt']),
        finalizedAt: _s(j['finalizedAt']),
      );

  String get searchText => searchKey('$invoiceNo ${customer.name} ${customer.phone} '
      '${garments.map((g) => '${g.code} ${g.mainCode}').join(' ')}');
}

/// فاکتور خرده‌کاری
class SmallWork {
  String id;
  String no;
  String customerName;
  String phone;
  String description;
  int amount;
  int paidAmount;
  String workerId;
  String workerName;
  int workerShare;
  String createdAt;
  String userName;

  SmallWork({
    required this.id,
    required this.no,
    this.customerName = '',
    this.phone = '',
    this.description = '',
    this.amount = 0,
    this.paidAmount = 0,
    this.workerId = '',
    this.workerName = '',
    this.workerShare = 0,
    required this.createdAt,
    this.userName = '',
  });

  int get remaining => amount - paidAmount;

  Map<String, dynamic> toRow() => {
        'id': id,
        'no': no,
        'customer_name': customerName,
        'phone': phone,
        'description': description,
        'amount': amount,
        'paid_amount': paidAmount,
        'worker_id': workerId,
        'worker_name': workerName,
        'worker_share': workerShare,
        'created_at': createdAt,
        'user_name': userName,
      };

  factory SmallWork.fromRow(Map<String, dynamic> r) => SmallWork(
        id: _s(r['id']),
        no: _s(r['no']),
        customerName: _s(r['customer_name']),
        phone: _s(r['phone']),
        description: _s(r['description']),
        amount: _i(r['amount']),
        paidAmount: _i(r['paid_amount']),
        workerId: _s(r['worker_id']),
        workerName: _s(r['worker_name']),
        workerShare: _i(r['worker_share']),
        createdAt: _s(r['created_at']),
        userName: _s(r['user_name']),
      );
}

class ShelfSlot {
  final String code;
  final String garmentCode;
  final String storedAt;
  ShelfSlot(this.code, this.garmentCode, this.storedAt);
}
