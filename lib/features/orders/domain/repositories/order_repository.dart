import 'package:fpdart/fpdart.dart';
import '../../../../core/error/failure.dart';
import '../entities/sale_order.dart';

abstract class OrderRepository {
  Future<Either<Failure, List<SaleOrder>>> getOrders();
  Future<Either<Failure, void>> saveOrder(SaleOrder order);
  Future<Either<Failure, String>> nextInvoiceNumber();
}
