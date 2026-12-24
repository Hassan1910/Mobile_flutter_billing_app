import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'config/routes/app_routes.dart';
import 'core/data/hive_database.dart';
import 'core/service_locator.dart' as di;
import 'core/services/digital_receipt_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_cubit.dart';
import 'features/billing/presentation/bloc/billing_bloc.dart';
import 'features/orders/presentation/bloc/order_bloc.dart';
import 'features/product/presentation/bloc/product_bloc.dart';
import 'features/settings/presentation/bloc/printer_bloc.dart';
import 'features/settings/presentation/bloc/printer_event.dart';
import 'features/shop/presentation/bloc/shop_bloc.dart';
import 'features/staff/presentation/bloc/staff_bloc.dart';
import 'features/staff/presentation/widgets/pin_lock_gate.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await HiveDatabase.init();
  await di.init();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider<DigitalReceiptService>.value(
      value: di.sl<DigitalReceiptService>(),
      child: MultiBlocProvider(
        providers: [
          BlocProvider<ThemeCubit>(
            create: (context) => di.sl<ThemeCubit>()..loadTheme(),
          ),
          BlocProvider<StaffBloc>(
            create: (context) => di.sl<StaffBloc>()..add(const InitStaffEvent()),
          ),
          BlocProvider<ProductBloc>(
            create: (context) => di.sl<ProductBloc>()..add(LoadProducts()),
          ),
          BlocProvider<ShopBloc>(
            create: (context) => di.sl<ShopBloc>()..add(LoadShopEvent()),
          ),
          BlocProvider<OrderBloc>(
            create: (context) =>
                di.sl<OrderBloc>()..add(const LoadOrdersEvent()),
          ),
          BlocProvider<BillingBloc>(
            create: (context) => di.sl<BillingBloc>(),
          ),
          BlocProvider<PrinterBloc>(
            create: (context) => di.sl<PrinterBloc>()..add(InitPrinterEvent()),
          ),
        ],
        child: BlocBuilder<ThemeCubit, ThemeMode>(
          builder: (context, themeMode) {
            return MaterialApp.router(
              title: 'Billing App',
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: themeMode,
              routerConfig: router,
              debugShowCheckedModeBanner: false,
              builder: (context, child) => PinLockGate(
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
        ),
      ),
    );
  }
}
