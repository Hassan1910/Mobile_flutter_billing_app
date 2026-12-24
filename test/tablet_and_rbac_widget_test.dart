import 'package:billing_app/core/error/failure.dart';
import 'package:billing_app/core/services/digital_receipt_service.dart';
import 'package:billing_app/core/theme/app_theme.dart';
import 'package:billing_app/core/theme/theme_cubit.dart';
import 'package:billing_app/core/utils/pin_hasher.dart';
import 'package:billing_app/features/billing/domain/usecases/print_receipt_usecase.dart';
import 'package:billing_app/features/billing/presentation/bloc/billing_bloc.dart';
import 'package:billing_app/features/billing/presentation/pages/home_page.dart';
import 'package:billing_app/features/orders/domain/entities/sale_order.dart';
import 'package:billing_app/features/orders/domain/repositories/order_repository.dart';
import 'package:billing_app/features/orders/domain/usecases/order_usecases.dart';
import 'package:billing_app/features/orders/presentation/bloc/order_bloc.dart';
import 'package:billing_app/features/product/domain/entities/product.dart';
import 'package:billing_app/features/product/domain/repositories/product_repository.dart';
import 'package:billing_app/features/product/domain/usecases/product_usecases.dart';
import 'package:billing_app/features/product/presentation/bloc/product_bloc.dart';
import 'package:billing_app/features/product/presentation/pages/product_list_page.dart';
import 'package:billing_app/features/settings/domain/repositories/printer_repository.dart';
import 'package:billing_app/features/shop/domain/entities/shop.dart';
import 'package:billing_app/features/shop/domain/repositories/shop_repository.dart';
import 'package:billing_app/features/shop/domain/usecases/shop_usecases.dart';
import 'package:billing_app/features/shop/presentation/bloc/shop_bloc.dart';
import 'package:billing_app/features/staff/domain/entities/staff_user.dart';
import 'package:billing_app/features/staff/domain/repositories/staff_repository.dart';
import 'package:billing_app/features/staff/presentation/bloc/staff_bloc.dart';
import 'package:billing_app/features/staff/presentation/widgets/pin_lock_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

class _FakeProductRepo implements ProductRepository {
  final Map<String, Product> items = {
    'p1': const Product(
      id: 'p1',
      name: 'Maize Flour 2kg',
      barcode: '2001',
      price: 180.0,
      stock: 15,
      category: 'Groceries',
    ),
    'p2': const Product(
      id: 'p2',
      name: 'Milk 500ml',
      barcode: '2002',
      price: 65.0,
      stock: 4,
      category: 'Beverages',
      lowStockThreshold: 5,
    ),
  };

  @override
  Future<Either<Failure, void>> addProduct(Product product) async {
    items[product.id] = product;
    return const Right(null);
  }

  @override
  Future<Either<Failure, void>> decrementStock(
      Map<String, int> quantitiesByProductId) async {
    for (final entry in quantitiesByProductId.entries) {
      final p = items[entry.key];
      if (p != null) {
        final next = p.stock - entry.value;
        items[entry.key] = p.copyWith(stock: next < 0 ? 0 : next);
      }
    }
    return const Right(null);
  }

  @override
  Future<Either<Failure, void>> deleteProduct(String id) async {
    items.remove(id);
    return const Right(null);
  }

  @override
  Future<Either<Failure, Product>> getProductByBarcode(String barcode) async {
    final p = items.values.where((i) => i.barcode == barcode).firstOrNull;
    if (p == null) return const Left(CacheFailure('Not found'));
    return Right(p);
  }

  @override
  Future<Either<Failure, Product>> getProductById(String id) async {
    final p = items[id];
    if (p == null) return const Left(CacheFailure('Not found'));
    return Right(p);
  }

  @override
  Future<Either<Failure, List<Product>>> getProducts() async =>
      Right(items.values.toList());

  @override
  Future<Either<Failure, void>> updateProduct(Product product) async {
    items[product.id] = product;
    return const Right(null);
  }
}

class _FakeShopRepo implements ShopRepository {
  @override
  Future<Either<Failure, Shop>> getShop() async => const Right(
        Shop(name: 'Kenya Corner POS', currencySymbol: 'KSh', taxRatePercent: 0),
      );

  @override
  Future<Either<Failure, void>> updateShop(Shop shop) async =>
      const Right(null);
}

class _FakeOrderRepo implements OrderRepository {
  final List<SaleOrder> orders = [];
  int _seq = 0;

  @override
  Future<Either<Failure, List<SaleOrder>>> getOrders() async =>
      Right(List<SaleOrder>.from(orders));

  @override
  Future<Either<Failure, String>> nextInvoiceNumber() async {
    _seq += 1;
    return Right('INV-${_seq.toString().padLeft(4, '0')}');
  }

  @override
  Future<Either<Failure, void>> saveOrder(SaleOrder order) async {
    orders.add(order);
    return const Right(null);
  }
}

