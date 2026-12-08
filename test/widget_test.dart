import 'package:flutter_test/flutter_test.dart';
import 'package:kasirin/core/utils/formatters.dart';

void main() {
  test('rupiah formatting', () {
    expect(Fmt.rp(15000), 'Rp15.000');
    expect(Fmt.rp(-500), 'Rp-500');
  });

  test('ean13 checksum', () {
    final String code = Fmt.generateEan13('demo');
    expect(code.length, 13);
    expect(Fmt.isValidEan13(code), isTrue);
  });

  test('invoice format', () {
    expect(Fmt.invoice(DateTime(2026, 12, 9), 12), 'TRX-20261209-012');
  });
}
