import 'package:flutter_test/flutter_test.dart';

import 'package:parline/core/format.dart';

import '../helpers.dart';

void main() {
  setUpAll(initFormatting);

  test('English formats', () {
    final f = Formats('en');
    expect(f.qty(1234), '1,234');
    expect(f.idr(1250000), 'IDR 1,250,000');
    expect(f.idrCompact(1250000), 'IDR 1.3M');
    expect(f.idrCompact(970000), 'IDR 970K');
    expect(f.idrCompact(2000000), 'IDR 2M');
    expect(f.pct(90.717), '90.7 %');
    expect(f.pct(null), '—');
    expect(f.date(DateTime(2026, 12)), 'Tue, 1 Dec');
  });

  test('Indonesian formats use "." for thousands and "," for decimals', () {
    final f = Formats('id');
    expect(f.qty(1234), '1.234');
    expect(f.idr(1250000), 'Rp 1.250.000');
    expect(f.idrCompact(1250000), 'Rp 1,3 jt');
    expect(f.idrCompact(81000), 'Rp 81 rb');
    expect(f.pct(90.717), '90,7 %');
    expect(f.date(DateTime(2026, 12)), 'Sel, 1 Des');
  });
}
