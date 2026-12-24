import 'package:fpdart/fpdart.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import '../../../../core/data/hive_database.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/utils/printer_helper.dart';
import '../../../orders/domain/entities/sale_order.dart';
import '../../../shop/domain/entities/shop.dart';
import '../../domain/repositories/printer_repository.dart';

class PrinterRepositoryImpl implements PrinterRepository {
  final PrinterHelper _printerHelper = PrinterHelper();

  @override
  bool get isConnected => _printerHelper.isConnected;

  @override
  Future<List<BluetoothInfo>> scanDevices() async {
    if (await _printerHelper.checkPermission()) {
      return await _printerHelper.getBondedDevices();
    }
    throw Exception('Bluetooth permission denied');
  }

  @override
  Future<bool> connect(String macAddress) async {
    return await _printerHelper.connect(macAddress);
  }

  @override
  Future<bool> disconnect() async {
    return await _printerHelper.disconnect();
  }

  @override
  String? getSavedPrinterMac() {
    return HiveDatabase.settingsBox.get('printer_mac');
  }

  @override
  String? getSavedPrinterName() {
    return HiveDatabase.settingsBox.get('printer_name');
  }

  @override
  Future<void> savePrinterData(String mac, String name) async {
    await HiveDatabase.settingsBox.put('printer_mac', mac);
    await HiveDatabase.settingsBox.put('printer_name', name);
  }

  @override
  Future<void> clearPrinterData() async {
    await HiveDatabase.settingsBox.delete('printer_mac');
    await HiveDatabase.settingsBox.delete('printer_name');
  }

  @override
  Future<void> testPrint(String shopName) async {
    await _printerHelper
        .printText("Test Print\n\n$shopName\n\n----------------\n\n");
  }

  @override
  Future<Either<Failure, void>> printOrderReceipt({
    required Shop shop,
    required SaleOrder order,
  }) async {
    try {
      if (!_printerHelper.isConnected) {
        final savedMac = getSavedPrinterMac();
        if (savedMac == null || savedMac.isEmpty) {
          return const Left(
            CacheFailure('Printer not connected & no saved printer found!'),
          );
        }
        final connected = await _printerHelper.connect(savedMac);
        if (!connected) {
          return const Left(
            CacheFailure('Failed to auto-connect to saved printer!'),
          );
        }
      }

      final items = order.items
          .map((item) => {
                'name': item.productName,
                'qty': item.quantity,
                'price': item.unitPrice,
                'total': item.total,
              })
          .toList();

      await _printerHelper.printReceipt(
        shopName: shop.name,
        address1: shop.addressLine1,
        address2: shop.addressLine2,
        phone: shop.phoneNumber,
        items: items,
        total: order.grandTotal,
        footer: shop.footerText,
        invoiceNumber: order.invoiceNumber,
        timestamp: order.createdAt,
        subtotal: order.subtotal,
        discountAmount: order.discountAmount,
        taxRatePercent: order.taxRatePercent,
        taxAmount: order.taxAmount,
        paymentMethod: order.paymentMethod.label,
        cashierName: order.cashierName,
        amountTendered: order.amountTendered,
        changeDue: order.changeDue,
        currencySymbol: order.currencySymbol,
      );

      return const Right(null);
    } catch (e) {
      return Left(CacheFailure('Print failed: $e'));
    }
  }
}
