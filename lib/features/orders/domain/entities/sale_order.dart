import 'package:equatable/equatable.dart';
import 'order_item.dart';

enum PaymentMethod { cash, upi, card }

extension PaymentMethodX on PaymentMethod {
  String get label => switch (this) {
        PaymentMethod.cash => 'Cash',
        PaymentMethod.upi => 'UPI / QR',
        PaymentMethod.card => 'Card',
      };

  static PaymentMethod fromName(String? value) {
    return PaymentMethod.values.firstWhere(
      (method) => method.name == value,
      orElse: () => PaymentMethod.cash,
    );
  }
}

class SaleOrder extends Equatable {
  final String id;
  final String invoiceNumber;
  final DateTime createdAt;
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

  const SaleOrder({
    required this.id,
    required this.invoiceNumber,
    required this.createdAt,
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
  });

  int get totalItemCount =>
      items.fold<int>(0, (sum, item) => sum + item.quantity);

  SaleOrder copyWith({
    String? id,
    String? invoiceNumber,
    DateTime? createdAt,
    List<OrderItem>? items,
    double? subtotal,
    double? discountAmount,
    double? taxRatePercent,
    double? taxAmount,
    double? grandTotal,
    PaymentMethod? paymentMethod,
    double? amountTendered,
    double? changeDue,
    String? currencySymbol,
    String? cashierName,
  }) {
    return SaleOrder(
      id: id ?? this.id,
      invoiceNumber: invoiceNumber ?? this.invoiceNumber,
      createdAt: createdAt ?? this.createdAt,
      items: items ?? this.items,
      subtotal: subtotal ?? this.subtotal,
      discountAmount: discountAmount ?? this.discountAmount,
      taxRatePercent: taxRatePercent ?? this.taxRatePercent,
      taxAmount: taxAmount ?? this.taxAmount,
      grandTotal: grandTotal ?? this.grandTotal,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      amountTendered: amountTendered ?? this.amountTendered,
      changeDue: changeDue ?? this.changeDue,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      cashierName: cashierName ?? this.cashierName,
    );
  }

  @override
  List<Object?> get props => [
        id,
        invoiceNumber,
        createdAt,
        items,
        subtotal,
        discountAmount,
        taxRatePercent,
        taxAmount,
        grandTotal,
        paymentMethod,
        amountTendered,
        changeDue,
        currencySymbol,
        cashierName,
      ];
}
