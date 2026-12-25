import 'package:billing_app/core/error/failure.dart';
import 'package:billing_app/core/services/digital_receipt_service.dart';
import 'package:billing_app/core/theme/app_theme.dart';
import 'package:billing_app/features/billing/domain/usecases/print_receipt_usecase.dart';
import 'package:billing_app/features/billing/presentation/bloc/billing_bloc.dart';
import 'package:billing_app/features/billing/presentation/pages/checkout_page.dart';
import 'package:billing_app/features/orders/domain/entities/sale_order.dart';
import 'package:billing_app/features/orders/domain/repositories/order_repository.dart';
import 'package:billing_app/features/orders/domain/usecases/order_usecases.dart';
import 'package:billing_app/features/orders/presentation/bloc/order_bloc.dart';
import 'package:billing_app/features/product/domain/entities/product.dart';
import 'package:billing_app/features/product/domain/repositories/product_repository.dart';
import 'package:billing_app/features/product/domain/usecases/product_usecases.dart';
import 'package:billing_app/features/product/presentation/bloc/product_bloc.dart';
import 'package:billing_app/features/settings/domain/repositories/printer_repository.dart';
import 'package:billing_app/features/shop/domain/entities/shop.dart';
import 'package:billing_app/features/shop/domain/repositories/shop_repository.dart';
import 'package:billing_app/features/shop/domain/usecases/shop_usecases.dart';
import 'package:billing_app/features/shop/presentation/bloc/shop_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

class _FakeDigitalReceiptService implements DigitalReceiptService {
  int pdfShareCalls = 0;
  int whatsappCalls = 0;
  String? lastPhone;

  @override
  Future<void> exportProductsCsv(List<Product> products) async {}

  @override
  Future<void> exportSalesCsv(List<SaleOrder> orders) async {}

  @override
  Future<void> sharePdfReceipt({
    required Shop shop,
    required SaleOrder order,
  }) async {
    pdfShareCalls += 1;
  }

  @override
  Future<void> shareTextReceipt({
    required Shop shop,
    required SaleOrder order,
  }) async {}

  @override
  Future<bool> shareViaWhatsApp({
    required Shop shop,
    required SaleOrder order,
    String? customerPhone,
  }) async {
    whatsappCalls += 1;
    lastPhone = customerPhone;
    return true;
  }
}

class _TestProductRepo implements ProductRepository {
  final Map<String, Product> store = {
    'p1': const Product(
      id: 'p1',
      name: 'Basmati Rice',
      barcode: '123',
      price: 100.0,
      stock: 10,
      category: 'Groceries',
    ),
  };

  @override
  Future<Either<Failure, void>> addProduct(Product product) async {
    store[product.id] = product;
    return const Right(null);
  }

  @override
  Future<Either<Failure, void>> decrementStock(
      Map<String, int> quantitiesByProductId) async {
    for (final entry in quantitiesByProductId.entries) {
      final p = store[entry.key];
      if (p != null) {
        final next = p.stock - entry.value;
        store[entry.key] = p.copyWith(stock: next < 0 ? 0 : next);
      }
    }
    return const Right(null);
  }

  @override
  Future<Either<Failure, void>> deleteProduct(String id) async {
    store.remove(id);
    return const Right(null);
  }

  @override
  Future<Either<Failure, Product>> getProductByBarcode(String barcode) async {
    final p = store.values.where((item) => item.barcode == barcode).firstOrNull;
    if (p == null) return const Left(CacheFailure('Not found'));
    return Right(p);
  }

  @override
  Future<Either<Failure, Product>> getProductById(String id) async {
    final p = store[id];
    if (p == null) return const Left(CacheFailure('Not found'));
    return Right(p);
  }

  @override
  Future<Either<Failure, List<Product>>> getProducts() async =>
      Right(store.values.toList());

  @override
  Future<Either<Failure, void>> updateProduct(Product product) async {
    store[product.id] = product;
    return const Right(null);
  }
}

class _TestShopRepo implements ShopRepository {
  final Shop shop = const Shop(
    name: 'Test Mart',
    currencySymbol: 'KSh',
    taxRatePercent: 10.0,
  );

  @override
  Future<Either<Failure, Shop>> getShop() async => Right(shop);

  @override
  Future<Either<Failure, void>> updateShop(Shop shop) async =>
      const Right(null);
}

