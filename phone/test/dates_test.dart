import 'package:flutter_test/flutter_test.dart';
import 'package:phone/domain/dates.dart';

void main() {
  test('weekStart', () {
    expect(weekStart('2026-12-02'), '2026-11-28');
    expect(weekStart('2026-11-28'), '2026-11-28');
    expect(weekStart('2026-12-04'), '2026-11-28');
  });
  test('addMonths and addDays', () {
    expect(addMonths('2026-01-31', 1), '2026-02-28');
    expect(addDays('2026-12-31', 1), '2027-01-01');
  });
  test('nextFriday', () {
    expect(nextFriday('2026-12-01'), '2026-12-04');
    expect(nextFriday('2026-12-04'), '2026-12-11');
  });
  test('b36', () {
    // node -e "console.log((1795241732000).toString(36))"
    expect(b36(1795241732000), 'mwq0kpsw');
  });
}
