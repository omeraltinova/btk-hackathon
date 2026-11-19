import 'package:cuzdan_kocu/core/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('quiz uses ISO weeks across year boundaries', () {
    expect(istanbulIsoWeekId(DateTime.utc(2024, 1, 4, 12)), '2024-W01');
    expect(istanbulIsoWeekId(DateTime.utc(2021, 1, 1, 12)), '2020-W53');
    expect(istanbulIsoWeekId(DateTime.utc(2024, 12, 30, 12)), '2025-W01');
    expect(istanbulIsoWeekId(DateTime.utc(2026, 11, 13, 12)), '2026-W46');
  });

  test('quiz changes weeks at midnight in Istanbul', () {
    expect(istanbulIsoWeekId(DateTime.utc(2026, 11, 15, 20, 59)), '2026-W46');
    expect(istanbulIsoWeekId(DateTime.utc(2026, 11, 15, 21)), '2026-W47');
  });
}
