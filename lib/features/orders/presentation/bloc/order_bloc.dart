import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/usecase/usecase.dart';
import '../../domain/entities/sale_order.dart';
import '../../domain/usecases/order_usecases.dart';

part 'order_event.dart';
part 'order_state.dart';

class OrderBloc extends Bloc<OrderEvent, OrderState> {
  final GetOrdersUseCase getOrdersUseCase;

  OrderBloc({required this.getOrdersUseCase}) : super(const OrderState()) {
    on<LoadOrdersEvent>(_onLoadOrders);
  }

  Future<void> _onLoadOrders(
      LoadOrdersEvent event, Emitter<OrderState> emit) async {
    emit(state.copyWith(status: OrderStatus.loading, clearError: true));
    final result = await getOrdersUseCase(NoParams());
    result.fold(
      (failure) => emit(state.copyWith(
        status: OrderStatus.error,
        errorMessage: failure.message,
      )),
      (orders) => emit(state.copyWith(
        status: OrderStatus.loaded,
        orders: orders,
        clearError: true,
      )),
    );
  }
}
