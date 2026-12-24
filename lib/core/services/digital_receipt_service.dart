import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../features/orders/domain/entities/sale_order.dart';
import '../../features/product/domain/entities/product.dart';
import '../../features/shop/domain/entities/shop.dart';
import '../utils/csv_codec.dart';
import '../utils/pdf_receipt_generator.dart';
import '../utils/receipt_text_formatter.dart';

abstract class DigitalReceiptService {
  Future<void> sharePdfReceipt({
    required Shop shop,
    required SaleOrder order,
  });

  Future<void> shareTextReceipt({
    required Shop shop,
    required SaleOrder order,
  });

  Future<bool> shareViaWhatsApp({
    required Shop shop,
    required SaleOrder order,
    String? customerPhone,
  });

  Future<void> exportSalesCsv(List<SaleOrder> orders);

  Future<void> exportProductsCsv(List<Product> products);
}

class DigitalReceiptServiceImpl implements DigitalReceiptService {
  String _safeFileName(String raw) =>
      raw.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

  @override
  Future<void> sharePdfReceipt({
    required Shop shop,
    required SaleOrder order,
  }) async {
    final bytes = await PdfReceiptGenerator.generate(shop: shop, order: order);
    final dir = await getTemporaryDirectory();
    final fileName = 'receipt_${_safeFileName(order.invoiceNumber)}.pdf';
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/pdf', name: fileName)],
        subject: 'Receipt ${order.invoiceNumber}',
        text: 'Receipt ${order.invoiceNumber} from ${shop.name}',
      ),
    );
  }

  @override
  Future<void> shareTextReceipt({
    required Shop shop,
    required SaleOrder order,
  }) async {
    final text = ReceiptTextFormatter.format(shop: shop, order: order);
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: 'Receipt ${order.invoiceNumber}',
      ),
    );
  }

  @override
  Future<bool> shareViaWhatsApp({
    required Shop shop,
    required SaleOrder order,
    String? customerPhone,
  }) async {
    final text = ReceiptTextFormatter.format(shop: shop, order: order);
    final uri = ReceiptTextFormatter.buildWhatsAppUri(
      text: text,
      phoneNumber: customerPhone,
    );

    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (launched) return true;
    } catch (_) {
      // Fall back to system share sheet below.
    }

    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: 'Receipt ${order.invoiceNumber}',
      ),
    );
    return false;
  }

  @override
  Future<void> exportSalesCsv(List<SaleOrder> orders) async {
    final csv = CsvCodec.encodeSalesOrders(orders);
    final dir = await getTemporaryDirectory();
    final fileName =
        'sales_export_${DateTime.now().millisecondsSinceEpoch}.csv';
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(csv, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv', name: fileName)],
        subject: 'Sales Export CSV',
      ),
    );
  }

  @override
  Future<void> exportProductsCsv(List<Product> products) async {
    final csv = CsvCodec.encodeProducts(products);
    final dir = await getTemporaryDirectory();
    final fileName =
        'products_export_${DateTime.now().millisecondsSinceEpoch}.csv';
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(csv, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv', name: fileName)],
        subject: 'Product Catalog Export CSV',
      ),
    );
  }
}

DigitalReceiptService resolveDigitalReceiptService(BuildContext context) {
  try {
    return RepositoryProvider.of<DigitalReceiptService>(context);
  } catch (_) {
    final sl = GetIt.instance;
    if (sl.isRegistered<DigitalReceiptService>()) {
      return sl<DigitalReceiptService>();
    }
    return DigitalReceiptServiceImpl();
  }
}
