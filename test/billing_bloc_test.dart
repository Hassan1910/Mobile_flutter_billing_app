import 'package:billing_app/core/error/failure.dart';
import 'package:billing_app/features/billing/domain/usecases/print_receipt_usecase.dart';
import 'package:billing_app/features/billing/presentation/bloc/billing_bloc.dart';
import 'package:billing_app/features/orders/domain/entities/sale_order.dart';
import 'package:billing_app/features/orders/domain/repositories/order_repository.dart';
import 'package:billing_app/features/orders/domain/usecases/order_usecases.dart';
import 'package:billing_app/features/product/domain/entities/product.dart';
import 'package:billing_app/features/product/domain/repositories/product_repository.dart';
import 'package:billing_app/features/product/domain/usecases/product_usecases.dart';
import 'package:billing_app/features/settings/domain/repositories/printer_repository.dart';
import 'package:billing_app/features/shop/domain/entities/shop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

class _FakeProductRepository implements ProductRepository {
  final Map<String, Product> store = {};

  _FakeProductRepository(List<Product> initial) {
    for (final p in initial) {
      store[p.id] = p;
    }
  }

  @override
  Future<Either<Failure, void>> addProduct(Product product) async {
    store[product.id] = product;
    return const Right(null);
  }

  @override
  Future<Either<Failure, void>> decrementStock(
      Map<String, int> quantitiesByProductId) async {
    for (final entry in quantitiesByProductId.entries) {
      final existing = store[entry.key];
      if (existing != null) {
        final next = existing.stock - entry.value;
        store[entry.key] = existing.copyWith(stock: next < 0 ? 0 : next);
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
    final match = store.values.where((p) => p.barcode == barcode).firstOrNull;
    if (match == null) return const Left(CacheFailure('Product not found'));
    return Right(match);
  }

  @override
  Future<Either<Failure, Product>> getProductById(String id) async {
    final match = store[id];
    if (match == null) return const Left(CacheFailure('Product not found'));
    return Right(match);
  }

  @override
  Future<Either<Failure, List<Product>>> getProducts() async {
    return Right(store.values.toList());
  }

  @override
  Future<Either<Failure, void>> updateProduct(Product product) async {
    store[product.id] = product;
    return const Right(null);
  }
}

class _FakeOrderRepository implements OrderRepository {
  final List<SaleOrder> savedOrders = [];
  int _seq = 0;

  @override
  Future<Either<Failure, List<SaleOrder>>> getOrders() async {
    return Right(List<SaleOrder>.from(savedOrders));
  }

  @override
  Future<Either<Failure, String>> nextInvoiceNumber() async {
    _seq += 1;
    return Right('INV-${_seq.toString().padLeft(4, '0')}');
  }

  @override
  Future<Either<Failure, void>> saveOrder(SaleOrder order) async {
    savedOrders.add(order);
    return const Right(null);
  }
}

class _FakePrinterRepository implements PrinterRepository {
  bool shouldFailPrint = false;
  int printCalls = 0;

  @override
  bool get isConnected => !shouldFailPrint;

  @override
  Future<void> clearPrinterData() async {}

  @override
  Future<bool> connect(String macAddress) async => true;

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
  }) async {
    printCalls += 1;
    if (shouldFailPrint) {
      return const Left(CacheFailure('Printer disconnected'));
    }
    return const Right(null);
  }

  @override
  Future<void> savePrinterData(String mac, String name) async {}

  @override
  Future<List<BluetoothInfo>> scanDevices() async => [];

  @override
  Future<void> testPrint(String shopName) async {}
}

