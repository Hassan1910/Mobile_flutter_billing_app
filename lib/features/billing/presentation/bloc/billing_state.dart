part of 'billing_bloc.dart';

class BillingState extends Equatable {
  final List<CartItem> cartItems;
  final List<ParkedCart> parkedCarts;
  final double discountValue;
  final bool isPercentageDiscount;
  final PaymentMethod paymentMethod;
  final double amountTendered;
  final String? error;
  final bool isSubmitting;
  final bool isPrinting;
  final bool printSuccess;
  final SaleOrder? lastCompletedOrder;

  const BillingState({
    this.cartItems = const [],
    this.parkedCarts = const [],
    this.discountValue = 0.0,
    this.isPercentageDiscount = false,
    this.paymentMethod = PaymentMethod.cash,
    this.amountTendered = 0.0,
    this.error,
    this.isSubmitting = false,
    this.isPrinting = false,
    this.printSuccess = false,
    this.lastCompletedOrder,
  });

  int get totalItemCount =>
      cartItems.fold<int>(0, (sum, item) => sum + item.quantity);

  double get subtotal =>
      cartItems.fold<double>(0.0, (sum, item) => sum + item.total);

  double get discountAmount {
    if (discountValue <= 0 || subtotal <= 0) return 0.0;
    final raw = isPercentageDiscount
        ? subtotal * (discountValue.clamp(0.0, 100.0) / 100.0)
        : discountValue;
    return raw.clamp(0.0, subtotal);
  }

  double get taxableAmount => (subtotal - discountAmount).clamp(0.0, subtotal);

  double taxAmountFor(double taxRatePercent) {
    if (taxRatePercent <= 0 || taxableAmount <= 0) return 0.0;
    return taxableAmount * (taxRatePercent / 100.0);
  }

  double grandTotalFor(double taxRatePercent) =>
      taxableAmount + taxAmountFor(taxRatePercent);

  double changeDueFor(double taxRatePercent) {
    final total = grandTotalFor(taxRatePercent);
    if (amountTendered <= total) return 0.0;
    return amountTendered - total;
  }

  BillingState copyWith({
    List<CartItem>? cartItems,
    List<ParkedCart>? parkedCarts,
    double? discountValue,
    bool? isPercentageDiscount,
    PaymentMethod? paymentMethod,
    double? amountTendered,
    String? error,
    bool clearError = false,
    bool? isSubmitting,
    bool? isPrinting,
    bool? printSuccess,
    SaleOrder? lastCompletedOrder,
    bool clearLastCompletedOrder = false,
  }) {
    return BillingState(
      cartItems: cartItems ?? this.cartItems,
      parkedCarts: parkedCarts ?? this.parkedCarts,
      discountValue: discountValue ?? this.discountValue,
      isPercentageDiscount: isPercentageDiscount ?? this.isPercentageDiscount,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      amountTendered: amountTendered ?? this.amountTendered,
      error: clearError ? null : (error ?? this.error),
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isPrinting: isPrinting ?? this.isPrinting,
      printSuccess: printSuccess ?? this.printSuccess,
      lastCompletedOrder: clearLastCompletedOrder
          ? null
          : (lastCompletedOrder ?? this.lastCompletedOrder),
    );
  }

  @override
  List<Object?> get props => [
        cartItems,
        parkedCarts,
        discountValue,
        isPercentageDiscount,
        paymentMethod,
        amountTendered,
        error,
        isSubmitting,
        isPrinting,
        printSuccess,
        lastCompletedOrder,
      ];
}
