import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

import '../../../../core/services/digital_receipt_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../orders/domain/entities/sale_order.dart';
import '../../../orders/presentation/bloc/order_bloc.dart';
import '../../../product/presentation/bloc/product_bloc.dart';
import '../../../shop/domain/entities/shop.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../../staff/presentation/bloc/staff_bloc.dart';
import '../bloc/billing_bloc.dart';

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  late TextEditingController _discountController;
  late TextEditingController _tenderedController;
  bool _completionDialogOpen = false;

  @override
  void initState() {
    super.initState();
    final state = context.read<BillingBloc>().state;
    _discountController = TextEditingController(
      text: state.discountValue > 0 ? _formatNumber(state.discountValue) : '',
    );
    _tenderedController = TextEditingController(
      text: state.amountTendered > 0 ? _formatNumber(state.amountTendered) : '',
    );
  }

  @override
  void dispose() {
    _discountController.dispose();
    _tenderedController.dispose();
    super.dispose();
  }

  String _formatNumber(double value) {
    if (value == value.truncateToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(2);
  }

  List<double> _quickTenderAmounts(double grandTotal) {
    if (grandTotal <= 0) return const [];
    final options = <double>{grandTotal};
    for (final step in [10, 50, 100, 500, 1000]) {
      final rounded = (grandTotal / step).ceil() * step;
      if (rounded > grandTotal) {
        options.add(rounded.toDouble());
      }
    }
    final sorted = options.toList()..sort();
    return sorted.take(4).toList();
  }

  Shop _resolveShop(ShopState shopState) {
    if (shopState is ShopLoaded) {
      return shopState.shop;
    }
    return const Shop(name: 'My Retail Shop');
  }

  String _buildUpiUri({
    required String upiId,
    required String shopName,
    required double amount,
  }) {
    return Uri(
      scheme: 'upi',
      host: 'pay',
      queryParameters: {
        'pa': upiId,
        'pn': shopName,
        'am': amount.toStringAsFixed(2),
        'cu': 'INR',
      },
    ).toString();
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

  Future<void> _showSaleCompletedDialog(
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
                _DialogSummaryRow(
                  label: 'Invoice #',
                  value: order.invoiceNumber,
                  isBold: true,
                ),
                if (order.cashierName.isNotEmpty)
                  _DialogSummaryRow(
                    label: 'Cashier',
                    value: order.cashierName,
                  ),
                _DialogSummaryRow(
                  label: 'Payment',
                  value: order.paymentMethod.label,
                ),
                _DialogSummaryRow(
                  label: 'Grand Total',
                  value: CurrencyFormatter.format(
                    order.grandTotal,
                    symbol: order.currencySymbol,
                  ),
                  isBold: true,
                ),
                if (order.paymentMethod == PaymentMethod.cash &&
                    order.changeDue > 0)
                  _DialogSummaryRow(
                    label: 'Change Due',
                    value: CurrencyFormatter.format(
                      order.changeDue,
                      symbol: order.currencySymbol,
                    ),
                    valueColor: Colors.teal,
                    isBold: true,
                  ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        await digitalService.sharePdfReceipt(
                          shop: shop,
                          order: order,
                        );
                      },
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      label: const Text('Share PDF'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          _sendViaWhatsApp(dialogContext, shop, order),
                      icon: const Icon(Icons.chat_outlined, size: 18),
                      label: const Text('WhatsApp'),
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              BlocBuilder<BillingBloc, BillingState>(
                builder: (context, state) {
                  return OutlinedButton.icon(
                    onPressed: state.isPrinting
                        ? null
                        : () {
                            billingBloc.add(
                              PrintOrderEvent(shop: shop, order: order),
                            );
                          },
                    icon: state.isPrinting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.print),
                    label: const Text('Print Receipt'),
                  );
                },
              ),
              ElevatedButton(
                onPressed: () {
                  billingBloc.add(const DismissCompletedOrderEvent());
                  Navigator.of(dialogContext).pop();
                  if (mounted && context.canPop()) {
                    context.pop();
                  }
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

  Widget _buildItemsCard(
    BuildContext context,
    BillingState billingState,
    String currencySymbol,
  ) {
    final borderColor = AppTheme.border(context);
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Table(
          border: TableBorder(
            horizontalInside: BorderSide(color: borderColor),
          ),
          children: [
            TableRow(
              decoration: BoxDecoration(
                color: AppTheme.subtleSurface(context),
                border: Border(bottom: BorderSide(color: borderColor)),
              ),
              children: [
                _buildHeaderCell('Product Name', TextAlign.left),
                _buildHeaderCell('Price', TextAlign.right),
                _buildHeaderCell('Total', TextAlign.right),
              ],
            ),
            ...billingState.cartItems.map((item) {
              return TableRow(
                children: [
                  _buildDataCell(
                    context,
                    '${item.quantity} x ${item.product.name}',
                    TextAlign.left,
                  ),
                  _buildDataCell(
                    context,
                    CurrencyFormatter.format(
                      item.product.price,
                      symbol: currencySymbol,
                    ),
                    TextAlign.right,
                    isSubtitle: true,
                  ),
                  _buildDataCell(
                    context,
                    CurrencyFormatter.format(
                      item.total,
                      symbol: currencySymbol,
                    ),
                    TextAlign.right,
                    isBold: true,
                  ),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildDiscountCard(
    BuildContext context,
    BillingState billingState,
    String currencySymbol,
  ) {
    final borderColor = AppTheme.border(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DISCOUNT',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _discountController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    hintText: '0',
                    prefixText: billingState.isPercentageDiscount
                        ? null
                        : '$currencySymbol ',
                    suffixText: billingState.isPercentageDiscount ? '%' : null,
                  ),
                  onChanged: (raw) {
                    final val = double.tryParse(raw.trim()) ?? 0.0;
                    context.read<BillingBloc>().add(
                          SetDiscountEvent(
                            value: val,
                            isPercentage: billingState.isPercentageDiscount,
                          ),
                        );
                  },
                ),
              ),
              const SizedBox(width: 10),
              ChoiceChip(
                label: Text(currencySymbol),
                selected: !billingState.isPercentageDiscount,
                onSelected: (_) {
                  final val =
                      double.tryParse(_discountController.text.trim()) ?? 0.0;
                  context.read<BillingBloc>().add(
                        SetDiscountEvent(
                          value: val,
                          isPercentage: false,
                        ),
                      );
                },
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('%'),
                selected: billingState.isPercentageDiscount,
                onSelected: (_) {
                  final val =
                      double.tryParse(_discountController.text.trim()) ?? 0.0;
                  context.read<BillingBloc>().add(
                        SetDiscountEvent(
                          value: val,
                          isPercentage: true,
                        ),
                      );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTotalsCard(
    BuildContext context, {
    required double subtotal,
    required double discountAmount,
    required double taxRate,
    required double taxAmount,
    required double grandTotal,
    required String currencySymbol,
  }) {
    final borderColor = AppTheme.border(context);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          _TotalLine(
            label: 'Subtotal',
            value: CurrencyFormatter.format(subtotal, symbol: currencySymbol),
          ),
          if (discountAmount > 0)
            _TotalLine(
              label: 'Discount',
              value:
                  '-${CurrencyFormatter.format(discountAmount, symbol: currencySymbol)}',
              valueColor: Colors.green,
            ),
          if (taxRate > 0)
            _TotalLine(
              label: 'Tax (${_formatNumber(taxRate)}%)',
              value: CurrencyFormatter.format(taxAmount, symbol: currencySymbol),
            ),
          const Divider(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(
                child: Text(
                  'GRAND TOTAL',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                    letterSpacing: 1.2,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    CurrencyFormatter.format(grandTotal, symbol: currencySymbol),
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                      color: onSurface,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentCard(
    BuildContext context, {
    required BillingState billingState,
    required Shop shop,
    required double grandTotal,
    required double changeDue,
    required List<double> quickAmounts,
    required String currencySymbol,
  }) {
    final borderColor = AppTheme.border(context);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'PAYMENT METHOD',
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
              final selected = billingState.paymentMethod == method;
              return ChoiceChip(
                avatar: Icon(
                  _paymentIcon(method),
                  size: 16,
                  color: selected ? AppTheme.primaryColor : Colors.grey,
                ),
                label: Text(method.label),
                selected: selected,
                onSelected: (_) {
                  context
                      .read<BillingBloc>()
                      .add(SetPaymentMethodEvent(method));
                },
              );
            }).toList(),
          ),
          if (billingState.paymentMethod == PaymentMethod.cash) ...[
            const SizedBox(height: 14),
            if (quickAmounts.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: quickAmounts.map((amt) {
                  final isExact = amt == grandTotal;
                  return ActionChip(
                    label: Text(
                      isExact
                          ? 'Exact'
                          : CurrencyFormatter.format(amt,
                              symbol: currencySymbol),
                      style: const TextStyle(fontSize: 12),
                    ),
                    onPressed: () {
                      _tenderedController.text = _formatNumber(amt);
                      context
                          .read<BillingBloc>()
                          .add(SetAmountTenderedEvent(amt));
                    },
                  );
                }).toList(),
              ),
            const SizedBox(height: 10),
            TextField(
              controller: _tenderedController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Amount Tendered',
                prefixText: '$currencySymbol ',
                hintText: _formatNumber(grandTotal),
              ),
              onChanged: (raw) {
                final val = double.tryParse(raw.trim()) ?? 0.0;
                context.read<BillingBloc>().add(SetAmountTenderedEvent(val));
              },
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.teal.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(
                    child: Text(
                      'Change Due',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.teal,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        CurrencyFormatter.format(changeDue,
                            symbol: currencySymbol),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.teal,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (billingState.paymentMethod == PaymentMethod.upi) ...[
            const SizedBox(height: 16),
            if (shop.upiId.isNotEmpty)
              Column(
                children: [
                  const Text(
                    'Scan to Pay',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: SizedBox(
                      width: 170,
                      height: 170,
                      child: PrettyQrView.data(
                        data: _buildUpiUri(
                          upiId: shop.upiId,
                          shopName: shop.name,
                          amount: grandTotal,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            else
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'Add your UPI ID in Shop Details to display a Scan to Pay QR code.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildActionBar(
    BuildContext context,
    BillingState billingState,
    Shop shop,
  ) {
    final cashierName = maybeReadStaffBloc(context)?.state.activeStaffName ?? '';
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: billingState.isSubmitting ||
                        billingState.cartItems.isEmpty
                    ? null
                    : () {
                        context.read<BillingBloc>().add(
                              CompleteSaleEvent(
                                shop: shop,
                                shouldPrint: true,
                                cashierName: cashierName,
                              ),
                            );
                      },
                icon: billingState.isPrinting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.print),
                label: const Text('Complete & Print'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: billingState.isSubmitting ||
                        billingState.cartItems.isEmpty
                    ? null
                    : () {
                        context.read<BillingBloc>().add(
                              CompleteSaleEvent(
                                shop: shop,
                                shouldPrint: false,
                                cashierName: cashierName,
                              ),
                            );
                      },
                icon: billingState.isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.check_circle_outline),
                label: const Text('Complete Sale'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Checkout',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.chevron_left,
              size: 28, color: Theme.of(context).primaryColor),
          tooltip: 'Back to cart',
          onPressed: () => context.pop(),
        ),
      ),
      body: BlocConsumer<BillingBloc, BillingState>(
        listenWhen: (previous, current) =>
            (previous.printSuccess != current.printSuccess &&
                current.printSuccess) ||
            (previous.error != current.error && current.error != null) ||
            (previous.lastCompletedOrder != current.lastCompletedOrder &&
                current.lastCompletedOrder != null),
        listener: (context, state) {
          if (state.printSuccess) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Printed successfully'),
              backgroundColor: Colors.green,
            ));
          }
          if (state.error != null) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(state.error!),
              backgroundColor: Colors.red,
            ));
          }
          final completed = state.lastCompletedOrder;
          if (completed != null && !_completionDialogOpen) {
            context.read<ProductBloc>().add(LoadProducts());
            context.read<OrderBloc>().add(const LoadOrdersEvent());
            final shop = _resolveShop(context.read<ShopBloc>().state);
            _showSaleCompletedDialog(context, completed, shop);
          }
        },
        builder: (context, billingState) {
          return BlocBuilder<ShopBloc, ShopState>(
            builder: (context, shopState) {
              final shop = _resolveShop(shopState);
              final currencySymbol = shop.currencySymbol;
              final taxRate = shop.taxRatePercent;
              final subtotal = billingState.subtotal;
              final discountAmount = billingState.discountAmount;
              final taxAmount = billingState.taxAmountFor(taxRate);
              final grandTotal = billingState.grandTotalFor(taxRate);
              final changeDue = billingState.changeDueFor(taxRate);
              final quickAmounts = _quickTenderAmounts(grandTotal);

              return LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 760;

                  if (isWide) {
                    return Column(
                      children: [
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 7,
                                child: SingleChildScrollView(
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 8, 8, 24),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _buildItemsCard(
                                          context, billingState, currencySymbol),
                                      const SizedBox(height: 16),
                                      _buildDiscountCard(
                                          context, billingState, currencySymbol),
                                    ],
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 5,
                                child: SingleChildScrollView(
                                  padding:
                                      const EdgeInsets.fromLTRB(8, 8, 16, 24),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _buildTotalsCard(
                                        context,
                                        subtotal: subtotal,
                                        discountAmount: discountAmount,
                                        taxRate: taxRate,
                                        taxAmount: taxAmount,
                                        grandTotal: grandTotal,
                                        currencySymbol: currencySymbol,
                                      ),
                                      const SizedBox(height: 16),
                                      _buildPaymentCard(
                                        context,
                                        billingState: billingState,
                                        shop: shop,
                                        grandTotal: grandTotal,
                                        changeDue: changeDue,
                                        quickAmounts: quickAmounts,
                                        currencySymbol: currencySymbol,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        _buildActionBar(context, billingState, shop),
                      ],
                    );
                  }

                  return Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildItemsCard(
                                  context, billingState, currencySymbol),
                              const SizedBox(height: 16),
                              _buildDiscountCard(
                                  context, billingState, currencySymbol),
                              const SizedBox(height: 16),
                              _buildTotalsCard(
                                context,
                                subtotal: subtotal,
                                discountAmount: discountAmount,
                                taxRate: taxRate,
                                taxAmount: taxAmount,
                                grandTotal: grandTotal,
                                currencySymbol: currencySymbol,
                              ),
                              const SizedBox(height: 16),
                              _buildPaymentCard(
                                context,
                                billingState: billingState,
                                shop: shop,
                                grandTotal: grandTotal,
                                changeDue: changeDue,
                                quickAmounts: quickAmounts,
                                currencySymbol: currencySymbol,
                              ),
                            ],
                          ),
                        ),
                      ),
                      _buildActionBar(context, billingState, shop),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  IconData _paymentIcon(PaymentMethod method) => switch (method) {
        PaymentMethod.cash => Icons.payments_outlined,
        PaymentMethod.upi => Icons.qr_code_2_rounded,
        PaymentMethod.card => Icons.credit_card_rounded,
      };

  Widget _buildHeaderCell(String text, TextAlign align) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Text(
        text.toUpperCase(),
        textAlign: align,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          letterSpacing: 1,
          color: Colors.grey,
        ),
      ),
    );
  }

  Widget _buildDataCell(
    BuildContext context,
    String text,
    TextAlign align, {
    bool isBold = false,
    bool isSubtitle = false,
  }) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Text(
        text,
        textAlign: align,
        style: TextStyle(
          fontSize: isSubtitle ? 12 : 14,
          fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
          color: isSubtitle ? onSurface.withValues(alpha: 0.6) : onSurface,
        ),
      ),
    );
  }
}

class _TotalLine extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _TotalLine({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: onSurface.withValues(alpha: 0.72),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: valueColor ?? onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _DialogSummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isBold;
  final Color? valueColor;

  const _DialogSummaryRow({
    required this.label,
    required this.value,
    this.isBold = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: onSurface.withValues(alpha: 0.65),
              fontWeight: isBold ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: valueColor ?? onSurface,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
