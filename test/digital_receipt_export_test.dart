import 'dart:convert';

import 'package:billing_app/core/utils/csv_codec.dart';
import 'package:billing_app/core/utils/pdf_receipt_generator.dart';
import 'package:billing_app/core/utils/receipt_text_formatter.dart';
import 'package:billing_app/features/orders/domain/entities/order_item.dart';
import 'package:billing_app/features/orders/domain/entities/sale_order.dart';
import 'package:billing_app/features/product/domain/entities/product.dart';
import 'package:billing_app/features/shop/domain/entities/shop.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const shop = Shop(
    name: 'Savanna Mart',
    addressLine1: 'Moi Avenue',
    phoneNumber: '+254700000000',
    footerText: 'Asante sana!',
    currencySymbol: 'KSh',
    taxRatePercent: 16.0,
  );

  final sampleOrder = SaleOrder(
    id: 'ord-1',
    invoiceNumber: 'INV-0042',
    createdAt: DateTime(2026, 12, 24, 14, 30),
    items: const [
      OrderItem(
        productId: 'p1',
        productName: 'Tea, Black 250g',
        barcode: '1001',
        unitPrice: 120.0,
        quantity: 2,
      ),
      OrderItem(
        productId: 'p2',
        productName: 'Bread "Fresh"',
        barcode: '1002',
        unitPrice: 65.0,
        quantity: 1,
      ),
    ],
    subtotal: 305.0,
    discountAmount: 5.0,
    taxRatePercent: 16.0,
    taxAmount: 48.0,
    grandTotal: 348.0,
    paymentMethod: PaymentMethod.cash,
    amountTendered: 500.0,
    changeDue: 152.0,
    currencySymbol: 'KSh',
    cashierName: 'Amina',
  );

  test('PdfReceiptGenerator emits valid PDF bytes for KSh and non-Latin-1 rupee symbol',
      () async {
    final kshBytes = await PdfReceiptGenerator.generate(
      shop: shop,
      order: sampleOrder,
    );
    expect(kshBytes.length, greaterThan(500));
    expect(ascii.decode(kshBytes.sublist(0, 5)), '%PDF-');

    final inrBytes = await PdfReceiptGenerator.generate(
      shop: shop.copyWith(name: 'Bazaar ₹', currencySymbol: '₹'),
      order: sampleOrder.copyWith(currencySymbol: '₹'),
    );
    expect(inrBytes.length, greaterThan(500));
    expect(ascii.decode(inrBytes.sublist(0, 5)), '%PDF-');
  });

  test('ReceiptTextFormatter builds full text receipt and wa.me URI', () {
    final text = ReceiptTextFormatter.format(shop: shop, order: sampleOrder);
    expect(text, contains('*Savanna Mart*'));
    expect(text, contains('Invoice: INV-0042'));
    expect(text, contains('Cashier: Amina'));
    expect(text, contains('2 x Tea, Black 250g'));
    expect(text, contains('*TOTAL: KSh 348.00*'));
    expect(text, contains('Asante sana!'));

    final uriWithPhone = ReceiptTextFormatter.buildWhatsAppUri(
      text: text,
      phoneNumber: '+254 700-123-456',
    );
    expect(uriWithPhone.host, 'wa.me');
    expect(uriWithPhone.path, '/254700123456');
    expect(uriWithPhone.queryParameters['text'], text);

    final uriNoPhone = ReceiptTextFormatter.buildWhatsAppUri(text: 'Hello');
    expect(uriNoPhone.path, '/');
    expect(uriNoPhone.queryParameters['text'], 'Hello');
  });

  test('CsvCodec encodes sales orders and escapes commas/quotes', () {
    final csv = CsvCodec.encodeSalesOrders([sampleOrder]);
    final rows = CsvCodec.parseCsv(csv);
    expect(rows.length, 2);
    expect(rows.first.first, 'Invoice Number');
    expect(rows[1][0], 'INV-0042');
    expect(rows[1][2], 'Amina');
    expect(rows[1][5], contains('2x Tea, Black 250g'));
    expect(rows[1][5], contains('1x Bread "Fresh"'));
    expect(rows[1][10], '348.00');
  });

  test('CsvCodec encodes/decodes products preserving existing ids and validates rows',
      () {
    const existing = [
      Product(
        id: 'existing-id-1',
        name: 'Tea, Black 250g',
        barcode: '1001',
        price: 120.0,
        stock: 10,
        category: 'Beverages',
        lowStockThreshold: 4,
      ),
      Product(
        id: 'existing-id-2',
        name: 'Bread "Fresh"',
        barcode: '1002',
        price: 65.0,
        stock: 20,
        category: 'Bakery',
        lowStockThreshold: 6,
      ),
    ];

    final encoded = CsvCodec.encodeProducts(existing);
    final decoded = CsvCodec.decodeProductsCsv(
      '$encoded\nSugar 1kg,1003,Groceries,180.50,30,5',
      existingProducts: existing,
    );

    expect(decoded.length, 3);
    expect(decoded[0].id, 'existing-id-1');
    expect(decoded[0].name, 'Tea, Black 250g');
    expect(decoded[1].id, 'existing-id-2');
    expect(decoded[1].name, 'Bread "Fresh"');
    expect(decoded[2].barcode, '1003');
    expect(decoded[2].price, 180.5);
    expect(decoded[2].stock, 30);

    expect(
      () => CsvCodec.decodeProductsCsv(
        'Name,Barcode,Price\nBadItem,999,not-a-number',
        existingProducts: const [],
      ),
      throwsA(isA<FormatException>()),
    );
  });
}
