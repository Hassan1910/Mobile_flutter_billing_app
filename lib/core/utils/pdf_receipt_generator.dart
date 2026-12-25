import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../features/orders/domain/entities/sale_order.dart';
import '../../features/shop/domain/entities/shop.dart';
import 'currency_formatter.dart';

class PdfReceiptGenerator {
  PdfReceiptGenerator._();

  static String _latin1Safe(String input) {
    final replaced = input.replaceAll('₹', 'INR ').replaceAll('€', 'EUR ');
    final buffer = StringBuffer();
    for (final unit in replaced.codeUnits) {
      buffer.writeCharCode(unit <= 255 ? unit : 63);
    }
    return buffer.toString();
  }

  static Future<Uint8List> generate({
    required Shop shop,
    required SaleOrder order,
  }) async {
    final doc = pw.Document();
    final dateStr = DateFormat('dd MMM yyyy, hh:mm a').format(order.createdAt);
    final symbol = order.currencySymbol;

    String money(double amount) =>
        CurrencyFormatter.pdfSafe(amount, symbol: symbol);

    final rateLabel =
        order.taxRatePercent == order.taxRatePercent.truncateToDouble()
            ? order.taxRatePercent.toInt().toString()
            : order.taxRatePercent.toString();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          pw.Center(
            child: pw.Column(
              children: [
                pw.Text(
                  _latin1Safe(shop.name.isEmpty ? 'Retail Receipt' : shop.name),
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                if (shop.addressLine1.trim().isNotEmpty)
                  pw.Text(
                    _latin1Safe(shop.addressLine1.trim()),
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                if (shop.addressLine2.trim().isNotEmpty)
                  pw.Text(
                    _latin1Safe(shop.addressLine2.trim()),
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                if (shop.phoneNumber.trim().isNotEmpty)
                  pw.Text(
                    _latin1Safe('Tel: ${shop.phoneNumber.trim()}'),
                    style: const pw.TextStyle(fontSize: 10),
                  ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          pw.Divider(),
          pw.SizedBox(height: 6),
          _metaRow('Invoice #', _latin1Safe(order.invoiceNumber)),
          _metaRow('Date', dateStr),
          if (order.cashierName.trim().isNotEmpty)
            _metaRow('Cashier', _latin1Safe(order.cashierName.trim())),
          _metaRow('Payment', _latin1Safe(order.paymentMethod.label)),
          pw.SizedBox(height: 10),
          pw.TableHelper.fromTextArray(
            border: pw.TableBorder.symmetric(
              inside: const pw.BorderSide(color: PdfColors.grey300, width: 0.5),
            ),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 10,
            ),
            cellStyle: const pw.TextStyle(fontSize: 10),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
            },
            headers: ['Item', 'Qty', 'Unit', 'Total'],
            data: order.items
                .map((item) => [
                      _latin1Safe(item.productName),
                      item.quantity.toString(),
                      money(item.unitPrice),
                      money(item.total),
                    ])
                .toList(),
          ),
          pw.SizedBox(height: 12),
          pw.Divider(),
          _summaryRow('Subtotal', money(order.subtotal)),
          if (order.discountAmount > 0)
            _summaryRow('Discount', '-${money(order.discountAmount)}'),
          if (order.taxAmount > 0)
            _summaryRow('Tax ($rateLabel%)', money(order.taxAmount)),
          pw.SizedBox(height: 4),
          _summaryRow('GRAND TOTAL', money(order.grandTotal), isBold: true),
          if (order.paymentMethod == PaymentMethod.cash &&
              order.amountTendered > 0) ...[
            pw.SizedBox(height: 4),
            _summaryRow('Cash Tendered', money(order.amountTendered)),
            _summaryRow('Change Due', money(order.changeDue)),
          ],
          if (shop.footerText.trim().isNotEmpty) ...[
            pw.SizedBox(height: 18),
            pw.Center(
              child: pw.Text(
                _latin1Safe(shop.footerText.trim()),
                style: pw.TextStyle(
                  fontSize: 10,
                  fontStyle: pw.FontStyle.italic,
                  color: PdfColors.grey700,
                ),
                textAlign: pw.TextAlign.center,
              ),
            ),
          ],
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _metaRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label,
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
          pw.Text(value,
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
        ],
      ),
    );
  }

  static pw.Widget _summaryRow(
    String label,
    String value, {
    bool isBold = false,
  }) {
    final style = pw.TextStyle(
      fontSize: isBold ? 13 : 10,
      fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
    );
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: style),
          pw.Text(value, style: style),
        ],
      ),
    );
  }
}