class _FakePrinterRepo implements PrinterRepository {
  @override
  bool get isConnected => false;
  @override
  Future<void> clearPrinterData() async {}
  @override
  Future<bool> connect(String macAddress) async => false;
  @override
  Future<bool> disconnect() async => true;
  @override
  String? getSavedPrinterMac() => null;
  @override
  String? getSavedPrinterName() => null;
  @override
  Future<Either<Failure, void>> printOrderReceipt({
    required Shop shop,
    required SaleOrder order,
  }) async =>
      const Right(null);
  @override
  Future<void> savePrinterData(String mac, String name) async {}
  @override
  Future<List<BluetoothInfo>> scanDevices() async => [];
  @override
  Future<void> testPrint(String shopName) async {}
}

class _FakeStaffRepo implements StaffRepository {
  final List<StaffUser> users;
  String? activeId;
  bool requirePin;

  _FakeStaffRepo({
    required this.users,
    this.activeId,
    this.requirePin = false,
  });

  @override
  Future<Either<Failure, StaffUser>> authenticate({
    required String userId,
    required String pin,
  }) async {
    final user = users.where((u) => u.id == userId).firstOrNull;
    if (user == null || !PinHasher.verify(pin, user.pinHash)) {
      return const Left(CacheFailure('Incorrect PIN.'));
    }
    activeId = user.id;
    return Right(user);
  }

  @override
  Future<Either<Failure, StaffUser>> createStaffUser({
    required String name,
    required StaffRole role,
    required String pin,
  }) async =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, void>> deleteStaffUser(String id) async =>
      const Right(null);

  @override
  String? getActiveStaffId() => activeId;

  @override
  bool getRequirePinOnLaunch() => requirePin;

  @override
  Future<Either<Failure, List<StaffUser>>> getStaffUsers() async =>
      Right(List<StaffUser>.from(users));

  @override
  Future<void> setActiveStaffId(String? id) async => activeId = id;

  @override
  Future<void> setRequirePinOnLaunch(bool value) async => requirePin = value;

  @override
  Future<Either<Failure, StaffUser>> updateStaffUser({
    required StaffUser user,
    String? newPin,
  }) async =>
      Right(user);

  @override
  Future<Either<Failure, StaffUser>> verifyAnyAdminPin(String pin) async =>
      const Left(CacheFailure('Invalid'));
}

class _NoopDigitalReceiptService implements DigitalReceiptService {
  @override
  Future<void> exportProductsCsv(List<Product> products) async {}
  @override
  Future<void> exportSalesCsv(List<SaleOrder> orders) async {}
  @override
  Future<void> sharePdfReceipt(
      {required Shop shop, required SaleOrder order}) async {}
  @override
  Future<void> shareTextReceipt(
      {required Shop shop, required SaleOrder order}) async {}
  @override
  Future<bool> shareViaWhatsApp({
    required Shop shop,
    required SaleOrder order,
    String? customerPhone,
  }) async =>
      true;
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final adminUser = StaffUser(
    id: 'u-admin',
    name: 'Owner',
    role: StaffRole.admin,
    pinHash: PinHasher.hash('1234'),
    createdAt: DateTime(2026, 12, 24),
  );
  final cashierUser = StaffUser(
    id: 'u-cashier',
    name: 'Amina',
    role: StaffRole.cashier,
    pinHash: PinHasher.hash('5678'),
    createdAt: DateTime(2026, 12, 24),
  );

  testWidgets('HomePage renders two-pane tablet counter mode and completes Quick Cash sale with cashier attribution',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final productRepo = _FakeProductRepo();
    final orderRepo = _FakeOrderRepo();
    final staffRepo = _FakeStaffRepo(
      users: [adminUser, cashierUser],
      activeId: cashierUser.id,
    );

    final themeCubit = ThemeCubit();
    final productBloc = ProductBloc(
      getProductsUseCase: GetProductsUseCase(productRepo),
      addProductUseCase: AddProductUseCase(productRepo),
      updateProductUseCase: UpdateProductUseCase(productRepo),
      deleteProductUseCase: DeleteProductUseCase(productRepo),
    )..add(LoadProducts());
    final shopBloc = ShopBloc(
      getShopUseCase: GetShopUseCase(_FakeShopRepo()),
      updateShopUseCase: UpdateShopUseCase(_FakeShopRepo()),
    )..add(LoadShopEvent());
    final orderBloc = OrderBloc(
      getOrdersUseCase: GetOrdersUseCase(orderRepo),
    )..add(const LoadOrdersEvent());
    final staffBloc = StaffBloc(repository: staffRepo)
      ..add(const InitStaffEvent());
    final billingBloc = BillingBloc(
      getProductByBarcodeUseCase: GetProductByBarcodeUseCase(productRepo),
      createSaleOrderUseCase: CreateSaleOrderUseCase(
        orderRepository: orderRepo,
        productRepository: productRepo,
      ),
      printReceiptUseCase: PrintReceiptUseCase(_FakePrinterRepo()),
    );

    addTearDown(themeCubit.close);
    addTearDown(productBloc.close);
    addTearDown(shopBloc.close);
    addTearDown(orderBloc.close);
    addTearDown(staffBloc.close);
    addTearDown(billingBloc.close);

    await tester.pumpWidget(
      RepositoryProvider<DigitalReceiptService>(
        create: (_) => _NoopDigitalReceiptService(),
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: themeCubit),
            BlocProvider.value(value: productBloc),
            BlocProvider.value(value: shopBloc),
            BlocProvider.value(value: orderBloc),
            BlocProvider.value(value: staffBloc),
            BlocProvider.value(value: billingBloc),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const HomePage(enableLiveCamera: false),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Current Order'), findsOneWidget);
    expect(find.text('Maize Flour 2kg'), findsOneWidget);
    expect(find.text('Amina • Cashier'), findsOneWidget);

    await tester.tap(find.text('Maize Flour 2kg'));
    await tester.pumpAndSettle();
    expect(billingBloc.state.cartItems.length, 1);

    await tester.tap(find.text('Quick Cash'));
    await tester.pumpAndSettle();

    expect(find.text('Sale Completed'), findsOneWidget);
    expect(find.text('Cashier: Amina'), findsOneWidget);
    expect(orderRepo.orders.single.cashierName, 'Amina');

    await tester.tap(find.text('Done / New Sale'));
    await tester.pumpAndSettle();
    expect(billingBloc.state.cartItems, isEmpty);
  });

