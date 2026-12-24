import 'package:fpdart/fpdart.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../product/domain/repositories/product_repository.dart';
import '../entities/order_item.dart';
import '../entities/sale_order.dart';
import '../repositories/order_repository.dart';

class GetOrdersUseCase implements UseCase<List<SaleOrder>, NoParams> {
  final OrderRepository repository;

  GetOrdersUseCase(this.repository);

  @override
  Future<Either<Failure, List<SaleOrder>>> call(NoParams params) {
    return repository.getOrders();
  }
}

class CreateSaleOrderParams {
  final List<OrderItem> items;
  final double subtotal;
  final double discountAmount;
  final double taxRatePercent;
  final double taxAmount;
  final double grandTotal;
  final PaymentMethod paymentMethod;
  final double amountTendered;
  final double changeDue;
  final String currencySymbol;
  final String cashierName;
  final DateTime? createdAt;

  const CreateSaleOrderParams({
    required this.items,
    required this.subtotal,
    this.discountAmount = 0.0,
    this.taxRatePercent = 0.0,
    this.taxAmount = 0.0,
    required this.grandTotal,
    this.paymentMethod = PaymentMethod.cash,
    this.amountTendered = 0.0,
    this.changeDue = 0.0,
    this.currencySymbol = '₹',
    this.cashierName = '',
    this.createdAt,
  });
}

class CreateSaleOrderUseCase
    implements UseCase<SaleOrder, CreateSaleOrderParams> {
  final OrderRepository orderRepository;
  final ProductRepository productRepository;
  final Uuid _uuid;

  CreateSaleOrderUseCase({
    required this.orderRepository,
    required this.productRepository,
    Uuid? uuid,
  }) : _uuid = uuid ?? const Uuid();

  @override
  Future<Either<Failure, SaleOrder>> call(CreateSaleOrderParams params) async {
    final invoiceResult = await orderRepository.nextInvoiceNumber();
    return invoiceResult.fold(
      Left.new,
      (invoiceNumber) async {
        final order = SaleOrder(
          id: _uuid.v4(),
          invoiceNumber: invoiceNumber,
          createdAt: params.createdAt ?? DateTime.now(),
          items: params.items,
          subtotal: params.subtotal,
          discountAmount: params.discountAmount,
          taxRatePercent: params.taxRatePercent,
          taxAmount: params.taxAmount,
          grandTotal: params.grandTotal,
          paymentMethod: params.paymentMethod,
          amountTendered: params.amountTendered,
          changeDue: params.changeDue,
          currencySymbol: params.currencySymbol,
          cashierName: params.cashierName,
        );

        final saveResult = await orderRepository.saveOrder(order);
        return saveResult.fold(
          Left.new,
          (_) async {
            final quantitiesByProduct = <String, int>{};
            for (final item in params.items) {
              quantitiesByProduct[item.productId] =
                  (quantitiesByProduct[item.productId] ?? 0) + item.quantity;
            }
            if (quantitiesByProduct.isNotEmpty) {
              await productRepository.decrementStock(quantitiesByProduct);
            }
            return Right(order);
          },
        );
      },
    );
  }
}
