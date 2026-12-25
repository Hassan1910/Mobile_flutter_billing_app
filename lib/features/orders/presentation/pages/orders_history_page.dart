import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/services/digital_receipt_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../billing/presentation/bloc/billing_bloc.dart';
import '../../../shop/domain/entities/shop.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../../staff/presentation/widgets/admin_pin_dialog.dart';
import '../../domain/entities/sale_order.dart';
import '../bloc/order_bloc.dart';

class OrdersHistoryPage extends StatefulWidget {
  const OrdersHistoryPage({super.key});

  @override
  State<OrdersHistoryPage> createState() => _OrdersHistoryPageState();
}

class _OrdersHistoryPageState extends State<OrdersHistoryPage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  PaymentMethod? _selectedPaymentFilter;

  @override
  void initState() {
    super.initState();
    context.read<OrderBloc>().add(const LoadOrdersEvent());
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.trim().toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Shop _currentShop(BuildContext context) {
    final shopState = context.read<ShopBloc>().state;
    if (shopState is ShopLoaded) return shopState.shop;
    return const Shop(name: 'My Retail Shop');
  }

  List<SaleOrder> _filterOrders(List<SaleOrder> orders) {
    return orders.where((order) {
      if (_selectedPaymentFilter != null &&
          order.paymentMethod != _selectedPaymentFilter) {
        return false;
      }
      if (_searchQuery.isEmpty) return true;
      final matchesInvoice =
          order.invoiceNumber.toLowerCase().contains(_searchQuery);
      final matchesCashier =
          order.cashierName.toLowerCase().contains(_searchQuery);
      final matchesItem = order.items
          .any((item) => item.productName.toLowerCase().contains(_searchQuery));
      return matchesInvoice || matchesCashier || matchesItem;
    }).toList();
  }

  Future<void> _exportSales(List<SaleOrder> orders) async {
    final authorized = await requestAdminAuthorization(
      context,
      reason: 'Export sales history as CSV',
    );
    if (!authorized || !mounted) return;
    if (orders.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No invoices to export.')),
      );
      return;
    }
    try {
      await resolveDigitalReceiptService(context).exportSalesCsv(orders);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('CSV export failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _shareWhatsApp(BuildContext context, Shop shop, SaleOrder order) async {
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

    try {
      await resolveDigitalReceiptService(context).shareViaWhatsApp(
        shop: shop,
        order: order,
        customerPhone: result.isEmpty ? null : result,
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Share failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final shopState = context.watch<ShopBloc>().state;
    final defaultCurrency =
        shopState is ShopLoaded ? shopState.shop.currencySymbol : '₹';
    final surface = AppTheme.surface(context);
    final border = AppTheme.border(context);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final orderState = context.watch<OrderBloc>().state;
    final filteredForAction = _filterOrders(orderState.orders);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.chevron_left,
              size: 28, color: Theme.of(context).primaryColor),
          onPressed: () => context.pop(),
        ),
        title: const Text('Sales & Analytics',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.download_outlined),
            tooltip: 'Export CSV',
            onPressed: () => _exportSales(filteredForAction),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh orders',
            onPressed: () =>
                context.read<OrderBloc>().add(const LoadOrdersEvent()),
          ),
        ],
      ),
      body: BlocListener<BillingBloc, BillingState>(
        listenWhen: (previous, current) =>
            (previous.printSuccess != current.printSuccess &&
                current.printSuccess) ||
            (previous.error != current.error && current.error != null),
        listener: (context, state) {
          if (state.printSuccess) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Receipt reprinted successfully'),
                backgroundColor: Colors.green,
              ),
            );
          } else if (state.error != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.error!),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
        child: BlocBuilder<OrderBloc, OrderState>(
          builder: (context, state) {
            if (state.status == OrderStatus.loading && state.orders.isEmpty) {
              return const Center(child: CircularProgressIndicator());
            }

            if (state.status == OrderStatus.error && state.orders.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    state.errorMessage ?? 'Failed to load orders',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            final now = DateTime.now();
            final todayCount = state.ordersForToday(now).length;
            final todayRevenue = state.todayRevenue(now);
            final paymentBreakdown = state.paymentBreakdown;
            final topItems = state.topSellingItems;
            final filteredOrders = _filterOrders(state.orders);

            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      Row(
                        children: [
                          Expanded(
                            child: _MetricCard(
                              title: "Today's Revenue",
                              value: CurrencyFormatter.format(todayRevenue,
                                  symbol: defaultCurrency),
                              subtitle:
                                  '$todayCount ${todayCount == 1 ? 'order' : 'orders'}',
                              icon: Icons.today_rounded,
                              accentColor: AppTheme.primaryColor,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _MetricCard(
                              title: 'All-Time Revenue',
                              value: CurrencyFormatter.format(
                                  state.totalRevenue,
                                  symbol: defaultCurrency),
                              subtitle:
                                  'Avg: ${CurrencyFormatter.format(state.averageOrderValue, symbol: defaultCurrency)}',
                              icon: Icons.analytics_outlined,
                              accentColor: Colors.teal,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PAYMENT BREAKDOWN',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1,
                                color: onSurface.withValues(alpha: 0.6),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: PaymentMethod.values.map((method) {
                                final amount = paymentBreakdown[method] ?? 0.0;
                                return Chip(
                                  avatar: Icon(
                                    _paymentIcon(method),
                                    size: 16,
                                    color: AppTheme.primaryColor,
                                  ),
                                  label: Text(
                                    '${method.label}: ${CurrencyFormatter.format(amount, symbol: defaultCurrency)}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                      if (topItems.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'TOP-SELLING PRODUCTS',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1,
                                  color: onSurface.withValues(alpha: 0.6),
                                ),
                              ),
                              const SizedBox(height: 8),
                              ...topItems.map((entry) => Padding(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 4),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            entry.key,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppTheme.primaryColor
                                                .withValues(alpha: 0.12),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            '${entry.value} sold',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.primaryColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  )),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: 'Search invoice #, cashier, or product',
                          prefixIcon:
                              Icon(Icons.search, color: Colors.grey[400]),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () => _searchController.clear(),
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 36,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            FilterChip(
                              label: const Text('All'),
                              selected: _selectedPaymentFilter == null,
                              onSelected: (_) => setState(() {
                                _selectedPaymentFilter = null;
                              }),
                              visualDensity: VisualDensity.compact,
                            ),
                            const SizedBox(width: 8),
                            ...PaymentMethod.values.map((method) => Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: FilterChip(
                                    label: Text(method.label),
                                    selected: _selectedPaymentFilter == method,
                                    onSelected: (_) => setState(() {
                                      _selectedPaymentFilter = method;
                                    }),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                )),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'RECENT INVOICES (${filteredOrders.length})',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                          color: onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                    ]),
                  ),
                ),
                if (filteredOrders.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.receipt_long_outlined,
                                size: 48, color: Colors.grey[400]),
                            const SizedBox(height: 12),
                            Text(
                              state.orders.isEmpty
                                  ? 'No completed sales yet'
                                  : 'No invoices match your filter',
                              style: TextStyle(
                                color: onSurface.withValues(alpha: 0.65),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                    sliver: SliverList.separated(
                      itemCount: filteredOrders.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final order = filteredOrders[index];
                        final dateStr = DateFormat('dd MMM yyyy • hh:mm a')
                            .format(order.createdAt);
                        return Material(
                          color: surface,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => _showOrderDetailsSheet(context, order),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: border),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: AppTheme.primaryColor
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      _paymentIcon(order.paymentMethod),
                                      color: AppTheme.primaryColor,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              order.invoiceNumber,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 15,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2),
                                              decoration: BoxDecoration(
                                                color: AppTheme.subtleSurface(
                                                    context),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                order.paymentMethod.label,
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w600,
                                                  color: onSurface.withValues(
                                                      alpha: 0.72),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '$dateStr • ${order.totalItemCount} item${order.totalItemCount == 1 ? '' : 's'}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: onSurface.withValues(
                                                alpha: 0.65),
                                          ),
                                        ),
                                        if (order.cashierName.isNotEmpty)
                                          Text(
                                            'Cashier: ${order.cashierName}',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: onSurface.withValues(
                                                  alpha: 0.55),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    CurrencyFormatter.format(
                                      order.grandTotal,
                                      symbol: order.currencySymbol,
                                    ),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      color: onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _showOrderDetailsSheet(BuildContext context, SaleOrder order) {
    final dateStr =
        DateFormat('dd MMM yyyy, hh:mm a').format(order.createdAt);
    final symbol = order.currencySymbol;
    final shop = _currentShop(context);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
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
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order.invoiceNumber,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$dateStr • ${order.paymentMethod.label}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(sheetContext)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.65),
                          ),
                        ),
                        if (order.cashierName.isNotEmpty)
                          Text(
                            'Cashier: ${order.cashierName}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(sheetContext)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: 0.65),
                            ),
                          ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(sheetContext).pop(),
                    ),
                  ],
                ),
                const Divider(height: 24),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(sheetContext).size.height * 0.28,
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: order.items.length,
                    separatorBuilder: (_, __) => const Divider(height: 12),
                    itemBuilder: (_, idx) {
                      final item = order.items[idx];
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${item.quantity} x ${item.productName}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  CurrencyFormatter.format(item.unitPrice,
                                      symbol: symbol),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Theme.of(sheetContext)
                                        .colorScheme
                                        .onSurface
                                        .withValues(alpha: 0.6),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            CurrencyFormatter.format(item.total,
                                symbol: symbol),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const Divider(height: 24),
                _SummaryRow(
                  label: 'Subtotal',
                  value: CurrencyFormatter.format(order.subtotal,
                      symbol: symbol),
                ),
                if (order.discountAmount > 0)
                  _SummaryRow(
                    label: 'Discount',
                    value:
                        '-${CurrencyFormatter.format(order.discountAmount, symbol: symbol)}',
                  ),
                if (order.taxAmount > 0)
                  _SummaryRow(
                    label: 'Tax (${order.taxRatePercent}%)',
                    value: CurrencyFormatter.format(order.taxAmount,
                        symbol: symbol),
                  ),
                const SizedBox(height: 6),
                _SummaryRow(
                  label: 'Grand Total',
                  value: CurrencyFormatter.format(order.grandTotal,
                      symbol: symbol),
                  isBold: true,
                ),
                if (order.paymentMethod == PaymentMethod.cash &&
                    order.amountTendered > 0) ...[
                  const SizedBox(height: 6),
                  _SummaryRow(
                    label: 'Cash Tendered',
                    value: CurrencyFormatter.format(order.amountTendered,
                        symbol: symbol),
                  ),
                  _SummaryRow(
                    label: 'Change Due',
                    value: CurrencyFormatter.format(order.changeDue,
                        symbol: symbol),
                  ),
                ],
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.of(sheetContext).pop();
                        await resolveDigitalReceiptService(context)
                            .sharePdfReceipt(shop: shop, order: order);
                      },
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      label: const Text('Share PDF'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        _shareWhatsApp(context, shop, order);
                      },
                      icon: const Icon(Icons.chat_outlined, size: 18),
                      label: const Text('WhatsApp'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.of(sheetContext).pop();
                        await resolveDigitalReceiptService(context)
                            .shareTextReceipt(shop: shop, order: order);
                      },
                      icon: const Icon(Icons.share_outlined, size: 18),
                      label: const Text('Share Text'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: () {
                    context
                        .read<BillingBloc>()
                        .add(PrintOrderEvent(shop: shop, order: order));
                    Navigator.of(sheetContext).pop();
                  },
                  icon: const Icon(Icons.print),
                  label: const Text('Reprint Receipt'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  IconData _paymentIcon(PaymentMethod method) => switch (method) {
        PaymentMethod.cash => Icons.payments_outlined,
        PaymentMethod.upi => Icons.qr_code_2_rounded,
        PaymentMethod.card => Icons.credit_card_rounded,
      };
}

class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color accentColor;

  const _MetricCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: accentColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: onSurface.withValues(alpha: 0.65),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: accentColor,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11,
              color: onSurface.withValues(alpha: 0.55),
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isBold;

  const _SummaryRow({
    required this.label,
    required this.value,
    this.isBold = false,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final style = TextStyle(
      fontSize: isBold ? 16 : 13,
      fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
      color: isBold ? onSurface : onSurface.withValues(alpha: 0.72),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text(value, style: style),
        ],
      ),
    );
  }
}
