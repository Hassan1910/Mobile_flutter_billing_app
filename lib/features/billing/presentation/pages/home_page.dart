import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:vibration/vibration.dart';

import '../../../../core/services/digital_receipt_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/theme_cubit.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../orders/domain/entities/sale_order.dart';
import '../../../orders/presentation/bloc/order_bloc.dart';
import '../../../product/domain/entities/product.dart';
import '../../../product/presentation/bloc/product_bloc.dart';
import '../../../shop/domain/entities/shop.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../../staff/domain/entities/staff_user.dart';
import '../../../staff/presentation/bloc/staff_bloc.dart';
import '../../../staff/presentation/widgets/staff_switcher_sheet.dart';
import '../../domain/entities/cart_item.dart';
import '../bloc/billing_bloc.dart';

class HomePage extends StatefulWidget {
  final bool enableLiveCamera;

  const HomePage({
    super.key,
    this.enableLiveCamera = true,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const String _categoryAll = 'All';

  MobileScannerController? _scannerController;
  bool _isCameraOn = true;
  bool _isTabletScannerExpanded = false;
  bool _isFlashOn = false;
  bool _completionDialogOpen = false;

  String _tabletSearchQuery = '';
  String _tabletSelectedCategory = _categoryAll;
  final TextEditingController _tabletSearchController = TextEditingController();

  // Cooldown mapping to prevent rapid firing of the same barcode
  final Map<String, DateTime> _lastScanTimes = {};

  @override
  void initState() {
    super.initState();
    if (widget.enableLiveCamera) {
      _scannerController = MobileScannerController(
        detectionSpeed: DetectionSpeed.normal,
        returnImage: false,
      );
    }
    _tabletSearchController.addListener(() {
      setState(() {
        _tabletSearchQuery = _tabletSearchController.text.trim().toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _scannerController?.dispose();
    _tabletSearchController.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) async {
    final List<Barcode> barcodes = capture.barcodes;
    final now = DateTime.now();

    for (final barcode in barcodes) {
      if (barcode.rawValue != null) {
        final rawValue = barcode.rawValue!;

        if (_lastScanTimes.containsKey(rawValue)) {
          final lastScan = _lastScanTimes[rawValue]!;
          if (now.difference(lastScan).inSeconds < 2) {
            continue;
          }
        }

        _lastScanTimes[rawValue] = now;

        final hasVibrator = await Vibration.hasVibrator();
        if (hasVibrator == true) {
          Vibration.vibrate();
        }

        if (mounted) {
          context.read<BillingBloc>().add(ScanBarcodeEvent(rawValue));
        }
        break;
      }
    }
  }

  Future<void> _pushWithScannerPause(String route) async {
    _scannerController?.stop();
    await context.push(route);
    if (widget.enableLiveCamera && _isCameraOn && mounted) {
      _scannerController?.start();
    }
  }

  Shop _resolveShop(ShopState shopState) {
    if (shopState is ShopLoaded) return shopState.shop;
    return const Shop(name: 'My Retail Shop');
  }

  Future<void> _sendViaWhatsApp(
    BuildContext context,
    Shop shop,
    SaleOrder order,
  ) async {
    String phone = '';
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Send via WhatsApp'),
        content: TextField(
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Customer phone (optional)',
            hintText: 'e.g. 254700000000',
          ),
          onChanged: (value) => phone = value.trim(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.send, size: 16),
            label: const Text('Send'),
            onPressed: () => Navigator.of(dialogContext).pop(phone),
          ),
        ],
      ),
    );
    if (result == null || !context.mounted) return;

    await resolveDigitalReceiptService(context).shareViaWhatsApp(
      shop: shop,
      order: order,
      customerPhone: result.isEmpty ? null : result,
    );
  }

  Future<void> _showQuickSaleCompletedDialog(
    BuildContext context,
    SaleOrder order,
    Shop shop,
  ) async {
    _completionDialogOpen = true;
    final billingBloc = context.read<BillingBloc>();
    final digitalService = resolveDigitalReceiptService(context);

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return BlocProvider.value(
          value: billingBloc,
          child: AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green, size: 28),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Sale Completed',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Invoice: ${order.invoiceNumber}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                if (order.cashierName.isNotEmpty)
                  Text('Cashier: ${order.cashierName}'),
                const SizedBox(height: 6),
                Text(
                  'Total: ${CurrencyFormatter.format(order.grandTotal, symbol: order.currencySymbol)}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => digitalService.sharePdfReceipt(
                        shop: shop,
                        order: order,
                      ),
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      label: const Text('Share PDF'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          _sendViaWhatsApp(dialogContext, shop, order),
                      icon: const Icon(Icons.chat_outlined, size: 18),
                      label: const Text('WhatsApp'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => billingBloc.add(
                        PrintOrderEvent(shop: shop, order: order),
                      ),
                      icon: const Icon(Icons.print, size: 18),
                      label: const Text('Print'),
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              ElevatedButton(
                onPressed: () {
                  billingBloc.add(const DismissCompletedOrderEvent());
                  Navigator.of(dialogContext).pop();
                },
                child: const Text('Done / New Sale'),
              ),
            ],
          ),
        );
      },
    );
    _completionDialogOpen = false;
  }

  @override
  Widget build(BuildContext context) {
    final shopState = context.watch<ShopBloc>().state;
    final shop = _resolveShop(shopState);
    final currencySymbol = shop.currencySymbol;
    final taxRate = shop.taxRatePercent;

    return BlocListener<BillingBloc, BillingState>(
      listenWhen: (previous, current) =>
          (previous.error != current.error && current.error != null) ||
          (previous.lastCompletedOrder != current.lastCompletedOrder &&
              current.lastCompletedOrder != null),
      listener: (context, state) {
        final isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? true;
        if (!isCurrentRoute) return;

        if (state.error != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.error!),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }

        final completed = state.lastCompletedOrder;
        if (completed != null && !_completionDialogOpen) {
          context.read<ProductBloc>().add(LoadProducts());
          context.read<OrderBloc>().add(const LoadOrdersEvent());
          _showQuickSaleCompletedDialog(context, completed, shop);
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isTablet = constraints.maxWidth >= 720;
          if (isTablet) {
            return _buildTabletLayout(
              context,
              shop: shop,
              currencySymbol: currencySymbol,
              taxRate: taxRate,
            );
          }
          return _buildPhoneLayout(
            context,
            currencySymbol: currencySymbol,
            taxRate: taxRate,
          );
        },
      ),
    );
  }

  Widget _buildPhoneLayout(
    BuildContext context, {
    required String currencySymbol,
    required double taxRate,
  }) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.of(context).size.height * 0.38,
            child: _buildScannerSection(),
          ),
          Positioned(
            top: (MediaQuery.of(context).size.height * 0.38) - 24,
            left: 0,
            right: 0,
            bottom: 0,
            child: _buildBottomPanel(currencySymbol, taxRate),
          ),
        ],
      ),
      bottomSheet:
          BlocBuilder<BillingBloc, BillingState>(builder: (context, state) {
        return PrimaryButton(
          onPressed: state.cartItems.isEmpty
              ? null
              : () => _pushWithScannerPause('/checkout'),
          icon: Icons.payment,
          label: state.cartItems.isEmpty
              ? 'Review Order'
              : 'Review Order (${CurrencyFormatter.format(state.grandTotalFor(taxRate), symbol: currencySymbol)})',
        );
      }),
    );
  }

  Widget _buildTabletLayout(
    BuildContext context, {
    required Shop shop,
    required String currencySymbol,
    required double taxRate,
  }) {
    final staffState = maybeWatchStaffState(context);
    final activeUser = staffState?.activeUser;
    ThemeCubit? themeCubit;
    ThemeMode themeMode = ThemeMode.light;
    try {
      themeCubit = BlocProvider.of<ThemeCubit>(context, listen: true);
      themeMode = themeCubit.state;
    } on ProviderNotFoundException {
      themeCubit = null;
    } on FlutterError {
      themeCubit = null;
    }

    final surface = AppTheme.surface(context);
    final border = AppTheme.border(context);
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Top POS Toolbar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: surface,
                border: Border(bottom: BorderSide(color: border)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.point_of_sale,
                      color: AppTheme.primaryColor, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      shop.name.isEmpty ? 'POS Counter' : shop.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (activeUser != null) ...[
                    ActionChip(
                      avatar: Icon(
                        activeUser.role.isAdmin
                            ? Icons.admin_panel_settings
                            : Icons.person,
                        size: 16,
                        color: activeUser.role.isAdmin
                            ? AppTheme.primaryColor
                            : Colors.teal,
                      ),
                      label: Text(
                        '${activeUser.name} • ${activeUser.role.label}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: () => showStaffSwitcherSheet(context),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      icon: const Icon(Icons.lock_outline),
                      tooltip: 'Lock terminal',
                      onPressed: () => maybeReadStaffBloc(context)
                          ?.add(const LockTerminalEvent()),
                    ),
                  ],
                  if (themeCubit != null)
                    IconButton(
                      icon: Icon(
                        themeMode == ThemeMode.dark
                            ? Icons.light_mode
                            : Icons.dark_mode,
                      ),
                      tooltip: 'Toggle theme',
                      onPressed: () => themeCubit!.toggleLightDark(),
                    ),
                  IconButton(
                    icon: const Icon(Icons.inventory_2_outlined),
                    tooltip: 'Products',
                    onPressed: () => _pushWithScannerPause('/products'),
                  ),
                  IconButton(
                    icon: const Icon(Icons.receipt_long),
                    tooltip: 'Sales & Analytics',
                    onPressed: () => _pushWithScannerPause('/orders'),
                  ),
                  IconButton(
                    icon: const Icon(Icons.settings),
                    tooltip: 'Settings',
                    onPressed: () => _pushWithScannerPause('/settings'),
                  ),
                ],
              ),
            ),

            // Two-Pane Counter Workspace
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // LEFT PANE (Flex 7): Catalog Grid + Collapsible Camera Scanner
                  Expanded(
                    flex: 7,
                    child: Column(
                      children: [
                        if (_isTabletScannerExpanded)
                          SizedBox(
                            height: 180,
                            child: _buildScannerWidget(),
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _tabletSearchController,
                                  decoration: InputDecoration(
                                    hintText:
                                        'Search products by name, barcode, or category',
                                    prefixIcon: Icon(Icons.search,
                                        color: Colors.grey[400]),
                                    suffixIcon: _tabletSearchQuery.isNotEmpty
                                        ? IconButton(
                                            icon: const Icon(Icons.clear),
                                            onPressed: () =>
                                                _tabletSearchController.clear(),
                                          )
                                        : null,
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              FilterChip(
                                avatar: Icon(
                                  _isTabletScannerExpanded
                                      ? Icons.videocam
                                      : Icons.qr_code_scanner,
                                  size: 16,
                                ),
                                label: const Text('Camera Scanner'),
                                selected: _isTabletScannerExpanded,
                                onSelected: (selected) {
                                  setState(() {
                                    _isTabletScannerExpanded = selected;
                                    _isCameraOn = selected;
                                  });
                                  if (widget.enableLiveCamera) {
                                    if (selected) {
                                      _scannerController?.start();
                                    } else {
                                      _scannerController?.stop();
                                    }
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: BlocBuilder<ProductBloc, ProductState>(
                            builder: (context, productState) {
                              final billingState =
                                  context.watch<BillingBloc>().state;
                              final cartQtyById = <String, int>{
                                for (final item in billingState.cartItems)
                                  item.product.id: item.quantity,
                              };

                              final categories = productState.products
                                  .map((p) => p.category.trim().isEmpty
                                      ? 'General'
                                      : p.category)
                                  .toSet()
                                  .toList()
                                ..sort();
                              final allCategories = [
                                _categoryAll,
                                ...categories,
                              ];

                              final filtered =
                                  productState.products.where((product) {
                                if (_tabletSelectedCategory != _categoryAll &&
                                    product.category !=
                                        _tabletSelectedCategory) {
                                  return false;
                                }
                                if (_tabletSearchQuery.isEmpty) return true;
                                return product.name
                                        .toLowerCase()
                                        .contains(_tabletSearchQuery) ||
                                    product.barcode
                                        .toLowerCase()
                                        .contains(_tabletSearchQuery) ||
                                    product.category
                                        .toLowerCase()
                                        .contains(_tabletSearchQuery);
                              }).toList();

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    height: 40,
                                    child: ListView.separated(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 16),
                                      scrollDirection: Axis.horizontal,
                                      itemCount: allCategories.length,
                                      separatorBuilder: (_, __) =>
                                          const SizedBox(width: 8),
                                      itemBuilder: (_, idx) {
                                        final cat = allCategories[idx];
                                        return ChoiceChip(
                                          label: Text(cat,
                                              style: const TextStyle(
                                                  fontSize: 12)),
                                          selected:
                                              _tabletSelectedCategory == cat,
                                          onSelected: (_) {
                                            setState(() {
                                              _tabletSelectedCategory = cat;
                                            });
                                          },
                                          visualDensity: VisualDensity.compact,
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Expanded(
                                    child: filtered.isEmpty
                                        ? Center(
                                            child: Text(
                                              productState.products.isEmpty
                                                  ? 'No products yet. Open Products to add stock.'
                                                  : 'No products match your search.',
                                              style: TextStyle(
                                                color: onSurface.withValues(
                                                    alpha: 0.65),
                                              ),
                                            ),
                                          )
                                        : GridView.builder(
                                            padding: const EdgeInsets.fromLTRB(
                                                16, 4, 12, 16),
                                            gridDelegate:
                                                const SliverGridDelegateWithMaxCrossAxisExtent(
                                              maxCrossAxisExtent: 210,
                                              mainAxisSpacing: 10,
                                              crossAxisSpacing: 10,
                                              childAspectRatio: 1.15,
                                            ),
                                            itemCount: filtered.length,
                                            itemBuilder: (_, index) {
                                              final product = filtered[index];
                                              final qtyInCart =
                                                  cartQtyById[product.id] ?? 0;
                                              return _TabletProductCard(
                                                product: product,
                                                currencySymbol: currencySymbol,
                                                quantityInCart: qtyInCart,
                                                onTap: () {
                                                  context
                                                      .read<BillingBloc>()
                                                      .add(AddProductToCartEvent(
                                                          product));
                                                },
                                              );
                                            },
                                          ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),

                  VerticalDivider(width: 1, thickness: 1, color: border),

                  // RIGHT PANE (Flex 5): Live Order Ticket & Fast Checkout
                  Expanded(
                    flex: 5,
                    child: Container(
                      color: surface,
                      child: BlocBuilder<BillingBloc, BillingState>(
                        builder: (context, state) {
                          final subtotal = state.subtotal;
                          final discountAmount = state.discountAmount;
                          final taxAmount = state.taxAmountFor(taxRate);
                          final grandTotal = state.grandTotalFor(taxRate);
                          final cashierName =
                              maybeReadStaffBloc(context)?.state.activeStaffName ??
                                  '';

                          return Column(
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 12, 12, 8),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Current Order',
                                            style: TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          Text(
                                            '${state.totalItemCount} items',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: onSurface.withValues(
                                                  alpha: 0.6),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (state.cartItems.isNotEmpty)
                                      TextButton.icon(
                                        onPressed: () => context
                                            .read<BillingBloc>()
                                            .add(const ParkCurrentCartEvent()),
                                        icon: const Icon(
                                            Icons.pause_circle_outline,
                                            size: 16),
                                        label: const Text('Hold'),
                                      ),
                                    if (state.parkedCarts.isNotEmpty)
                                      ActionChip(
                                        label: Text(
                                            'Held (${state.parkedCarts.length})'),
                                        onPressed: () => _showParkedCartsSheet(
                                            context, currencySymbol),
                                      ),
                                    if (state.cartItems.isNotEmpty)
                                      IconButton(
                                        icon: const Icon(
                                          Icons.delete_sweep_outlined,
                                          color: Colors.red,
                                        ),
                                        tooltip: 'Clear cart',
                                        onPressed: () => context
                                            .read<BillingBloc>()
                                            .add(const ClearCartEvent()),
                                      ),
                                  ],
                                ),
                              ),
                              Divider(height: 1, color: border),
                              Expanded(
                                child: state.cartItems.isEmpty
                                    ? Center(
                                        child: Text(
                                          'Tap products to build an order',
                                          style: TextStyle(
                                            color: onSurface.withValues(
                                                alpha: 0.55),
                                          ),
                                        ),
                                      )
                                    : ListView.separated(
                                        padding: const EdgeInsets.all(12),
                                        itemCount: state.cartItems.length,
                                        separatorBuilder: (_, __) =>
                                            const SizedBox(height: 8),
                                        itemBuilder: (_, index) {
                                          return _buildCartItemCard(
                                            context,
                                            state.cartItems[index],
                                            currencySymbol,
                                          );
                                        },
                                      ),
                              ),
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: AppTheme.subtleSurface(context),
                                  border: Border(
                                    top: BorderSide(color: border),
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    _TicketSummaryLine(
                                      label: 'Subtotal',
                                      value: CurrencyFormatter.format(
                                        subtotal,
                                        symbol: currencySymbol,
                                      ),
                                    ),
                                    if (discountAmount > 0)
                                      _TicketSummaryLine(
                                        label: 'Discount',
                                        value:
                                            '-${CurrencyFormatter.format(discountAmount, symbol: currencySymbol)}',
                                        valueColor: Colors.green,
                                      ),
                                    if (taxRate > 0)
                                      _TicketSummaryLine(
                                        label: 'Tax',
                                        value: CurrencyFormatter.format(
                                          taxAmount,
                                          symbol: currencySymbol,
                                        ),
                                      ),
                                    const Divider(height: 16),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Text(
                                          'GRAND TOTAL',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 1,
                                            color: Colors.grey,
                                          ),
                                        ),
                                        Text(
                                          CurrencyFormatter.format(
                                            grandTotal,
                                            symbol: currencySymbol,
                                          ),
                                          style: const TextStyle(
                                            fontSize: 21,
                                            fontWeight: FontWeight.w900,
                                            color: AppTheme.primaryColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            style: OutlinedButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      vertical: 14),
                                            ),
                                            onPressed: state.cartItems.isEmpty ||
                                                    state.isSubmitting
                                                ? null
                                                : () {
                                                    context
                                                        .read<BillingBloc>()
                                                        .add(
                                                          CompleteSaleEvent(
                                                            shop: shop,
                                                            shouldPrint: false,
                                                            cashierName:
                                                                cashierName,
                                                          ),
                                                        );
                                                  },
                                            icon: const Icon(
                                                Icons.payments_outlined,
                                                size: 18),
                                            label: const Text('Quick Cash'),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            style: ElevatedButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      vertical: 14),
                                            ),
                                            onPressed: state.cartItems.isEmpty
                                                ? null
                                                : () => _pushWithScannerPause(
                                                    '/checkout'),
                                            icon: const Icon(Icons.payment,
                                                size: 18),
                                            label:
                                                const Text('Checkout & Pay'),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScannerWidget() {
    if (!widget.enableLiveCamera) {
      return Container(
        color: const Color(0xFF1E293B),
        alignment: Alignment.center,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.qr_code_scanner, color: Colors.white70, size: 36),
            SizedBox(height: 8),
            Text(
              'Camera preview disabled',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
        ),
      );
    }

    return MobileScanner(
      controller: _scannerController,
      onDetect: _onDetect,
    );
  }

  Widget _buildScannerSection() {
    final staffState = maybeWatchStaffState(context);
    final activeUser = staffState?.activeUser;

    return Container(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_isCameraOn)
            _buildScannerWidget()
          else
            _buildCameraOffState(),

          // Active Staff Pill (Top Left)
          if (activeUser != null)
            Positioned(
              top: MediaQuery.of(context).padding.top + 12,
              left: 14,
              child: Material(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => showStaffSwitcherSheet(context),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          activeUser.role.isAdmin
                              ? Icons.admin_panel_settings
                              : Icons.person,
                          color: Colors.white,
                          size: 15,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${activeUser.name} • ${activeUser.role.label}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // Overlay Actions (Top Right)
          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            right: 16,
            child: Column(
              children: [
                _buildOverlayButton(
                  icon: Icons.settings,
                  tooltip: 'Settings',
                  onPressed: () => _pushWithScannerPause('/settings'),
                ),
                const SizedBox(height: 8),
                _buildOverlayButton(
                  icon: Icons.receipt_long,
                  tooltip: 'Sales History',
                  onPressed: () => _pushWithScannerPause('/orders'),
                ),
                if (_isCameraOn && widget.enableLiveCamera) ...[
                  const SizedBox(height: 8),
                  _buildOverlayButton(
                    icon:
                        _isFlashOn ? Icons.flashlight_off : Icons.flashlight_on,
                    tooltip: 'Toggle flash',
                    onPressed: () {
                      setState(() => _isFlashOn = !_isFlashOn);
                      _scannerController?.toggleTorch();
                    },
                  ),
                ],
                const SizedBox(height: 8),
                _buildOverlayButton(
                  icon: _isCameraOn ? Icons.videocam : Icons.videocam_off,
                  tooltip: 'Toggle camera',
                  onPressed: () {
                    setState(() {
                      _isCameraOn = !_isCameraOn;
                    });
                    if (widget.enableLiveCamera) {
                      if (_isCameraOn) {
                        _scannerController?.start();
                      } else {
                        _scannerController?.stop();
                      }
                    }
                  },
                ),
              ],
            ),
          ),

          if (_isCameraOn)
            Center(
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white24, width: 2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Stack(
                  children: [
                    _buildCorner(Alignment.topLeft),
                    _buildCorner(Alignment.topRight),
                    _buildCorner(Alignment.bottomLeft),
                    _buildCorner(Alignment.bottomRight),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCameraOffState() {
    return Container(
      color: const Color(0xFF1E293B),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: Color(0xFF334155),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child:
                const Icon(Icons.videocam_off, color: Colors.white, size: 28),
          ),
          const SizedBox(height: 12),
          const Text(
            'Camera is turned off',
            style: TextStyle(
                color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 6),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              'Turn on the camera to scan barcodes, or use Add Item below.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            ),
            icon: const Icon(Icons.videocam, size: 18),
            label: const Text('Turn on Camera',
                style: TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () {
              setState(() => _isCameraOn = true);
              if (widget.enableLiveCamera) {
                _scannerController?.start();
              }
            },
          )
        ],
      ),
    );
  }

  Widget _buildOverlayButton({
    required IconData icon,
    required VoidCallback onPressed,
    String? tooltip,
    Color? color,
  }) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: color ?? Colors.black45,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white24),
      ),
      child: IconButton(
        icon: Icon(icon, color: Colors.white, size: 20),
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        onPressed: onPressed,
      ),
    );
  }

  Widget _buildCorner(Alignment alignment) {
    return Align(
      alignment: alignment,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          border: Border(
            top: (alignment == Alignment.topLeft ||
                    alignment == Alignment.topRight)
                ? const BorderSide(color: Colors.greenAccent, width: 4)
                : BorderSide.none,
            bottom: (alignment == Alignment.bottomLeft ||
                    alignment == Alignment.bottomRight)
                ? const BorderSide(color: Colors.greenAccent, width: 4)
                : BorderSide.none,
            left: (alignment == Alignment.topLeft ||
                    alignment == Alignment.bottomLeft)
                ? const BorderSide(color: Colors.greenAccent, width: 4)
                : BorderSide.none,
            right: (alignment == Alignment.topRight ||
                    alignment == Alignment.bottomRight)
                ? const BorderSide(color: Colors.greenAccent, width: 4)
                : BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _buildBottomPanel(String currencySymbol, double taxRate) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: const [
          BoxShadow(
              color: Colors.black26, blurRadius: 15, offset: Offset(0, -5))
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 4,
            margin: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: Colors.grey.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          BlocBuilder<BillingBloc, BillingState>(
            builder: (context, state) {
              final totalItems = state.totalItemCount;
              final grandTotal = state.grandTotalFor(taxRate);
              return Column(
                children: [
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Cart Items',
                                style: TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.w600)),
                            Text('$totalItems items total',
                                style: const TextStyle(
                                    fontSize: 12, color: Colors.grey)),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              taxRate > 0
                                  ? 'TOTAL (INCL. TAX)'
                                  : 'TOTAL PRICE',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey,
                                letterSpacing: 1.1,
                              ),
                            ),
                            Text(
                              CurrencyFormatter.format(grandTotal,
                                  symbol: currencySymbol),
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: Theme.of(context).primaryColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Row(
                      children: [
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () =>
                              _showProductPickerSheet(context, currencySymbol),
                          icon: const Icon(Icons.add_shopping_cart, size: 18),
                          label: const Text('Add Item'),
                        ),
                        const SizedBox(width: 8),
                        if (state.cartItems.isNotEmpty)
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () {
                              context
                                  .read<BillingBloc>()
                                  .add(const ParkCurrentCartEvent());
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Order held'),
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            },
                            icon: const Icon(Icons.pause_circle_outline,
                                size: 18),
                            label: const Text('Hold'),
                          ),
                        if (state.parkedCarts.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          ActionChip(
                            avatar: const Icon(Icons.inventory_2_outlined,
                                size: 16, color: AppTheme.primaryColor),
                            label: Text('Held (${state.parkedCarts.length})'),
                            onPressed: () =>
                                _showParkedCartsSheet(context, currencySymbol),
                          ),
                        ],
                        const Spacer(),
                        if (state.cartItems.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.delete_sweep_outlined,
                                color: Colors.red),
                            tooltip: 'Clear cart',
                            onPressed: () => context
                                .read<BillingBloc>()
                                .add(const ClearCartEvent()),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          const Divider(height: 1),
          Expanded(
            child: BlocBuilder<BillingBloc, BillingState>(
              builder: (context, state) {
                if (state.cartItems.isEmpty) {
                  return _buildEmptyCart(currencySymbol);
                }

                return ListView.separated(
                  padding: const EdgeInsets.only(
                      left: 15, right: 15, top: 14, bottom: 110),
                  itemCount: state.cartItems.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final item = state.cartItems[index];
                    return _buildCartItemCard(context, item, currencySymbol);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyCart(String currencySymbol) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 90),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppTheme.surface(context),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child:
                  Icon(Icons.shopping_basket, size: 36, color: Colors.grey[400]),
            ),
            const SizedBox(height: 12),
            const Text('List is empty',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
            const SizedBox(height: 6),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                'Scan a barcode above or tap "Add Item" to search your catalog.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, fontSize: 13),
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () => _showProductPickerSheet(context, currencySymbol),
              icon: const Icon(Icons.search),
              label: const Text('Browse Products'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCartItemCard(
    BuildContext context,
    CartItem item,
    String currencySymbol,
  ) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border(context)),
      ),
      padding: const EdgeInsets.all(14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.product.name,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 14),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  CurrencyFormatter.format(item.product.price,
                      symbol: currencySymbol),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: onSurface.withValues(alpha: 0.65),
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: AppTheme.subtleSurface(context),
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.all(4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _circularIconButton(
                    icon: Icons.remove,
                    onPressed: () {
                      if (item.quantity > 1) {
                        context.read<BillingBloc>().add(UpdateQuantityEvent(
                            item.product.id, item.quantity - 1));
                      } else {
                        context
                            .read<BillingBloc>()
                            .add(RemoveProductFromCartEvent(item.product.id));
                      }
                    }),
                SizedBox(
                  width: 32,
                  child: Text(
                    '${item.quantity}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                _circularIconButton(
                    icon: Icons.add,
                    onPressed: () {
                      context.read<BillingBloc>().add(UpdateQuantityEvent(
                          item.product.id, item.quantity + 1));
                    }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _circularIconButton(
      {required IconData icon, required VoidCallback onPressed}) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Icon(icon, size: 20, color: Colors.grey),
      ),
    );
  }

  void _showProductPickerSheet(BuildContext context, String currencySymbol) {
    final productBloc = context.read<ProductBloc>();
    final billingBloc = context.read<BillingBloc>();
    String query = '';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (modalContext, setModalState) {
            return MultiBlocProvider(
              providers: [
                BlocProvider.value(value: productBloc),
                BlocProvider.value(value: billingBloc),
              ],
              child: SafeArea(
                child: Padding(
                  padding: EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: 12,
                    bottom: MediaQuery.of(modalContext).viewInsets.bottom + 16,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 44,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppTheme.border(modalContext),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Add Item from Catalog',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          if (maybeReadStaffBloc(modalContext)?.state.isAdmin ??
                              true)
                            TextButton.icon(
                              onPressed: () {
                                Navigator.of(modalContext).pop();
                                _pushWithScannerPause('/products/add');
                              },
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('New'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        autofocus: true,
                        decoration: InputDecoration(
                          hintText: 'Search by name, barcode, or category',
                          prefixIcon:
                              Icon(Icons.search, color: Colors.grey[400]),
                        ),
                        onChanged: (value) {
                          setModalState(() {
                            query = value.trim().toLowerCase();
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight:
                              MediaQuery.of(modalContext).size.height * 0.45,
                        ),
                        child: BlocBuilder<ProductBloc, ProductState>(
                          builder: (context, state) {
                            final filtered = state.products.where((p) {
                              if (query.isEmpty) return true;
                              return p.name.toLowerCase().contains(query) ||
                                  p.barcode.toLowerCase().contains(query) ||
                                  p.category.toLowerCase().contains(query);
                            }).toList();

                            if (filtered.isEmpty) {
                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 32),
                                child: Center(
                                  child: Text(
                                    state.products.isEmpty
                                        ? 'No products yet. Add your first product!'
                                        : 'No matching products found.',
                                    style: TextStyle(color: Colors.grey[600]),
                                  ),
                                ),
                              );
                            }

                            return ListView.separated(
                              shrinkWrap: true,
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 1),
                              itemBuilder: (_, index) {
                                final product = filtered[index];
                                return _CatalogPickerTile(
                                  product: product,
                                  currencySymbol: currencySymbol,
                                  onTap: () {
                                    billingBloc
                                        .add(AddProductToCartEvent(product));
                                    ScaffoldMessenger.of(context)
                                        .clearSnackBars();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                            'Added ${product.name} to cart'),
                                        duration:
                                            const Duration(milliseconds: 900),
                                      ),
                                    );
                                  },
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showParkedCartsSheet(BuildContext context, String currencySymbol) {
    final billingBloc = context.read<BillingBloc>();

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return BlocProvider.value(
          value: billingBloc,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppTheme.border(sheetContext),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Held Orders',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  BlocBuilder<BillingBloc, BillingState>(
                    builder: (context, state) {
                      if (state.parkedCarts.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(child: Text('No held orders')),
                        );
                      }

                      return ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight:
                              MediaQuery.of(sheetContext).size.height * 0.45,
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: state.parkedCarts.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, index) {
                            final parked = state.parkedCarts[index];
                            final timeLabel =
                                DateFormat('hh:mm a').format(parked.parkedAt);
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundColor: AppTheme.primaryColor
                                    .withValues(alpha: 0.12),
                                child: const Icon(Icons.pause_circle_outline,
                                    color: AppTheme.primaryColor),
                              ),
                              title: Text(parked.label,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              subtitle: Text(
                                '${parked.totalItemCount} items • ${CurrencyFormatter.format(parked.subtotal, symbol: currencySymbol)} • $timeLabel',
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextButton(
                                    onPressed: () {
                                      billingBloc.add(
                                          RestoreParkedCartEvent(parked.id));
                                      Navigator.of(sheetContext).pop();
                                    },
                                    child: const Text('Resume'),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        color: Colors.red),
                                    onPressed: () {
                                      billingBloc.add(
                                          DeleteParkedCartEvent(parked.id));
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TabletProductCard extends StatelessWidget {
  final Product product;
  final String currencySymbol;
  final int quantityInCart;
  final VoidCallback onTap;

  const _TabletProductCard({
    required this.product,
    required this.currencySymbol,
    required this.quantityInCart,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final stockColor = product.isOutOfStock
        ? Colors.red[400]!
        : (product.isLowStock ? Colors.orange[700]! : Colors.teal[400]!);
    final stockLabel =
        product.isOutOfStock ? 'Out' : 'Qty ${product.stock}';

    return Material(
      color: AppTheme.surface(context),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: quantityInCart > 0
                  ? AppTheme.primaryColor
                  : AppTheme.border(context),
              width: quantityInCart > 0 ? 1.8 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      product.category,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.primaryColor.withValues(alpha: 0.9),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (quantityInCart > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$quantityInCart',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
              Text(
                product.name,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      CurrencyFormatter.format(
                        product.price,
                        symbol: currencySymbol,
                      ),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: stockColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      stockLabel,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: stockColor,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TicketSummaryLine extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _TicketSummaryLine({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: onSurface.withValues(alpha: 0.7),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: valueColor ?? onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _CatalogPickerTile extends StatelessWidget {
  final Product product;
  final String currencySymbol;
  final VoidCallback onTap;

  const _CatalogPickerTile({
    required this.product,
    required this.currencySymbol,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final stockColor = product.isOutOfStock
        ? Colors.red[400]!
        : (product.isLowStock ? Colors.orange[700]! : Colors.teal[400]!);
    final stockLabel =
        product.isOutOfStock ? 'Out of stock' : 'Stock: ${product.stock}';

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      title: Text(product.name,
          style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Row(
        children: [
          Text(product.category, style: const TextStyle(fontSize: 12)),
          const SizedBox(width: 8),
          Text(
            stockLabel,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: stockColor,
            ),
          ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            CurrencyFormatter.format(product.price, symbol: currencySymbol),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.add_circle, color: AppTheme.primaryColor),
        ],
      ),
      onTap: onTap,
    );
  }
}
