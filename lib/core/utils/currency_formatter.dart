class CurrencyFormatter {
  CurrencyFormatter._();

  static String format(double amount, {String symbol = '₹'}) {
    final trimmed = symbol.trim().isEmpty ? '₹' : symbol.trim();
    final formatted = amount.toStringAsFixed(2);
    if (_endsWithAsciiLetter(trimmed)) {
      return '$trimmed $formatted';
    }
    return '$trimmed$formatted';
  }

  static String asciiForReceipt(double amount, {String symbol = '₹'}) {
    final trimmed = symbol.trim().isEmpty ? '₹' : symbol.trim();
    final formatted = amount.toStringAsFixed(2);
    final mapped = switch (trimmed) {
      '₹' => 'Rs.',
      '€' => 'EUR ',
      '£' => 'GBP ',
      '¥' => 'JPY ',
      _ => trimmed,
    };

    final hasNonAscii = mapped.codeUnits.any((unit) => unit > 127);
    if (hasNonAscii) {
      return formatted;
    }

    if (mapped.endsWith(' ')) {
      return '$mapped$formatted';
    }
    if (_endsWithAsciiLetter(mapped)) {
      return '$mapped $formatted';
    }
    return '$mapped$formatted';
  }

  static String pdfSafe(double amount, {String symbol = '₹'}) {
    final trimmed = symbol.trim().isEmpty ? '₹' : symbol.trim();
    final formatted = amount.toStringAsFixed(2);
    final mapped = switch (trimmed) {
      '₹' => 'INR ',
      '€' => 'EUR ',
      _ => trimmed,
    };

    final hasNonLatin1 = mapped.codeUnits.any((unit) => unit > 255);
    if (hasNonLatin1) {
      return formatted;
    }

    if (mapped.endsWith(' ')) {
      return '$mapped$formatted';
    }
    if (_endsWithAsciiLetter(mapped)) {
      return '$mapped $formatted';
    }
    return '$mapped$formatted';
  }

  static bool _endsWithAsciiLetter(String value) {
    if (value.isEmpty) return false;
    final last = value.codeUnitAt(value.length - 1);
    return (last >= 65 && last <= 90) || (last >= 97 && last <= 122);
  }
}
