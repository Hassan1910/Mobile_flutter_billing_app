import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../features/orders/domain/entities/sale_order.dart';
import '../../features/product/domain/entities/product.dart';

class CsvCodec {
  CsvCodec._();

  static String _escapeCell(Object? value) {
    final raw = (value ?? '').toString();
    if (raw.contains(',') ||
        raw.contains('"') ||
        raw.contains('\n') ||
        raw.contains('\r')) {
      return '"${raw.replaceAll('"', '""')}"';
    }
    return raw;
  }

  static String _encodeRow(List<Object?> cells) {
    return cells.map(_escapeCell).join(',');
  }

  static List<List<String>> parseCsv(String input) {
    var content = input;
    if (content.startsWith('\uFEFF')) {
      content = content.substring(1);
    }

    final rows = <List<String>>[];
    final currentRow = <String>[];
    final currentField = StringBuffer();
    bool inQuotes = false;

    for (int i = 0; i < content.length; i++) {
      final char = content[i];

      if (inQuotes) {
        if (char == '"') {
          final isEscapedQuote =
              i + 1 < content.length && content[i + 1] == '"';
          if (isEscapedQuote) {
            currentField.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          currentField.write(char);
        }
      } else {
        if (char == '"') {
          inQuotes = true;
        } else if (char == ',') {
          currentRow.add(currentField.toString());
          currentField.clear();
        } else if (char == '\r') {
          currentRow.add(currentField.toString());
          currentField.clear();
          rows.add(List<String>.from(currentRow));
          currentRow.clear();
          if (i + 1 < content.length && content[i + 1] == '\n') {
            i++;
          }
        } else if (char == '\n') {
          currentRow.add(currentField.toString());
          currentField.clear();
          rows.add(List<String>.from(currentRow));
          currentRow.clear();
        } else {
          currentField.write(char);
        }
      }
    }

    if (inQuotes) {
      throw const FormatException('Unclosed quote in CSV input.');
    }

    if (currentField.isNotEmpty || currentRow.isNotEmpty) {
      currentRow.add(currentField.toString());
      rows.add(List<String>.from(currentRow));
    }

    return rows
        .where((row) => row.any((cell) => cell.trim().isNotEmpty))
        .toList();
  }

  static String encodeSalesOrders(List<SaleOrder> orders) {
    final dateFmt = DateFormat('yyyy-MM-dd HH:mm:ss');
    final lines = <String>[
      _encodeRow([
        'Invoice Number',
        'Date',
        'Cashier',
        'Payment Method',
        'Item Count',
        'Items',
        'Subtotal',
        'Discount',
        'Tax Rate %',
        'Tax Amount',
        'Grand Total',
        'Amount Tendered',
        'Change Due',
        'Currency',
      ]),
    ];

    for (final order in orders) {
      final itemsSummary = order.items
          .map((item) => '${item.quantity}x ${item.productName}')
          .join('; ');
      lines.add(_encodeRow([
        order.invoiceNumber,
        dateFmt.format(order.createdAt),
        order.cashierName,
        order.paymentMethod.label,
        order.totalItemCount,
        itemsSummary,
        order.subtotal.toStringAsFixed(2),
        order.discountAmount.toStringAsFixed(2),
        order.taxRatePercent.toStringAsFixed(2),
        order.taxAmount.toStringAsFixed(2),
        order.grandTotal.toStringAsFixed(2),
        order.amountTendered.toStringAsFixed(2),
        order.changeDue.toStringAsFixed(2),
        order.currencySymbol,
      ]));
    }

    return lines.join('\n');
  }

  static String encodeProducts(List<Product> products) {
    final lines = <String>[
      _encodeRow([
        'Name',
        'Barcode',
        'Category',
        'Price',
        'Stock',
        'LowStockThreshold',
      ]),
    ];

    for (final product in products) {
      lines.add(_encodeRow([
        product.name,
        product.barcode,
        product.category,
        product.price.toStringAsFixed(2),
        product.stock,
        product.lowStockThreshold,
      ]));
    }

    return lines.join('\n');
  }

  static List<Product> decodeProductsCsv(
    String csvContent, {
    required List<Product> existingProducts,
    Uuid? uuid,
  }) {
    final idGen = uuid ?? const Uuid();
    final rows = parseCsv(csvContent.trim());
    if (rows.isEmpty) {
      throw const FormatException('CSV input is empty.');
    }

    final existingByBarcode = <String, Product>{
      for (final product in existingProducts) product.barcode: product,
    };

    int nameIdx = 0;
    int barcodeIdx = 1;
    int? categoryIdx;
    int priceIdx = 2;
    int? stockIdx;
    int? thresholdIdx;
    int startRow = 0;

    final firstRow = rows.first;
    final hasHeader = firstRow.length >= 4
        ? double.tryParse(firstRow[3].trim()) == null &&
            double.tryParse(firstRow[2].trim()) == null
        : (firstRow.length >= 3 && double.tryParse(firstRow[2].trim()) == null);

    if (hasHeader) {
      startRow = 1;
      final normalized =
          firstRow.map((cell) => cell.trim().toLowerCase().replaceAll(' ', '')).toList();
      final headerNameIdx = normalized.indexOf('name');
      final headerBarcodeIdx = normalized.indexOf('barcode');
      final headerCategoryIdx = normalized.indexOf('category');
      final headerPriceIdx = normalized.indexOf('price');
      final headerStockIdx = normalized.indexOf('stock');
      final headerThresholdIdx = normalized.indexOf('lowstockthreshold');

      if (headerNameIdx >= 0 && headerBarcodeIdx >= 0 && headerPriceIdx >= 0) {
        nameIdx = headerNameIdx;
        barcodeIdx = headerBarcodeIdx;
        priceIdx = headerPriceIdx;
        categoryIdx = headerCategoryIdx >= 0 ? headerCategoryIdx : null;
        stockIdx = headerStockIdx >= 0 ? headerStockIdx : null;
        thresholdIdx = headerThresholdIdx >= 0 ? headerThresholdIdx : null;
      } else if (firstRow.length >= 4) {
        nameIdx = 0;
        barcodeIdx = 1;
        categoryIdx = 2;
        priceIdx = 3;
        stockIdx = firstRow.length >= 5 ? 4 : null;
        thresholdIdx = firstRow.length >= 6 ? 5 : null;
      }
    } else if (firstRow.length >= 4) {
      nameIdx = 0;
      barcodeIdx = 1;
      categoryIdx = 2;
      priceIdx = 3;
      stockIdx = firstRow.length >= 5 ? 4 : null;
      thresholdIdx = firstRow.length >= 6 ? 5 : null;
    }

    if (startRow >= rows.length) {
      throw const FormatException('CSV must contain at least one product row.');
    }

    final result = <Product>[];
    for (int i = startRow; i < rows.length; i++) {
      final row = rows[i];
      final lineNumber = i + 1;

      if (row.length <= priceIdx ||
          row.length <= nameIdx ||
          row.length <= barcodeIdx) {
        throw FormatException(
          'Line $lineNumber has too few columns (expected name, barcode, price).',
        );
      }

      final name = row[nameIdx].trim();
      final barcode = row[barcodeIdx].trim();
      final priceRaw = row[priceIdx].trim();

      if (name.isEmpty) {
        throw FormatException('Line $lineNumber: product name cannot be empty.');
      }
      if (barcode.isEmpty) {
        throw FormatException('Line $lineNumber: barcode cannot be empty.');
      }

      final price = double.tryParse(priceRaw);
      if (price == null || price < 0) {
        throw FormatException(
          'Line $lineNumber: invalid price "$priceRaw".',
        );
      }

      final categoryRaw =
          categoryIdx != null && categoryIdx < row.length ? row[categoryIdx].trim() : '';
      final category = categoryRaw.isEmpty ? 'General' : categoryRaw;

      int stock = 0;
      if (stockIdx != null &&
          stockIdx < row.length &&
          row[stockIdx].trim().isNotEmpty) {
        final parsedStock = int.tryParse(row[stockIdx].trim());
        if (parsedStock == null || parsedStock < 0) {
          throw FormatException(
            'Line $lineNumber: invalid stock "${row[stockIdx].trim()}".',
          );
        }
        stock = parsedStock;
      }

      int threshold = 5;
      if (thresholdIdx != null &&
          thresholdIdx < row.length &&
          row[thresholdIdx].trim().isNotEmpty) {
        final parsedThreshold = int.tryParse(row[thresholdIdx].trim());
        if (parsedThreshold == null || parsedThreshold < 0) {
          throw FormatException(
            'Line $lineNumber: invalid low stock threshold "${row[thresholdIdx].trim()}".',
          );
        }
        threshold = parsedThreshold;
      }

      final existing = existingByBarcode[barcode];
      result.add(
        Product(
          id: existing?.id ?? idGen.v4(),
          name: name,
          barcode: barcode,
          price: price,
          stock: stock,
          category: category,
          lowStockThreshold: threshold,
        ),
      );
    }

    return result;
  }
}