void main() {
  const tea = Product(
    id: 'p1',
    name: 'Tea 250g',
    barcode: '1001',
    price: 100.0,
    stock: 10,
    category: 'Beverages',
  );
  const soap = Product(
    id: 'p2',
    name: 'Soap Bar',
    barcode: '1002',
    price: 50.0,
    stock: 5,
    category: 'Household',
  );
  const shop = Shop(
    name: 'Test Shop',
    currencySymbol: 'KSh',
    taxRatePercent: 10.0,
  );

  late _FakeProductRepository productRepo;
  late _FakeOrderRepository orderRepo;
  late _FakePrinterRepository printerRepo;
  late BillingBloc bloc;

  setUp(() {
    productRepo = _FakeProductRepository([tea, soap]);
    orderRepo = _FakeOrderRepository();
    printerRepo = _FakePrinterRepository();
    bloc = BillingBloc(
      getProductByBarcodeUseCase: GetProductByBarcodeUseCase(productRepo),
      createSaleOrderUseCase: CreateSaleOrderUseCase(
        orderRepository: orderRepo,
        productRepository: productRepo,
      ),
      printReceiptUseCase: PrintReceiptUseCase(printerRepo),
    );
  });

  tearDown(() async {
    await bloc.close();
  });

  test('scans found and unknown barcodes properly', () async {
    bloc.add(const ScanBarcodeEvent('1001'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.cartItems.length, 1);
    expect(bloc.state.cartItems.first.product, tea);

    final errors = <String>[];
    final sub = bloc.stream.listen((state) {
      if (state.error != null) errors.add(state.error!);
    });
    bloc.add(const ScanBarcodeEvent('9999'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(errors, contains('Product not found: 9999'));
    expect(bloc.state.error, isNull);
    await sub.cancel();
  });

  test('updates quantities and removes when quantity drops to zero', () async {
    bloc.add(const AddProductToCartEvent(tea));
    bloc.add(const AddProductToCartEvent(tea));
    bloc.add(const UpdateQuantityEvent('p1', 4));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.cartItems.single.quantity, 4);

    bloc.add(const UpdateQuantityEvent('p1', 0));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.cartItems, isEmpty);
  });

  test('computes flat and percentage discounts, tax, and change due', () async {
    bloc.add(const AddProductToCartEvent(tea));
    bloc.add(const AddProductToCartEvent(soap));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.subtotal, 150.0);

    // Flat discount 50 => taxable 100, tax 10% = 10, grand = 110
    bloc.add(const SetDiscountEvent(value: 50.0, isPercentage: false));
    bloc.add(const SetAmountTenderedEvent(200.0));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.discountAmount, 50.0);
    expect(bloc.state.taxAmountFor(10.0), closeTo(10.0, 0.001));
    expect(bloc.state.grandTotalFor(10.0), closeTo(110.0, 0.001));
    expect(bloc.state.changeDueFor(10.0), closeTo(90.0, 0.001));

    // Percentage discount 20% => discount 30, taxable 120, tax 10% = 12, grand = 132
    bloc.add(const SetDiscountEvent(value: 20.0, isPercentage: true));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.discountAmount, closeTo(30.0, 0.001));
    expect(bloc.state.grandTotalFor(10.0), closeTo(132.0, 0.001));
  });

  test('parks, swaps on restore, and deletes parked carts', () async {
    bloc.add(const AddProductToCartEvent(tea));
    bloc.add(const SetDiscountEvent(value: 10.0, isPercentage: true));
    bloc.add(const ParkCurrentCartEvent(label: 'Customer A'));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(bloc.state.cartItems, isEmpty);
    expect(bloc.state.parkedCarts.length, 1);
    final parkedAId = bloc.state.parkedCarts.first.id;

    // Add item for Customer B, then restore Customer A -> B gets parked
    bloc.add(const AddProductToCartEvent(soap));
    bloc.add(RestoreParkedCartEvent(parkedAId));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(bloc.state.cartItems.single.product.id, 'p1');
    expect(bloc.state.discountValue, 10.0);
    expect(bloc.state.isPercentageDiscount, isTrue);
    expect(bloc.state.parkedCarts.length, 1);
    expect(bloc.state.parkedCarts.first.items.single.product.id, 'p2');

    bloc.add(DeleteParkedCartEvent(bloc.state.parkedCarts.first.id));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.parkedCarts, isEmpty);
  });

  test('CompleteSaleEvent saves order, deducts stock, and keeps sale when print fails',
      () async {
    printerRepo.shouldFailPrint = true;
    final errors = <String>[];
    final sub = bloc.stream.listen((state) {
      if (state.error != null) errors.add(state.error!);
    });

    bloc.add(const AddProductToCartEvent(tea));
    bloc.add(const UpdateQuantityEvent('p1', 3));
    bloc.add(const SetPaymentMethodEvent(PaymentMethod.cash));
    bloc.add(const SetAmountTenderedEvent(400.0));
    bloc.add(const CompleteSaleEvent(shop: shop, shouldPrint: true));
    await Future<void>.delayed(const Duration(milliseconds: 40));

    expect(orderRepo.savedOrders.length, 1);
    final saved = orderRepo.savedOrders.first;
    expect(saved.invoiceNumber, 'INV-0001');
    expect(saved.grandTotal, closeTo(330.0, 0.001));
    expect(saved.changeDue, closeTo(70.0, 0.001));
    expect(productRepo.store['p1']!.stock, 7);
    expect(bloc.state.cartItems, isEmpty);
    expect(bloc.state.lastCompletedOrder, equals(saved));
    expect(printerRepo.printCalls, 1);
    expect(errors, contains('Printer disconnected'));

    await sub.cancel();
  });
}
