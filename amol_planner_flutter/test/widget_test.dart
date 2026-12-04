import 'package:flutter_test/flutter_test.dart';
import 'package:amol_planner/domain/models.dart';

void main() {
  test('sortCalTasks orders timed tasks chronologically', () {
    final sorted = sortCalTasks([
      CalTask(u: '1', t: 'Untimed'),
      CalTask(u: '2', t: 'Afternoon', tm: '14:30'),
      CalTask(u: '3', t: 'Fajr', tm: '05:15'),
    ]);
    expect(sorted.map((e) => e.u).toList(), ['3', '2', '1']);
  });
}
