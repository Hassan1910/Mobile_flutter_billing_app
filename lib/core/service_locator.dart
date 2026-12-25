import 'package:get_it/get_it.dart';
import '../features/billing/domain/usecases/print_receipt_usecase.dart';
import '../features/billing/presentation/bloc/billing_bloc.dart';
import '../features/orders/data/repositories/order_repository_impl.dart';
import '../features/orders/domain/repositories/order_repository.dart';
import '../features/orders/domain/usecases/order_usecases.dart';
import '../features/orders/presentation/bloc/order_bloc.dart';
import '../features/product/data/repositories/product_repository_impl.dart';
import '../features/product/domain/repositories/product_repository.dart';
import '../features/product/domain/usecases/product_usecases.dart';
import '../features/product/presentation/bloc/product_bloc.dart';
import '../features/settings/data/repositories/printer_repository_impl.dart';
import '../features/settings/domain/repositories/printer_repository.dart';
import '../features/settings/presentation/bloc/printer_bloc.dart';
import '../features/shop/data/repositories/shop_repository_impl.dart';
import '../features/shop/domain/repositories/shop_repository.dart';
import '../features/shop/domain/usecases/shop_usecases.dart';
import '../features/shop/presentation/bloc/shop_bloc.dart';
import '../features/staff/data/repositories/staff_repository_impl.dart';
import '../features/staff/domain/repositories/staff_repository.dart';
import '../features/staff/presentation/bloc/staff_bloc.dart';
import 'services/digital_receipt_service.dart';
import 'theme/theme_cubit.dart';

final sl = GetIt.instance;

Future<void> init() async {
  // Core - Theme & Digital Receipts
  sl.registerFactory(() => ThemeCubit());
  sl.registerLazySingleton<DigitalReceiptService>(
    () => DigitalReceiptServiceImpl(),
  );

  // Features - Staff / Roles
  sl.registerFactory(
    () => StaffBloc(
      repository: sl(),
    ),
  );

  // Features - Product
  sl.registerFactory(
    () => ProductBloc(
      getProductsUseCase: sl(),
      addProductUseCase: sl(),
      updateProductUseCase: sl(),
      deleteProductUseCase: sl(),
    ),
  );

  // Features - Shop
  sl.registerFactory(
    () => ShopBloc(
      getShopUseCase: sl(),
      updateShopUseCase: sl(),
    ),
  );

  // Features - Orders
  sl.registerFactory(
    () => OrderBloc(
      getOrdersUseCase: sl(),
    ),
  );

  // Features - Billing
  sl.registerFactory(
    () => BillingBloc(
      getProductByBarcodeUseCase: sl(),
      createSaleOrderUseCase: sl(),
      printReceiptUseCase: sl(),
    ),
  );

  // Features - Settings / Printer
  sl.registerFactory(
    () => PrinterBloc(
      repository: sl(),
    ),
  );

  // Use cases - Product
  sl.registerLazySingleton(() => GetProductsUseCase(sl()));
  sl.registerLazySingleton(() => AddProductUseCase(sl()));
  sl.registerLazySingleton(() => UpdateProductUseCase(sl()));
  sl.registerLazySingleton(() => DeleteProductUseCase(sl()));
  sl.registerLazySingleton(() => GetProductByBarcodeUseCase(sl()));
  sl.registerLazySingleton(() => DecrementStockUseCase(sl()));

  // Use cases - Shop
  sl.registerLazySingleton(() => GetShopUseCase(sl()));
  sl.registerLazySingleton(() => UpdateShopUseCase(sl()));

  // Use cases - Orders
  sl.registerLazySingleton(() => GetOrdersUseCase(sl()));
  sl.registerLazySingleton(
    () => CreateSaleOrderUseCase(
      orderRepository: sl(),
      productRepository: sl(),
    ),
  );

  // Use cases - Billing
  sl.registerLazySingleton(() => PrintReceiptUseCase(sl()));

  // Repositories
  sl.registerLazySingleton<ProductRepository>(
    () => ProductRepositoryImpl(),
  );
  sl.registerLazySingleton<ShopRepository>(
    () => ShopRepositoryImpl(),
  );
  sl.registerLazySingleton<OrderRepository>(
    () => OrderRepositoryImpl(),
  );
  sl.registerLazySingleton<PrinterRepository>(
    () => PrinterRepositoryImpl(),
  );
  sl.registerLazySingleton<StaffRepository>(
    () => StaffRepositoryImpl(),
  );
}
