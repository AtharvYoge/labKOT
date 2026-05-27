import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/utils/elapsed_time_formatter.dart';

void main() {
  test('format returns seconds for short waits', () {
    expect(ElapsedTimeFormatter.format(const Duration(seconds: 45)), '45s');
  });

  test('waitingLabel prefixes Waiting', () {
    expect(
      ElapsedTimeFormatter.waitingLabel(const Duration(minutes: 2, seconds: 5)),
      'Waiting 2m 5s',
    );
  });

  test('isLongWait detects orders over threshold', () {
    expect(
      ElapsedTimeFormatter.isLongWait(const Duration(minutes: 20)),
      isTrue,
    );
    expect(
      ElapsedTimeFormatter.isLongWait(const Duration(minutes: 5)),
      isFalse,
    );
  });
}
