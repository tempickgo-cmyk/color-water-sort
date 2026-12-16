import 'package:color_water_sort/models/bottle_model.dart';
import 'package:color_water_sort/utils/hint_solver.dart';
import 'package:color_water_sort/utils/level_generator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('힌트 경로를 따라가면 레벨 1~60이 모두 풀림', () {
    for (int level = 1; level <= 150; level++) {
      final bottles = LevelGenerator.generateLevel(level);
      final path = HintSolver.solve([for (final b in bottles) List<int>.from(b.layers)]);
      expect(path, isNotEmpty, reason: 'level $level');
      for (int k = 0; k < path.length; k += 2) {
        expect(bottles[path[k]].pourInto(bottles[path[k + 1]]), greaterThan(0), reason: 'level $level move $k');
      }
      expect(bottles.every((b) => b.isEmpty || b.isCompleted), isTrue, reason: 'level $level');
    }
  });

  test('막힌 판은 빈 결과', () {
    final stuck = [
      [0, 1, 0, 1],
      [1, 0, 1, 0],
    ];
    expect(HintSolver.solve(stuck), isEmpty);
    expect(HintSolver.hasAnyMove([for (final b in stuck) BottleModel(layers: b)]), isFalse);
  });
}
