import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:uuid/uuid.dart';
import '../../../orders/domain/entities/order_item.dart';
import '../../../orders/domain/entities/sale_order.dart';
import '../../../orders/domain/usecases/order_usecases.dart';
import '../../../product/domain/entities/product.dart';
import '../../../product/domain/usecases/product_usecases.dart';
import '../../../shop/domain/entities/shop.dart';
import '../../domain/entities/cart_item.dart';
import '../../domain/entities/parked_cart.dart';
import '../../domain/usecases/print_receipt_usecase.dart';

part 'billing_event.dart';
part 'billing_state.dart';

class BillingBloc extends Bloc<BillingEvent, BillingState> {
  final GetProductByBarcodeUseCase getProductByBarcodeUseCase;
  final CreateSaleOrderUseCase createSaleOrderUseCase;
  final PrintReceiptUseCase printReceiptUseCase;
  final Uuid _uuid;

  BillingBloc({
    required this.getProductByBarcodeUseCase,
    required this.createSaleOrderUseCase,
    required this.printReceiptUseCase,
    Uuid? uuid,
  })  : _uuid = uuid ?? const Uuid(),
        super(const BillingState()) {
    on<ScanBarcodeEvent>(_onScanBarcode);
    on<AddProductToCartEvent>(_onAddProductToCart);
    on<RemoveProductFromCartEvent>(_onRemoveProductFromCart);
    on<UpdateQuantityEvent>(_onUpdateQuantity);
    on<ClearCartEvent>(_onClearCart);
    on<SetDiscountEvent>(_onSetDiscount);
    on<SetPaymentMethodEvent>(_onSetPaymentMethod);
    on<SetAmountTenderedEvent>(_onSetAmountTendered);
    on<ParkCurrentCartEvent>(_onParkCurrentCart);
    on<RestoreParkedCartEvent>(_onRestoreParkedCart);
    on<DeleteParkedCartEvent>(_onDeleteParkedCart);
    on<CompleteSaleEvent>(_onCompleteSale);
    on<PrintOrderEvent>(_onPrintOrder);
    on<DismissCompletedOrderEvent>(_onDismissCompletedOrder);
  }

  Future<void> _onScanBarcode(
      ScanBarcodeEvent event, Emitter<BillingState> emit) async {
    final result = await getProductByBarcodeUseCase(event.barcode);
    result.fold(
      (failure) {
        emit(state.copyWith(error: 'Product not found: ${event.barcode}'));
        emit(state.copyWith(clearError: true));
      },
      (product) {
        add(AddProductToCartEvent(product));
      },
    );
  }

  void _onAddProductToCart(
      AddProductToCartEvent event, Emitter<BillingState> emit) {
    final cleanState = state.copyWith(clearError: true);

    final existingIndex = cleanState.cartItems
        .indexWhere((item) => item.product.id == event.product.id);
    if (existingIndex >= 0) {
      final existingItem = cleanState.cartItems[existingIndex];
      final updatedItems = List<CartItem>.from(cleanState.cartItems);
      updatedItems[existingIndex] =
          existingItem.copyWith(quantity: existingItem.quantity + 1);
      emit(cleanState.copyWith(cartItems: updatedItems, clearError: true));
    } else {
      final newItem = CartItem(product: event.product);
      emit(cleanState.copyWith(
        cartItems: [...cleanState.cartItems, newItem],
        clearError: true,
      ));
    }
  }

  void _onRemoveProductFromCart(
      RemoveProductFromCartEvent event, Emitter<BillingState> emit) {
    final updatedList = state.cartItems
        .where((item) => item.product.id != event.productId)
        .toList();
    emit(state.copyWith(cartItems: updatedList));
  }

  void _onUpdateQuantity(
      UpdateQuantityEvent event, Emitter<BillingState> emit) {
    if (event.quantity <= 0) {
      add(RemoveProductFromCartEvent(event.productId));
      return;
    }

    final index = state.cartItems
        .indexWhere((item) => item.product.id == event.productId);
    if (index >= 0) {
      final items = List<CartItem>.from(state.cartItems);
      items[index] = items[index].copyWith(quantity: event.quantity);
      emit(state.copyWith(cartItems: items));
    }
  }

  void _onClearCart(ClearCartEvent event, Emitter<BillingState> emit) {
    emit(state.copyWith(
      cartItems: const [],
      discountValue: 0.0,
      isPercentageDiscount: false,
      paymentMethod: PaymentMethod.cash,
      amountTendered: 0.0,
      printSuccess: false,
      clearError: true,
    ));
  }

  void _onSetDiscount(SetDiscountEvent event, Emitter<BillingState> emit) {
    final safeValue = event.value < 0 ? 0.0 : event.value;
    emit(state.copyWith(
      discountValue: safeValue,
      isPercentageDiscount: event.isPercentage,
    ));
  }

  void _onSetPaymentMethod(
      SetPaymentMethodEvent event, Emitter<BillingState> emit) {
    emit(state.copyWith(paymentMethod: event.method));
  }

  void _onSetAmountTendered(
      SetAmountTenderedEvent event, Emitter<BillingState> emit) {
    final safeAmount = event.amount < 0 ? 0.0 : event.amount;
    emit(state.copyWith(amountTendered: safeAmount));
  }

