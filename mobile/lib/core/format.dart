import 'package:intl/intl.dart';

abstract final class Fmt {
  static String eventTime(DateTime start, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(start.year, start.month, start.day);
    final diff = day.difference(today).inDays;
    final time = DateFormat.Hm().format(start);
    return switch (diff) {
      0 => 'Tonight · $time',
      1 => 'Tomorrow · $time',
      _ when diff > 1 && diff < 7 =>
        '${DateFormat.EEEE().format(start)} · $time',
      _ => '${DateFormat.MMMd().format(start)} · $time',
    };
  }

  static String price(double? amount, String? currency) {
    if (amount == null) return 'Free entry';
    if (amount == 0) return 'Free';
    final f = NumberFormat.simpleCurrency(name: currency ?? 'USD');
    // Currencies like PYG have no minor units; drop decimals when whole.
    if (amount == amount.roundToDouble()) f.maximumFractionDigits = 0;
    return 'From ${f.format(amount)}';
  }

  /// An exact amount, e.g. a ticket price or order total.
  static String money(double amount, String currency) {
    if (amount == 0) return 'Free';
    final f = NumberFormat.simpleCurrency(name: currency);
    if (amount == amount.roundToDouble()) f.maximumFractionDigits = 0;
    return f.format(amount);
  }

  static String distance(int? meters) {
    if (meters == null) return '';
    if (meters < 1000) return '$meters m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  static const weekdays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
}
