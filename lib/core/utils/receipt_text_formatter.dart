import 'package:intl/intl.dart';
import '../../features/orders/domain/entities/sale_order.dart';
import '../../features/shop/domain/entities/shop.dart';
import 'currency_formatter.dart';

class ReceiptTextFormatter {
  ReceiptTextFormatter._();

  static String format({
    required Shop shop,
    required SaleOrder order,
  }) {
    final symbol = order.currencySymbol;
    final dateStr =
        DateFormat('dd MMM yyyy, hh:mm a').format(order.createdAt);
    final lines = <String>[];

    lines.add('*${shop.name.isEmpty ? 'Receipt' : shop.name}*');
    if (shop.addressLine1.trim().isNotEmpty) {
      lines.add(shop.addressLine1.trim());
    }
    if (shop.addressLine2.trim().isNotEmpty) {
      lines.add(shop.addressLine2.trim());
    }
    if (shop.phoneNumber.trim().isNotEmpty) {
      lines.add('Tel: ${shop.phoneNumber.trim()}');
    }
    lines.add('------------------------');
    lines.add('Invoice: ${order.invoiceNumber}');
    lines.add('Date: $dateStr');
    if (order.cashierName.trim().isNotEmpty) {
      lines.add('Cashier: ${order.cashierName.trim()}');
    }
    lines.add('Payment: ${order.paymentMethod.label}');
    lines.add('------------------------');

    for (final item in order.items) {
      final lineTotal = CurrencyFormatter.format(item.total, symbol: symbol);
      lines.add('${item.quantity} x ${item.productName} - $lineTotal');
    }

    lines.add('------------------------');
    lines.add(
      'Subtotal: ${CurrencyFormatter.format(order.subtotal, symbol: symbol)}',
    );
    if (order.discountAmount > 0) {
      lines.add(
        'Discount: -${CurrencyFormatter.format(order.discountAmount, symbol: symbol)}',
      );
    }
    if (order.taxAmount > 0) {
      final rateLabel =
          order.taxRatePercent == order.taxRatePercent.truncateToDouble()
              ? order.taxRatePercent.toInt().toString()
              : order.taxRatePercent.toString();
      lines.add(
        'Tax ($rateLabel%): ${CurrencyFormatter.format(order.taxAmount, symbol: symbol)}',
      );
    }
    lines.add(
      '*TOTAL: ${CurrencyFormatter.format(order.grandTotal, symbol: symbol)}*',
    );

    if (order.paymentMethod == PaymentMethod.cash && order.amountTendered > 0) {
      lines.add(
        'Tendered: ${CurrencyFormatter.format(order.amountTendered, symbol: symbol)}',
      );
      lines.add(
        'Change: ${CurrencyFormatter.format(order.changeDue, symbol: symbol)}',
      );
    }

    if (shop.footerText.trim().isNotEmpty) {
      lines.add('');
      lines.add(shop.footerText.trim());
    }

    return lines.join('\n');
  }

  static Uri buildWhatsAppUri({
    required String text,
    String? phoneNumber,
  }) {
    final digits = phoneNumber?.replaceAll(RegExp(r'\D'), '') ?? '';
    return Uri.https(
      'wa.me',
      digits.isEmpty ? '/' : '/$digits',
      {'text': text},
    );
  }
}
