import 'package:hive_flutter/hive_flutter.dart';
import '../../features/orders/data/models/order_item_model.dart';
import '../../features/orders/data/models/sale_order_model.dart';
import '../../features/product/data/models/product_model.dart';
import '../../features/shop/data/models/shop_model.dart';
import '../../features/staff/data/models/staff_user_model.dart';

class HiveDatabase {
  static const String productBoxName = 'products';
  static const String shopBoxName = 'shop';
  static const String settingsBoxName = 'settings';
  static const String orderBoxName = 'orders';
  static const String staffBoxName = 'staff_users';

  static Future<void> init() async {
    await Hive.initFlutter();

    // Register Adapters idempotently
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(ProductModelAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(ShopModelAdapter());
    }
    if (!Hive.isAdapterRegistered(2)) {
      Hive.registerAdapter(OrderItemModelAdapter());
    }
    if (!Hive.isAdapterRegistered(3)) {
      Hive.registerAdapter(SaleOrderModelAdapter());
    }
    if (!Hive.isAdapterRegistered(4)) {
      Hive.registerAdapter(StaffUserModelAdapter());
    }

    // Open Boxes
    await Hive.openBox<ProductModel>(productBoxName);
    await Hive.openBox<ShopModel>(shopBoxName);
    await Hive.openBox<SaleOrderModel>(orderBoxName);
    await Hive.openBox<StaffUserModel>(staffBoxName);
    await Hive.openBox(settingsBoxName); // Generic box for simple key-value
  }

  static Box<ProductModel> get productBox =>
      Hive.box<ProductModel>(productBoxName);
  static Box<ShopModel> get shopBox => Hive.box<ShopModel>(shopBoxName);
  static Box<SaleOrderModel> get orderBox =>
      Hive.box<SaleOrderModel>(orderBoxName);
  static Box<StaffUserModel> get staffBox =>
      Hive.box<StaffUserModel>(staffBoxName);
  static Box get settingsBox => Hive.box(settingsBoxName);
}
