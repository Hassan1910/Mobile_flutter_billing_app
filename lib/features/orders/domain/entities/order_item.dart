import 'package:equatable/equatable.dart';

class OrderItem extends Equatable {
  final String productId;
  final String productName;
  final String barcode;
  final double unitPrice;
  final int quantity;

  const OrderItem({
    required this.productId,
    required this.productName,
    required this.barcode,
    required this.unitPrice,
    required this.quantity,
  });

  double get total => unitPrice * quantity;

  @override
  List<Object?> get props => [
        productId,
        productName,
        barcode,
        unitPrice,
        quantity,
      ];
}
