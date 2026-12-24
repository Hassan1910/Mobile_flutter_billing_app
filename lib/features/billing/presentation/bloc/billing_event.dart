part of 'billing_bloc.dart';

abstract class BillingEvent extends Equatable {
  const BillingEvent();
  @override
  List<Object?> get props => [];
}

class ScanBarcodeEvent extends BillingEvent {
  final String barcode;
  const ScanBarcodeEvent(this.barcode);
  @override
  List<Object?> get props => [barcode];
}

class AddProductToCartEvent extends BillingEvent {
  final Product product;
  const AddProductToCartEvent(this.product);
  @override
  List<Object?> get props => [product];
}

class RemoveProductFromCartEvent extends BillingEvent {
  final String productId;
  const RemoveProductFromCartEvent(this.productId);
  @override
  List<Object?> get props => [productId];
}

class UpdateQuantityEvent extends BillingEvent {
  final String productId;
  final int quantity;
  const UpdateQuantityEvent(this.productId, this.quantity);
  @override
  List<Object?> get props => [productId, quantity];
}

class ClearCartEvent extends BillingEvent {
  const ClearCartEvent();
}

class SetDiscountEvent extends BillingEvent {
  final double value;
  final bool isPercentage;

  const SetDiscountEvent({
    required this.value,
    required this.isPercentage,
  });

  @override
  List<Object?> get props => [value, isPercentage];
}

class SetPaymentMethodEvent extends BillingEvent {
  final PaymentMethod method;
  const SetPaymentMethodEvent(this.method);

  @override
  List<Object?> get props => [method];
}

class SetAmountTenderedEvent extends BillingEvent {
  final double amount;
  const SetAmountTenderedEvent(this.amount);

  @override
  List<Object?> get props => [amount];
}

class ParkCurrentCartEvent extends BillingEvent {
  final String? label;
  const ParkCurrentCartEvent({this.label});

  @override
  List<Object?> get props => [label];
}

class RestoreParkedCartEvent extends BillingEvent {
  final String id;
  const RestoreParkedCartEvent(this.id);

  @override
  List<Object?> get props => [id];
}

class DeleteParkedCartEvent extends BillingEvent {
  final String id;
  const DeleteParkedCartEvent(this.id);

  @override
  List<Object?> get props => [id];
}

class CompleteSaleEvent extends BillingEvent {
  final Shop shop;
  final bool shouldPrint;
  final String cashierName;

  const CompleteSaleEvent({
    required this.shop,
    this.shouldPrint = false,
    this.cashierName = '',
  });

  @override
  List<Object?> get props => [shop, shouldPrint, cashierName];
}

class PrintOrderEvent extends BillingEvent {
  final Shop shop;
  final SaleOrder order;

  const PrintOrderEvent({
    required this.shop,
    required this.order,
  });

  @override
  List<Object?> get props => [shop, order];
}

class DismissCompletedOrderEvent extends BillingEvent {
  const DismissCompletedOrderEvent();
}