  void _onParkCurrentCart(
      ParkCurrentCartEvent event, Emitter<BillingState> emit) {
    if (state.cartItems.isEmpty) return;

    final nextNumber = state.parkedCarts.length + 1;
    final label = (event.label != null && event.label!.trim().isNotEmpty)
        ? event.label!.trim()
        : 'Held Order #$nextNumber';

    final parked = ParkedCart(
      id: _uuid.v4(),
      label: label,
      parkedAt: DateTime.now(),
      items: List<CartItem>.from(state.cartItems),
      discountValue: state.discountValue,
      isPercentageDiscount: state.isPercentageDiscount,
    );

    emit(state.copyWith(
      parkedCarts: [...state.parkedCarts, parked],
      cartItems: const [],
      discountValue: 0.0,
      isPercentageDiscount: false,
      paymentMethod: PaymentMethod.cash,
      amountTendered: 0.0,
      clearError: true,
    ));
  }

  void _onRestoreParkedCart(
      RestoreParkedCartEvent event, Emitter<BillingState> emit) {
    final targetIndex =
        state.parkedCarts.indexWhere((cart) => cart.id == event.id);
    if (targetIndex < 0) return;

    final target = state.parkedCarts[targetIndex];
    final remaining = state.parkedCarts
        .where((cart) => cart.id != event.id)
        .toList();

    if (state.cartItems.isNotEmpty) {
      final swapped = ParkedCart(
        id: _uuid.v4(),
        label: 'Held Order #${remaining.length + 1}',
        parkedAt: DateTime.now(),
        items: List<CartItem>.from(state.cartItems),
        discountValue: state.discountValue,
        isPercentageDiscount: state.isPercentageDiscount,
      );
      remaining.add(swapped);
    }

    emit(state.copyWith(
      parkedCarts: remaining,
      cartItems: List<CartItem>.from(target.items),
      discountValue: target.discountValue,
      isPercentageDiscount: target.isPercentageDiscount,
      paymentMethod: PaymentMethod.cash,
      amountTendered: 0.0,
      clearError: true,
    ));
  }

  void _onDeleteParkedCart(
      DeleteParkedCartEvent event, Emitter<BillingState> emit) {
    final remaining = state.parkedCarts
        .where((cart) => cart.id != event.id)
        .toList();
    emit(state.copyWith(parkedCarts: remaining));
  }

  Future<void> _onCompleteSale(
      CompleteSaleEvent event, Emitter<BillingState> emit) async {
    if (state.cartItems.isEmpty) {
      emit(state.copyWith(error: 'Cart is empty'));
      emit(state.copyWith(clearError: true));
      return;
    }

    final shop = event.shop;
    final taxRate = shop.taxRatePercent;
    final subtotal = state.subtotal;
    final discountAmount = state.discountAmount;
    final taxAmount = state.taxAmountFor(taxRate);
    final grandTotal = state.grandTotalFor(taxRate);
    final amountTendered = state.paymentMethod == PaymentMethod.cash
        ? (state.amountTendered > 0 ? state.amountTendered : grandTotal)
        : grandTotal;
    final changeDue = state.paymentMethod == PaymentMethod.cash &&
            amountTendered > grandTotal
        ? amountTendered - grandTotal
        : 0.0;

    final orderItems = state.cartItems
        .map((item) => OrderItem(
              productId: item.product.id,
              productName: item.product.name,
              barcode: item.product.barcode,
              unitPrice: item.product.price,
              quantity: item.quantity,
            ))
        .toList();

    emit(state.copyWith(
      isSubmitting: true,
      printSuccess: false,
      clearError: true,
    ));

    final createResult = await createSaleOrderUseCase(
      CreateSaleOrderParams(
        items: orderItems,
        subtotal: subtotal,
        discountAmount: discountAmount,
        taxRatePercent: taxRate,
        taxAmount: taxAmount,
        grandTotal: grandTotal,
        paymentMethod: state.paymentMethod,
        amountTendered: amountTendered,
        changeDue: changeDue,
        currencySymbol: shop.currencySymbol,
        cashierName: event.cashierName,
      ),
    );

    await createResult.fold(
      (failure) async {
        emit(state.copyWith(isSubmitting: false, error: failure.message));
        emit(state.copyWith(clearError: true));
      },
      (order) async {
        emit(state.copyWith(
          isSubmitting: false,
          cartItems: const [],
          discountValue: 0.0,
          isPercentageDiscount: false,
          paymentMethod: PaymentMethod.cash,
          amountTendered: 0.0,
          lastCompletedOrder: order,
          clearError: true,
        ));

        if (event.shouldPrint) {
          emit(state.copyWith(isPrinting: true, printSuccess: false));
          final printResult = await printReceiptUseCase(
            PrintReceiptParams(shop: shop, order: order),
          );
          printResult.fold(
            (failure) {
              emit(state.copyWith(
                isPrinting: false,
                printSuccess: false,
                error: failure.message,
              ));
              emit(state.copyWith(clearError: true));
            },
            (_) {
              emit(state.copyWith(
                isPrinting: false,
                printSuccess: true,
                clearError: true,
              ));
            },
          );
        }
      },
    );
  }

  Future<void> _onPrintOrder(
      PrintOrderEvent event, Emitter<BillingState> emit) async {
    emit(state.copyWith(
      isPrinting: true,
      printSuccess: false,
      clearError: true,
    ));

    final result = await printReceiptUseCase(
      PrintReceiptParams(shop: event.shop, order: event.order),
    );

    result.fold(
      (failure) {
        emit(state.copyWith(
          isPrinting: false,
          printSuccess: false,
          error: failure.message,
        ));
        emit(state.copyWith(clearError: true));
      },
      (_) {
        emit(state.copyWith(
          isPrinting: false,
          printSuccess: true,
          clearError: true,
        ));
      },
    );
  }

  void _onDismissCompletedOrder(
      DismissCompletedOrderEvent event, Emitter<BillingState> emit) {
    emit(state.copyWith(
      clearLastCompletedOrder: true,
      printSuccess: false,
      clearError: true,
    ));
  }
}
