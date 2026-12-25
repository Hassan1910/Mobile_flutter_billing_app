import 'package:equatable/equatable.dart';
import 'cart_item.dart';

class ParkedCart extends Equatable {
  final String id;
  final String label;
  final DateTime parkedAt;
  final List<CartItem> items;
  final double discountValue;
  final bool isPercentageDiscount;

  const ParkedCart({
    required this.id,
    required this.label,
    required this.parkedAt,
    required this.items,
    this.discountValue = 0.0,
    this.isPercentageDiscount = false,
  });

  int get totalItemCount =>
      items.fold<int>(0, (sum, item) => sum + item.quantity);

  double get subtotal =>
      items.fold<double>(0.0, (sum, item) => sum + item.total);

  @override
  List<Object?> get props => [
        id,
        label,
        parkedAt,
        items,
        discountValue,
        isPercentageDiscount,
      ];
}
