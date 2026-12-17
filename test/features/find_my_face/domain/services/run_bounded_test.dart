import 'package:beige/features/find_my_face/domain/services/run_bounded.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<int> maxConcurrency(int items, int limit) async {
    var active = 0;
    var peak = 0;
    await runBounded(List.generate(items, (i) => i), limit, (_) async {
      active++;
      peak = active > peak ? active : peak;
      await Future<void>.delayed(Duration.zero);
      active--;
    });
    return peak;
  }

  test('processes every item exactly once', () async {
    final seen = <int>[];
    await runBounded([1, 2, 3, 4, 5], 2, (i) async => seen.add(i));
    expect(seen..sort(), [1, 2, 3, 4, 5]);
  });

  test('never exceeds the limit', () async {
    expect(await maxConcurrency(10, 4), 4);
    expect(await maxConcurrency(2, 4), 2);
  });

  test('empty input completes; limit < 1 treated as 1', () async {
    await runBounded(<int>[], 4, (_) async => fail('should not run'));
    expect(await maxConcurrency(3, 0), 1);
  });
}
