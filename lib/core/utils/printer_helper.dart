import 'package:intl/intl.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:permission_handler/permission_handler.dart';
import 'currency_formatter.dart';

class EscPos {
  static const List<int> init = [0x1B, 0x40];
  static const List<int> alignCenter = [0x1B, 0x61, 0x01];
  static const List<int> alignLeft = [0x1B, 0x61, 0x00];
  static const List<int> alignRight = [0x1B, 0x61, 0x02];
  static const List<int> boldOn = [0x1B, 0x45, 0x01];
  static const List<int> boldOff = [0x1B, 0x45, 0x00];
  static const List<int> textNormal = [0x1D, 0x21, 0x00];
  static const List<int> textLarge = [0x1D, 0x21, 0x11];
  static const List<int> lineFeed = [0x0A];
}

class PrinterHelper {
  // Singleton
  static final PrinterHelper _instance = PrinterHelper._internal();
  factory PrinterHelper() => _instance;
  PrinterHelper._internal();

  bool _isConnected = false;
  bool get isConnected => _isConnected;

  Future<bool> checkPermission() async {
    // Request Bluetooth and Location permissions
    // Android 12+ needs BLUETOOTH_SCAN, BLUETOOTH_CONNECT
    // Older Android needs BLUETOOTH, BLUETOOTH_ADMIN, ACCESS_FINE_LOCATION

    Map<Permission, PermissionStatus> statuses = await [
      Permission.bluetooth,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.location,
    ].request();

    return statuses.values.every((status) => status.isGranted);
  }

  Future<List<BluetoothInfo>> getBondedDevices() async {
    try {
      final List<BluetoothInfo> list =
          await PrintBluetoothThermal.pairedBluetooths;
      return list;
    } catch (e) {
      return [];
    }
  }

  Future<bool> connect(String macAddress) async {
    try {
      final bool result =
          await PrintBluetoothThermal.connect(macPrinterAddress: macAddress);
      _isConnected = result;
      return result;
    } catch (e) {
      _isConnected = false;
      return false;
    }
  }

  Future<bool> disconnect() async {
    try {
      final bool result = await PrintBluetoothThermal.disconnect;
      _isConnected =
          !result; // If disconnected successfully, isConnected is false
      return result;
    } catch (e) {
      return false;
    }
  }

  Future<void> printText(String text) async {
    if (!_isConnected) return;

    final bool connectionStatus = await PrintBluetoothThermal.connectionStatus;
    if (connectionStatus) {
      List<int> bytes = _textToBytes(text);
      await PrintBluetoothThermal.writeBytes(bytes);
    }
  }

