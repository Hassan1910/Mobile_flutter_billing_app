import 'package:fpdart/fpdart.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import '../../../../core/error/failure.dart';
import '../../../orders/domain/entities/sale_order.dart';
import '../../../shop/domain/entities/shop.dart';

abstract class PrinterRepository {
  bool get isConnected;
  Future<List<BluetoothInfo>> scanDevices();
  Future<bool> connect(String macAddress);
  Future<bool> disconnect();
  String? getSavedPrinterMac();
  String? getSavedPrinterName();
  Future<void> savePrinterData(String mac, String name);
  Future<void> clearPrinterData();
  Future<void> testPrint(String shopName);
  Future<Either<Failure, void>> printOrderReceipt({
    required Shop shop,
    required SaleOrder order,
  });
}
