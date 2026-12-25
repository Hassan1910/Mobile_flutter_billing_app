import 'package:billing_app/core/error/failure.dart';
import 'package:billing_app/features/orders/domain/entities/order_item.dart';
import 'package:billing_app/features/orders/domain/entities/sale_order.dart';
import 'package:billing_app/features/orders/domain/repositories/order_repository.dart';
import 'package:billing_app/features/orders/domain/usecases/order_usecases.dart';
import 'package:billing_app/features/orders/presentation/bloc/order_bloc.dart';
import 'package:billing_app/features/product/domain/entities/product.dart';
import 'package:billing_app/features/product/domain/repositories/product_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';

class _InMemoryProductRepository implements ProductRepository {
  final Map<String, Product> items = {};

  _InMemoryProductRepository(List<Product> initial) {
    for (final p in initial) {
      items[p.id] = p;
    }
  }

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
      if (p == null) continue;
      final remaining = p.stock - entry.value;
      items[entry.key] = p.copyWith(stock: remaining < 0 ? 0 : remaining);
    }
    return const Right(null);
  }

  @override
  Future<Either<Failure, void>> deleteProduct(String id) async {
    items.remove(id);
    return const Right(null);
  }

  @override
  Future<Either<Failure, Product>> getProductByBarcode(String barcode) async =>
      const Left(CacheFailure('Not found'));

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

class _InMemoryOrderRepository implements OrderRepository {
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

void main() {
  test('CreateSaleOrderUseCase increments invoice numbers and clamps stock at 0',
      () async {
    final productRepo = _InMemoryProductRepository([
      const Product(id: 'p1', name: 'Rice', barcode: '111', price: 100, stock: 2),
      const Product(id: 'p2', name: 'Oil', barcode: '222', price: 200, stock: 5),
    ]);
    final orderRepo = _InMemoryOrderRepository();
    final useCase = CreateSaleOrderUseCase(
      orderRepository: orderRepo,
      productRepository: productRepo,
    );

    final first = await useCase(CreateSaleOrderParams(
      items: const [
        OrderItem(
          productId: 'p1',
          productName: 'Rice',
          barcode: '111',
          unitPrice: 100,
          quantity: 5,
        ),
      ],
      subtotal: 500,
      grandTotal: 500,
      createdAt: DateTime(2026, 12, 24, 9, 0),
    ));

    final second = await useCase(CreateSaleOrderParams(
      items: const [
        OrderItem(
          productId: 'p2',
          productName: 'Oil',
          barcode: '222',
          unitPrice: 200,
          quantity: 2,
        ),
      ],
      subtotal: 400,
      grandTotal: 400,
      createdAt: DateTime(2026, 12, 24, 10, 0),
    ));

    expect(first.isRight(), isTrue);
    expect(second.isRight(), isTrue);
    expect(first.getOrElse((_) => throw StateError('')).invoiceNumber, 'INV-0001');
    expect(second.getOrElse((_) => throw StateError('')).invoiceNumber, 'INV-0002');
    expect(productRepo.items['p1']!.stock, 0); // clamped from 2 - 5
    expect(productRepo.items['p2']!.stock, 3);
  });

  test('OrderState analytics compute today revenue, totals, breakdown, and top sellers',
      () {
    final today = DateTime(2026, 12, 24, 12, 0);
    final yesterday = DateTime(2026, 12, 23, 18, 0);

    final state = OrderState(
      status: OrderStatus.loaded,
      orders: [
        SaleOrder(
          id: '1',
          invoiceNumber: 'INV-0001',
          createdAt: today,
          items: const [
            OrderItem(
              productId: 'a',
              productName: 'Milk',
              barcode: '1',
              unitPrice: 50,
              quantity: 3,
            ),
            OrderItem(
              productId: 'b',
              productName: 'Bread',
              barcode: '2',
              unitPrice: 60,
              quantity: 1,
            ),
          ],
          subtotal: 210,
          grandTotal: 210,
          paymentMethod: PaymentMethod.cash,
        ),
        SaleOrder(
          id: '2',
          invoiceNumber: 'INV-0002',
          createdAt: today,
          items: const [
            OrderItem(
              productId: 'a',
              productName: 'Milk',
              barcode: '1',
              unitPrice: 50,
              quantity: 2,
            ),
          ],
          subtotal: 100,
          grandTotal: 100,
          paymentMethod: PaymentMethod.upi,
        ),
        SaleOrder(
          id: '3',
          invoiceNumber: 'INV-0003',
          createdAt: yesterday,
          items: const [
            OrderItem(
              productId: 'c',
              productName: 'Eggs',
              barcode: '3',
              unitPrice: 150,
              quantity: 1,
            ),
          ],
          subtotal: 150,
          grandTotal: 150,
          paymentMethod: PaymentMethod.card,
        ),
      ],
    );

    expect(state.ordersForToday(today).length, 2);
    expect(state.todayRevenue(today), 310.0);
    expect(state.totalRevenue, 460.0);
    expect(state.averageOrderValue, closeTo(153.333, 0.01));
    expect(state.paymentBreakdown[PaymentMethod.cash], 210.0);
    expect(state.paymentBreakdown[PaymentMethod.upi], 100.0);
    expect(state.paymentBreakdown[PaymentMethod.card], 150.0);
    expect(state.topSellingItems.first.key, 'Milk');
    expect(state.topSellingItems.first.value, 5);
  });
}