  Future<void> printReceipt({
    required String shopName,
    required String address1,
    required String address2,
    required String phone,
    required List<Map<String, dynamic>> items, // Name, Qty, Price, Total
    required double total,
    required String footer,
    String? invoiceNumber,
    DateTime? timestamp,
    double? subtotal,
    double discountAmount = 0.0,
    double taxRatePercent = 0.0,
    double taxAmount = 0.0,
    String? paymentMethod,
    String? cashierName,
    double amountTendered = 0.0,
    double changeDue = 0.0,
    String currencySymbol = '₹',
  }) async {
    if (!_isConnected) return;

    String money(double value) =>
        CurrencyFormatter.asciiForReceipt(value, symbol: currencySymbol);

    List<int> bytes = [];

    // Init
    bytes += EscPos.init;

    // Shop Name (Center, Bold, Large)
    bytes += EscPos.alignCenter;
    bytes += EscPos.boldOn;
    bytes += EscPos.textLarge;
    bytes += _textToBytes(shopName);
    bytes += EscPos.lineFeed;

    // Address & Phone (Normal, Center)
    bytes += EscPos.textNormal;
    bytes += EscPos.boldOff;
    if (address1.isNotEmpty) {
      bytes += _textToBytes(address1);
      bytes += EscPos.lineFeed;
    }
    if (address2.isNotEmpty) {
      bytes += _textToBytes(address2);
      bytes += EscPos.lineFeed;
    }
    if (phone.isNotEmpty) {
      bytes += _textToBytes(phone);
      bytes += EscPos.lineFeed;
    }

    // Invoice, Cashier, Payment Method, Date and Time
    if (invoiceNumber != null && invoiceNumber.isNotEmpty) {
      bytes += _textToBytes('Invoice: $invoiceNumber');
      bytes += EscPos.lineFeed;
    }
    if (cashierName != null && cashierName.isNotEmpty) {
      bytes += _textToBytes('Cashier: $cashierName');
      bytes += EscPos.lineFeed;
    }
    if (paymentMethod != null && paymentMethod.isNotEmpty) {
      bytes += _textToBytes('Payment: $paymentMethod');
      bytes += EscPos.lineFeed;
    }
    String formattedDate = DateFormat('dd-MM-yyyy hh:mm a')
        .format(timestamp ?? DateTime.now());
    bytes += _textToBytes(formattedDate);
    bytes += EscPos.lineFeed;

    bytes += _textToBytes('--------------------------------');
    bytes += EscPos.lineFeed;

    // Header (Align Left)
    bytes += EscPos.alignLeft;
    bytes += _textToBytes('Item            Price    Total');
    bytes += EscPos.lineFeed;
    bytes += _textToBytes('--------------------------------');
    bytes += EscPos.lineFeed;

    // Items
    for (var item in items) {
      String name = item['name'].toString();
      String qty = item['qty'].toString();
      final priceVal = (item['price'] as num?)?.toDouble() ?? 0.0;
      final totalVal = (item['total'] as num?)?.toDouble() ?? 0.0;
      String price = priceVal.toStringAsFixed(2);
      String totalItem = totalVal.toStringAsFixed(2);

      String prefix = '${qty}x $name';
      if (prefix.length > 15) prefix = prefix.substring(0, 15);

      String line = prefix.padRight(16) + price.padRight(9) + totalItem;
      bytes += _textToBytes(line);
      bytes += EscPos.lineFeed;
    }

    bytes += _textToBytes('--------------------------------');
    bytes += EscPos.lineFeed;

    // Totals Breakdown (Align Right)
    bytes += EscPos.alignRight;
    if (subtotal != null && (discountAmount > 0 || taxAmount > 0)) {
      bytes += _textToBytes('Subtotal: ${money(subtotal)}');
      bytes += EscPos.lineFeed;
    }
    if (discountAmount > 0) {
      bytes += _textToBytes('Discount: -${money(discountAmount)}');
      bytes += EscPos.lineFeed;
    }
    if (taxAmount > 0) {
      final rateLabel = taxRatePercent == taxRatePercent.truncateToDouble()
          ? taxRatePercent.toInt().toString()
          : taxRatePercent.toString();
      bytes += _textToBytes('Tax ($rateLabel%): ${money(taxAmount)}');
      bytes += EscPos.lineFeed;
    }

    bytes += EscPos.boldOn;
    bytes += _textToBytes('TOTAL: ${money(total)}');
    bytes += EscPos.lineFeed;
    bytes += EscPos.boldOff;

    if (amountTendered > 0) {
      bytes += _textToBytes('Tendered: ${money(amountTendered)}');
      bytes += EscPos.lineFeed;
      bytes += _textToBytes('Change: ${money(changeDue)}');
      bytes += EscPos.lineFeed;
    }
    bytes += EscPos.lineFeed;

    // Footer (Center)
    if (footer.isNotEmpty) {
      bytes += EscPos.alignCenter;
      bytes += _textToBytes(footer);
      bytes += EscPos.lineFeed;
    }
    bytes += EscPos.lineFeed;
    bytes += EscPos.lineFeed;
    bytes += EscPos.lineFeed;

    await PrintBluetoothThermal.writeBytes(bytes);
  }

  List<int> _textToBytes(String text) {
    // Strip non-ASCII chars to avoid garbled thermal output
    return text.codeUnits.map((unit) => unit <= 127 ? unit : 63).toList();
  }
}
