import 'package:intl/intl.dart';

class CurrencyFormatter {
  final String locale;
  final String symbol;
  final int decimalDigits;

  const CurrencyFormatter({
    this.locale = 'en_US',
    this.symbol = '\$',
    this.decimalDigits = 2,
  });

  // Presets
  static const usd = CurrencyFormatter();
  static const idr = CurrencyFormatter(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );
  static const eur = CurrencyFormatter(
    locale: 'de_DE',
    symbol: '€',
    decimalDigits: 2,
  );

  NumberFormat get _format => NumberFormat.currency(
    locale: locale,
    symbol: symbol,
    decimalDigits: decimalDigits,
  );

  /// 1234.5 -> "$1,234.50"
  String format(num value) => _format.format(value);

  /// "$1,234.50" -> 1234.5 (returns null if it can't be parsed)
  num? tryParse(String text) {
    try {
      return _format.parse(text);
    } catch (_) {
      return null;
    }
  }

  /// 1500000 -> "1.5M" (compact form for tight UI)
  String compact(num value) => NumberFormat.compactCurrency(
    locale: locale,
    symbol: symbol,
    decimalDigits: 1,
  ).format(value);
}
