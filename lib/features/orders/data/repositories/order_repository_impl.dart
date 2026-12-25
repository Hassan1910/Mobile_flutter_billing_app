import 'package:fpdart/fpdart.dart';
import '../../../../core/data/hive_database.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/sale_order.dart';
import '../../domain/repositories/order_repository.dart';
import '../models/sale_order_model.dart';

class OrderRepositoryImpl implements OrderRepository {
  static const String _lastInvoiceSeqKey = 'last_invoice_seq';

  @override
  Future<Either<Failure, List<SaleOrder>>> getOrders() async {
    try {
      final box = HiveDatabase.orderBox;
      final orders = box.values.map((model) => model.toEntity()).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return Right(orders);
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> saveOrder(SaleOrder order) async {
    try {
      final box = HiveDatabase.orderBox;
      final model = SaleOrderModel.fromEntity(order);
      await box.put(order.id, model);
      return const Right(null);
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, String>> nextInvoiceNumber() async {
    try {
      final settings = HiveDatabase.settingsBox;
      final current = (settings.get(_lastInvoiceSeqKey) as int?) ?? 0;
      final next = current + 1;
      await settings.put(_lastInvoiceSeqKey, next);
      return Right('INV-${next.toString().padLeft(4, '0')}');
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }
}
