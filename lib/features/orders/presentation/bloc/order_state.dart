part of 'order_bloc.dart';

enum OrderStatus { initial, loading, loaded, error }

class OrderState extends Equatable {
  final OrderStatus status;
  final List<SaleOrder> orders;
  final String? errorMessage;

  const OrderState({
    this.status = OrderStatus.initial,
    this.orders = const [],
    this.errorMessage,
  });

  List<SaleOrder> ordersForToday(DateTime now) {
    return orders.where((order) {
      final d = order.createdAt;
      return d.year == now.year && d.month == now.month && d.day == now.day;
    }).toList();
  }

  double todayRevenue(DateTime now) {
    return ordersForToday(now)
        .fold<double>(0.0, (sum, order) => sum + order.grandTotal);
  }

  double get totalRevenue =>
      orders.fold<double>(0.0, (sum, order) => sum + order.grandTotal);

  double get averageOrderValue =>
      orders.isEmpty ? 0.0 : totalRevenue / orders.length;

  Map<PaymentMethod, double> get paymentBreakdown {
    final map = <PaymentMethod, double>{
      PaymentMethod.cash: 0.0,
      PaymentMethod.upi: 0.0,
      PaymentMethod.card: 0.0,
    };
    for (final order in orders) {
      map[order.paymentMethod] =
          (map[order.paymentMethod] ?? 0.0) + order.grandTotal;
    }
    return map;
  }

  List<MapEntry<String, int>> get topSellingItems {
    final counts = <String, int>{};
    for (final order in orders) {
      for (final item in order.items) {
        counts[item.productName] =
            (counts[item.productName] ?? 0) + item.quantity;
      }
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(5).toList();
  }

  OrderState copyWith({
    OrderStatus? status,
    List<SaleOrder>? orders,
    String? errorMessage,
    bool clearError = false,
  }) {
    return OrderState(
      status: status ?? this.status,
      orders: orders ?? this.orders,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [status, orders, errorMessage];
}
