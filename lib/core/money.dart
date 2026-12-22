import 'package:intl/intl.dart';

/// Precise integer minor-unit (paisa/cents) money helper.
/// 100 minor units = 1 major unit. Avoids IEEE-754 floating-point drift.
class Money {
  static const Map<String, String> symbols = {
    'PKR': 'Rs',
    'USD': '\$',
    'EUR': '€',
    'GBP': '£',
    'AED': 'AED',
  };

  /// Approximate display rates to base PKR for consolidated net-worth estimates.
  static const Map<String, double> approxRatesToPkr = {
    'PKR': 1.0,
    'USD': 278.0,
    'EUR': 300.0,
    'GBP': 352.0,
    'AED': 75.7,
  };

  static int fromMajor(num major) => (major * 100).round();

  static double toMajor(int minor) => minor / 100.0;

  /// Parses user input like "1,250.50" or "500" into integer minor units.
  static int parseInput(String raw) {
    final cleaned = raw.replaceAll(',', '').trim();
    if (cleaned.isEmpty) return 0;
    final negative = cleaned.startsWith('-');
    final unsigned = negative ? cleaned.substring(1) : cleaned;
    final parts = unsigned.split('.');
    if (parts.length > 2) return 0;
    final whole = int.tryParse(parts[0].isEmpty ? '0' : parts[0]);
    if (whole == null) return 0;
    var frac = 0;
    if (parts.length == 2) {
      final f = parts[1].padRight(2, '0').substring(0, 2);
      final parsedFrac = int.tryParse(f);
      if (parsedFrac == null) return 0;
      frac = parsedFrac;
    }
    final result = whole * 100 + frac;
    return negative ? -result : result;
  }

  static String format(
    int minor, {
    String currency = 'PKR',
    bool showDecimals = false,
  }) {
    final symbol = symbols[currency] ?? currency;
    final absMinor = minor.abs();
    final whole = absMinor ~/ 100;
    final frac = absMinor % 100;
    final sign = minor < 0 ? '-' : '';
    final formattedWhole = NumberFormat('#,##0').format(whole);
    if (showDecimals || frac != 0) {
      final fracStr = frac.toString().padLeft(2, '0');
      return '$sign$symbol $formattedWhole.$fracStr';
    }
    return '$sign$symbol $formattedWhole';
  }

  static int convertToPkrEstimate(int minor, String currency) {
    if (currency == 'PKR') return minor;
    final rate = approxRatesToPkr[currency] ?? 1.0;
    return (minor * rate).round();
  }
}

