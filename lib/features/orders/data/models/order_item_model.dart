import 'package:hive/hive.dart';
import '../../domain/entities/order_item.dart';

part 'order_item_model.g.dart';

@HiveType(typeId: 2)
class OrderItemModel extends OrderItem {
  @override
  @HiveField(0)
  final String productId;
  @override
  @HiveField(1)
  final String productName;
  @override
  @HiveField(2)
  final String barcode;
  @override
  @HiveField(3)
  final double unitPrice;
  @override
  @HiveField(4)
  final int quantity;

  const OrderItemModel({
    required this.productId,
    required this.productName,
    required this.barcode,
    required this.unitPrice,
    required this.quantity,
  }) : super(
          productId: productId,
          productName: productName,
          barcode: barcode,
          unitPrice: unitPrice,
          quantity: quantity,
        );

  factory OrderItemModel.fromEntity(OrderItem item) {
    return OrderItemModel(
      productId: item.productId,
      productName: item.productName,
      barcode: item.barcode,
      unitPrice: item.unitPrice,
      quantity: item.quantity,
    );
  }

  OrderItem toEntity() {
    return OrderItem(
      productId: productId,
      productName: productName,
      barcode: barcode,
      unitPrice: unitPrice,
      quantity: quantity,
    );
  }
}