class _TestOrderRepo implements OrderRepository {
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

class _TestPrinterRepo implements PrinterRepository {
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

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
    'CheckoutPage preserves cart on back, calculates discount/tax/change, completes sale, and triggers PDF/WhatsApp receipt shares',
    (WidgetTester tester) async {
      final productRepo = _TestProductRepo();
      final shopRepo = _TestShopRepo();
      final orderRepo = _TestOrderRepo();
      final printerRepo = _TestPrinterRepo();
      final digitalService = _FakeDigitalReceiptService();

      final productBloc = ProductBloc(
        getProductsUseCase: GetProductsUseCase(productRepo),
        addProductUseCase: AddProductUseCase(productRepo),
        updateProductUseCase: UpdateProductUseCase(productRepo),
        deleteProductUseCase: DeleteProductUseCase(productRepo),
      )..add(LoadProducts());

      final shopBloc = ShopBloc(
        getShopUseCase: GetShopUseCase(shopRepo),
        updateShopUseCase: UpdateShopUseCase(shopRepo),
      )..add(LoadShopEvent());

      final orderBloc = OrderBloc(
        getOrdersUseCase: GetOrdersUseCase(orderRepo),
      )..add(const LoadOrdersEvent());

      final billingBloc = BillingBloc(
        getProductByBarcodeUseCase: GetProductByBarcodeUseCase(productRepo),
        createSaleOrderUseCase: CreateSaleOrderUseCase(
          orderRepository: orderRepo,
          productRepository: productRepo,
        ),
        printReceiptUseCase: PrintReceiptUseCase(printerRepo),
      )..add(AddProductToCartEvent(productRepo.store['p1']!));

      addTearDown(productBloc.close);
      addTearDown(shopBloc.close);
      addTearDown(orderBloc.close);
      addTearDown(billingBloc.close);

      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => context.push('/checkout'),
                  child: const Text('Go Checkout'),
                ),
              ),
            ),
            routes: [
              GoRoute(
                path: 'checkout',
                builder: (context, state) => const CheckoutPage(),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        RepositoryProvider<DigitalReceiptService>.value(
          value: digitalService,
          child: MultiBlocProvider(
            providers: [
              BlocProvider.value(value: productBloc),
              BlocProvider.value(value: shopBloc),
              BlocProvider.value(value: orderBloc),
              BlocProvider.value(value: billingBloc),
            ],
            child: MaterialApp.router(
              theme: AppTheme.lightTheme,
              routerConfig: router,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open CheckoutPage
      await tester.tap(find.text('Go Checkout'));
      await tester.pumpAndSettle();

      // Subtotal 100, Tax 10% = 10, Grand Total = KSh 110.00
      expect(find.text('Tax (10%)'), findsOneWidget);
      expect(find.text('KSh 10.00'), findsOneWidget);
      expect(find.text('KSh 110.00'), findsOneWidget);

      // Pressing back must preserve cart items
      await tester.tap(find.byTooltip('Back to cart'));
      await tester.pumpAndSettle();
      expect(billingBloc.state.cartItems.length, 1);

      // Return to CheckoutPage
      await tester.tap(find.text('Go Checkout'));
      await tester.pumpAndSettle();

      // Enter flat discount 20 => taxable 80, tax 8, grand total 88
      final textFields = find.byType(TextField);
      await tester.enterText(textFields.first, '20');
      await tester.pumpAndSettle();
      expect(find.text('-KSh 20.00'), findsOneWidget);
      expect(find.text('KSh 88.00'), findsOneWidget);

      // Enter cash tendered 100 => change due 12
      await tester.enterText(textFields.at(1), '100');
      await tester.pumpAndSettle();
      expect(find.text('KSh 12.00'), findsOneWidget);

      // Complete sale
      await tester.tap(find.text('Complete Sale'));
      await tester.pumpAndSettle();

      expect(find.text('Sale Completed'), findsOneWidget);
      expect(find.text('INV-0001'), findsOneWidget);
      expect(orderRepo.orders.length, 1);
      expect(productRepo.store['p1']!.stock, 9);

      // Share PDF receipt
      await tester.tap(find.text('Share PDF'));
      await tester.pumpAndSettle();
      expect(digitalService.pdfShareCalls, 1);

      // Send via WhatsApp
      await tester.tap(find.text('WhatsApp'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog).last,
          matching: find.byType(TextField),
        ),
        '254700000000',
      );
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(digitalService.whatsappCalls, 1);
      expect(digitalService.lastPhone, '254700000000');

      // Dismiss and return to home
      await tester.tap(find.text('Done / New Sale'));
      await tester.pumpAndSettle();
      expect(find.text('Go Checkout'), findsOneWidget);
      expect(billingBloc.state.cartItems, isEmpty);
    },
  );
}