  testWidgets('PinLockGate unlocks when valid PIN 1234 is entered',
      (WidgetTester tester) async {
    final staffBloc = StaffBloc(
      repository: _FakeStaffRepo(
        users: [adminUser],
        activeId: adminUser.id,
        requirePin: true,
      ),
    )..add(const InitStaffEvent());
    addTearDown(staffBloc.close);

    await tester.pumpWidget(
      BlocProvider.value(
        value: staffBloc,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const PinLockGate(
            child: Scaffold(body: Center(child: Text('POS Ready'))),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Terminal Locked'), findsOneWidget);
    expect(find.text('POS Ready'), findsNothing);

    await tester.tap(find.text('1'));
    await tester.tap(find.text('2'));
    await tester.tap(find.text('3'));
    await tester.tap(find.text('4'));
    await tester.pump();
    await tester.ensureVisible(find.text('Unlock'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();

    expect(find.text('POS Ready'), findsOneWidget);
  });

  testWidgets('ProductListPage hides Admin actions for Cashier and shows them for Admin',
      (WidgetTester tester) async {
    final productRepo = _FakeProductRepo();
    final productBloc = ProductBloc(
      getProductsUseCase: GetProductsUseCase(productRepo),
      addProductUseCase: AddProductUseCase(productRepo),
      updateProductUseCase: UpdateProductUseCase(productRepo),
      deleteProductUseCase: DeleteProductUseCase(productRepo),
    )..add(LoadProducts());
    final shopBloc = ShopBloc(
      getShopUseCase: GetShopUseCase(_FakeShopRepo()),
      updateShopUseCase: UpdateShopUseCase(_FakeShopRepo()),
    )..add(LoadShopEvent());
    final cashierStaffBloc = StaffBloc(
      repository: _FakeStaffRepo(users: [cashierUser], activeId: cashierUser.id),
    )..add(const InitStaffEvent());

    addTearDown(productBloc.close);
    addTearDown(shopBloc.close);
    addTearDown(cashierStaffBloc.close);

    await tester.pumpWidget(
      RepositoryProvider<DigitalReceiptService>(
        create: (_) => _NoopDigitalReceiptService(),
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: productBloc),
            BlocProvider.value(value: shopBloc),
            BlocProvider.value(value: cashierStaffBloc),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const ProductListPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cashier view-only catalog'), findsOneWidget);
    expect(find.byTooltip('Import CSV'), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.byTooltip('Export CSV'), findsOneWidget);

    final adminStaffBloc = StaffBloc(
      repository: _FakeStaffRepo(users: [adminUser], activeId: adminUser.id),
    )..add(const InitStaffEvent());
    addTearDown(adminStaffBloc.close);

    await tester.pumpWidget(
      RepositoryProvider<DigitalReceiptService>(
        create: (_) => _NoopDigitalReceiptService(),
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: productBloc),
            BlocProvider.value(value: shopBloc),
            BlocProvider.value(value: adminStaffBloc),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const ProductListPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cashier view-only catalog'), findsNothing);
    expect(find.byTooltip('Import CSV'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  testWidgets('ThemeCubit toggles MaterialApp brightness between light and dark',
      (WidgetTester tester) async {
    final themeCubit = ThemeCubit();
    addTearDown(themeCubit.close);

    await tester.pumpWidget(
      BlocProvider.value(
        value: themeCubit,
        child: BlocBuilder<ThemeCubit, ThemeMode>(
          builder: (context, mode) {
            return MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: mode,
              home: Builder(
                builder: (context) => Scaffold(
                  body: Text('Brightness: ${Theme.of(context).brightness.name}'),
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Brightness: light'), findsOneWidget);

    await themeCubit.toggleLightDark();
    await tester.pumpAndSettle();
    expect(find.text('Brightness: dark'), findsOneWidget);
  });
}
