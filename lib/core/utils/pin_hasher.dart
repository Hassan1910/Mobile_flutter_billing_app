import 'dart:convert';
import 'package:crypto/crypto.dart';

class PinHasher {
  PinHasher._();

  static const String defaultAdminPin = '1234';
  static const String _saltPrefix = 'billing_pos_pin_v1:';

  static bool isValidPin(String pin) =>
      RegExp(r'^\d{4,6}$').hasMatch(pin.trim());

  static String hash(String pin) {
    final bytes = utf8.encode('$_saltPrefix${pin.trim()}');
    return sha256.convert(bytes).toString();
  }

  static bool verify(String pin, String expectedHash) {
    return hash(pin) == expectedHash;
  }
}
