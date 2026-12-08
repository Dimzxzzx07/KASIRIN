import 'dart:math';

/// Formatting helpers (currency, dates, invoices, barcodes).
class Fmt {
  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];
  static const List<String> _monthsFull = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
  ];
  static const List<String> _days = [
    'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu',
  ];

  static String rp(num v) {
    final bool neg = v < 0;
    final String s = _thousand(v.round().abs());
    return 'Rp${neg ? '-' : ''}$s';
  }

  static String rpShort(num v) {
    if (v >= 1000000000) return 'Rp${(v / 1000000000).toStringAsFixed(1)} M';
    if (v >= 1000000) return 'Rp${(v / 1000000).toStringAsFixed(1)} jt';
    if (v >= 1000) return 'Rp${(v / 1000).toStringAsFixed(0)} rb';
    return rp(v);
  }

  static String _thousand(int n) =>
      n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.');

  static String num2(num v) =>
      v == v.roundToDouble() ? _thousand(v.round()) : v.toStringAsFixed(2);

  static String date(DateTime d) =>
      '${d.day} ${_months[d.month - 1]} ${d.year}';

  static String dateFull(DateTime d) =>
      '${_days[d.weekday - 1]}, ${d.day} ${_monthsFull[d.month - 1]} ${d.year}';

  static String time(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  static String dateTime(DateTime d) => '${date(d)} ${time(d)}';

  static String shortDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

  static String dayName(DateTime d) => _days[d.weekday - 1];

  static DateTime parseDate(String? s) =>
      s == null || s.isEmpty ? DateTime.now() : DateTime.tryParse(s) ?? DateTime.now();

  /// Invoice number: TRX-YYYYMMDD-### (e.g. TRX-20261209-001)
  static String invoice(DateTime d, int seq) =>
      'TRX-${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}'
      '-${seq.toString().padLeft(3, '0')}';

  /// Generate an in-store EAN-13 barcode (starts with 200) with valid checksum.
  static String generateEan13([String? seed]) {
    final Random r = Random(seed?.hashCode ?? DateTime.now().microsecondsSinceEpoch);
    String body = '200';
    for (int i = 0; i < 9; i++) {
      body += r.nextInt(10).toString();
    }
    return '$body${ean13Checksum(body)}';
  }

  /// EAN-13 checksum digit for the first 12 digits.
  static String ean13Checksum(String digits12) {
    int sum = 0;
    for (int i = 0; i < 12 && i < digits12.length; i++) {
      final int d = int.parse(digits12[i]);
      sum += (i % 2 == 0) ? d : d * 3;
    }
    return ((10 - (sum % 10)) % 10).toString();
  }

  static bool isValidEan13(String code) =>
      code.length == 13 && ean13Checksum(code.substring(0, 12)) == code.substring(12);

  static String poNumber(DateTime d, int seq) =>
      'PO-${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}-${seq.toString().padLeft(3, '0')}';

  static String two(int n) => n.toString().padLeft(2, '0');

  static String daysLeft(DateTime target) {
    final DateTime now = DateTime.now();
    final DateTime a = DateTime(now.year, now.month, now.day);
    final DateTime b = DateTime(target.year, target.month, target.day);
    final int diff = b.difference(a).inDays;
    if (diff < 0) return 'Lewat ${-diff} hari';
    if (diff == 0) return 'Hari ini';
    return '$diff hari lagi';
  }
}
