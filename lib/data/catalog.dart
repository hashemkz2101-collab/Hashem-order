import '../models/models.dart';
import 'database.dart';

/// اطلاعات پایهٔ فعال برای ثبت سفارش
class Catalog {
  Catalog({
    required this.categories,
    required this.models,
    required this.printTypes,
    required this.accounts,
    required this.workers,
  });

  final List<ModelCategory> categories;
  final List<GarmentModel> models;
  final List<PrintType> printTypes;
  final List<MoneyAccount> accounts;
  final List<Worker> workers;

  static Future<Catalog> load(LocalDatabase db) async => Catalog(
        categories: await db.categories(onlyActive: true),
        models: await db.models(onlyActive: true),
        printTypes: await db.printTypes(onlyActive: true),
        accounts: await db.accounts(onlyActive: true),
        workers: await db.workers(onlyActive: true),
      );

  List<GarmentModel> modelsOf(String categoryId) => models.where((m) => m.categoryId == categoryId).toList();

  ModelCategory? category(String id) => categories.where((c) => c.id == id).firstOrNull;
  GarmentModel? model(String id) => models.where((m) => m.id == id).firstOrNull;
  PrintType? printType(String id) => printTypes.where((p) => p.id == id).firstOrNull;
}
