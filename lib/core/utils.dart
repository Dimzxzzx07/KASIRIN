import 'dart:math';

/// Currency & formatting helpers (Indonesian Rupiah).
String rp(num v, {bool symbol = true}) {
  final s = v.toStringAsFixed(0).replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.');
  return symbol ? 'Rp $s' : s;
}

String numId(num v) =>
    v.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.');

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

const _days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

String two(int n) => n.toString().padLeft(2, '0');

String fmtDate(DateTime d) => '${two(d.day)} ${_months[d.month - 1]} ${d.year}';
String fmtTime(DateTime d) => '${two(d.hour)}:${two(d.minute)}';
String fmtDateTime(DateTime d) => '${fmtDate(d)} ${fmtTime(d)}';
String dayName(DateTime d) => _days[d.weekday - 1];
String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-${two(d.day)}';

DateTime parseKey(String k) {
  final p = k.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

String genInvoice() {
  final n = DateTime.now();
  final r = Random().nextInt(9999).toString().padLeft(4, '0');
  return 'INV${n.year}${two(n.month)}${two(n.day)}-$r';
}

String genCode(String prefix) {
  final n = DateTime.now();
  final r = Random().nextInt(999).toString().padLeft(3, '0');
  return '$prefix${n.year}${two(n.month)}${two(n.day)}$r';
}

/// Internal product barcode generator (13-digit, EAN-13 compatible checksum).
String nextBarcode(int seq) {
  final base = '200${dateKey(DateTime.now()).substring(2).replaceAll('-', '')}'
      '${seq.toString().padLeft(5, '0')}';
  final digits = base.split('').map(int.parse).toList();
  int sum = 0;
  for (int i = 0; i < digits.length; i++) {
    sum += digits[i] * (i.isEven ? 1 : 3);
  }
  final check = (10 - (sum % 10)) % 10;
  return '$base$check';
}

bool isNumeric(String s) => s.isNotEmpty && double.tryParse(s) != null;
