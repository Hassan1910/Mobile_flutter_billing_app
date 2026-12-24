import 'package:hive/hive.dart';
import '../../domain/entities/sale_order.dart';
import 'order_item_model.dart';

part 'sale_order_model.g.dart';

@HiveType(typeId: 3)
class SaleOrderModel {
  @HiveField(0)
  final String id;
  @HiveField(1)
  final String invoiceNumber;
  @HiveField(2)
  final DateTime createdAt;
  @HiveField(3)
  final List<OrderItemModel> items;
  @HiveField(4)
  final double subtotal;
  @HiveField(5)
  final double discountAmount;
  @HiveField(6)
  final double taxRatePercent;
  @HiveField(7)
  final double taxAmount;
  @HiveField(8)
  final double grandTotal;
  @HiveField(9)
  final String paymentMethodName;
  @HiveField(10)
  final double amountTendered;
  @HiveField(11)
  final double changeDue;
  @HiveField(12, defaultValue: '₹')
  final String currencySymbol;
  @HiveField(13, defaultValue: '')
  final String cashierName;

  const SaleOrderModel({
    required this.id,
    required this.invoiceNumber,
    required this.createdAt,
    required this.items,
    required this.subtotal,
    required this.discountAmount,
    required this.taxRatePercent,
    required this.taxAmount,
    required this.grandTotal,
    required this.paymentMethodName,
    required this.amountTendered,
    required this.changeDue,
    this.currencySymbol = '₹',
    this.cashierName = '',
  });

  factory SaleOrderModel.fromEntity(SaleOrder order) {
    return SaleOrderModel(
      id: order.id,
      invoiceNumber: order.invoiceNumber,
      createdAt: order.createdAt,
      items: order.items.map(OrderItemModel.fromEntity).toList(),
      subtotal: order.subtotal,
      discountAmount: order.discountAmount,
      taxRatePercent: order.taxRatePercent,
      taxAmount: order.taxAmount,
      grandTotal: order.grandTotal,
      paymentMethodName: order.paymentMethod.name,
      amountTendered: order.amountTendered,
      changeDue: order.changeDue,
      currencySymbol: order.currencySymbol,
      cashierName: order.cashierName,
    );
  }

  SaleOrder toEntity() {
    return SaleOrder(
      id: id,
      invoiceNumber: invoiceNumber,
      createdAt: createdAt,
      items: items.map((item) => item.toEntity()).toList(),
      subtotal: subtotal,
      discountAmount: discountAmount,
      taxRatePercent: taxRatePercent,
      taxAmount: taxAmount,
      grandTotal: grandTotal,
      paymentMethod: PaymentMethodX.fromName(paymentMethodName),
      amountTendered: amountTendered,
      changeDue: changeDue,
      currencySymbol: currencySymbol,
      cashierName: cashierName,
    );
  }
}
