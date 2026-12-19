import 'package:nepali_date_picker/nepali_date_picker.dart' as nepali;

/// Checks on OCR text of a payment receipt: receiver, age and transaction id.
class ReceiptValidator {
  static const maxAgeDays = 3;
  static const terminalId = '2222140021850435';

  static const _months = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };

  /// [text] must be lower-cased OCR text.
  static bool hasReceiver(String text) {
    final compact = text.replaceAll(RegExp(r'\s+'), ' ');
    final digits = text.replaceAll(RegExp(r'\D'), '');
    return compact.contains('krishi kranti') ||
        compact.contains('krishikranti') ||
        digits.contains(terminalId);
  }

  /// Returns the newest plausible date found in the text, or null.
  static DateTime? findDate(String text, {DateTime? now}) {
    now ??= DateTime.now();
    final found = <DateTime>[];

    void add(int y, int m, int d) {
      if (m < 1 || m > 12 || d < 1 || d > 32) return;
      try {
        if (y >= 2070 && y <= 2100) {
          // Bikram Sambat date
          found.add(nepali.NepaliDateTime(y, m, d).toDateTime());
        } else if (y >= 2000 && y <= 2100) {
          found.add(DateTime(y, m, d));
        }
      } catch (_) {}
    }

    for (final m in RegExp(
      r'(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})',
    ).allMatches(text)) {
      add(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
    }
    for (final m in RegExp(
      r'(\d{1,2})[-/.](\d{1,2})[-/.](\d{4})',
    ).allMatches(text)) {
      add(int.parse(m[3]!), int.parse(m[2]!), int.parse(m[1]!));
    }
    for (final m in RegExp(
      r'(\d{1,2})(?:st|nd|rd|th)?[\s-]+([a-z]{3})[a-z]*[\s,.-]+(\d{4})',
    ).allMatches(text)) {
      final mo = _months[m[2]!];
      if (mo != null) add(int.parse(m[3]!), mo, int.parse(m[1]!));
    }
    for (final m in RegExp(
      r'([a-z]{3})[a-z]*\.?\s+(\d{1,2})(?:st|nd|rd|th)?,?\s+(\d{4})',
    ).allMatches(text)) {
      final mo = _months[m[1]!];
      if (mo != null) add(int.parse(m[3]!), mo, int.parse(m[2]!));
    }

    final valid = found.where(
      (d) => !d.isAfter(now!.add(const Duration(days: 1))),
    );
    if (valid.isEmpty) return null;
    return valid.reduce((a, b) => a.isAfter(b) ? a : b);
  }

  static bool isRecent(DateTime date, {DateTime? now}) {
    now ??= DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final age = today
        .difference(DateTime(date.year, date.month, date.day))
        .inDays;
    return age <= maxAgeDays;
  }

  /// Checks for an exact accepted amount, allowing OCR whitespace in decimals.
  static bool hasValidAmount(String text, List<int> validAmounts) {
    if (validAmounts.isEmpty) return false;

    final amounts = validAmounts
        .map((amount) => RegExp.escape(amount.toString()))
        .join('|');
    return RegExp('(?<![0-9])(?:$amounts)(?![0-9])').hasMatch(text);
  }

  /// Extracts the transaction / reference id, or null when none is found.
  static String? findTransactionId(String text) {
    final labelled = RegExp(
      r'(?:transaction|txn|trans|reference|ref|receipt|voucher|trace|invoice|utr|rrn)'
      r'\s*(?:id|no|number|code|#)?\s*[:.\-#]?\s*([a-z0-9][a-z0-9\-]{5,})',
    );
    for (final m in labelled.allMatches(text)) {
      final id = m[1]!.replaceAll('-', '');
      // must contain a digit so words like "successful" are not taken as ids
      if (RegExp(r'\d').hasMatch(id) && id != terminalId) return id;
    }
    // fallback: a long standalone digit run that is not the terminal id
    for (final m in RegExp(r'(?<!\d)(\d{9,20})(?!\d)').allMatches(text)) {
      if (m[1] != terminalId) return m[1];
    }
    return null;
  }
}
