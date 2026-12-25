import 'package:fpdart/fpdart.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../orders/domain/entities/sale_order.dart';
import '../../../settings/domain/repositories/printer_repository.dart';
import '../../../shop/domain/entities/shop.dart';

class PrintReceiptParams {
  final Shop shop;
  final SaleOrder order;

  const PrintReceiptParams({
    required this.shop,
    required this.order,
  });
}

class PrintReceiptUseCase implements UseCase<void, PrintReceiptParams> {
  final PrinterRepository repository;

  PrintReceiptUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(PrintReceiptParams params) {
    return repository.printOrderReceipt(
      shop: params.shop,
      order: params.order,
    );
  }
}
