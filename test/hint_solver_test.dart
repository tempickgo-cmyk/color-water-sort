import 'package:color_water_sort/models/bottle_model.dart';
import 'package:color_water_sort/utils/hint_solver.dart';
import 'package:color_water_sort/utils/level_generator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('힌트 경로를 따라가면 레벨 1~150이 모두 풀림 (얼음·자물쇠·보스 포함)', () {
    for (int level = 1; level <= 150; level++) {
      final bottles = LevelGenerator.generateLevel(level);
      final path = HintSolver.solveInput(SolveInput.of(bottles));
      expect(path, isNotEmpty, reason: 'level $level');
      for (int k = 0; k < path.length; k += 2) {
        final to = bottles[path[k + 1]];
        expect(bottles[path[k]].pourInto(to), greaterThan(0), reason: 'level $level move $k');
        if (to.isCompleted) BottleModel.onBottleCompleted(bottles, to.topColor!);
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

  test('얼음 병: 다른 병이 완성될 때마다 한 겹씩 녹고, 녹기 전엔 붓지도 받지도 못함', () {
    final ice = BottleModel(layers: [1, 1, 1], frozen: 2);
    final a = BottleModel(layers: [0, 0, 0]);
    final b = BottleModel(layers: [0]);
    final c = BottleModel(layers: [1]);
    expect(c.canPourInto(ice), isFalse);
    expect(ice.canPourInto(c), isFalse);
    b.pourInto(a);
    expect(a.isCompleted, isTrue);
    expect(BottleModel.onBottleCompleted([ice, a, b, c], 0), isEmpty);
    expect(ice.frozen, 1);
    // 한 번 더 완성되면 다 녹음
    final d = BottleModel(layers: [2, 2, 2, 2]);
    expect(BottleModel.onBottleCompleted([ice, a, b, c, d], 2), [(0, true)]);
    expect(ice.blocked, isFalse);
    expect(c.canPourInto(ice), isTrue);
  });

  test('자물쇠 병: 그 색 병이 완성되면 열림, 풀이기는 얼음·자물쇠를 지켜서 풂', () {
    final locked = BottleModel(layers: [1, 1, 1], lockColor: 0);
    final others = [
      BottleModel(layers: [0, 0, 0, 1]),
      BottleModel(layers: [0]),
      BottleModel(layers: []),
    ];
    final board = [locked, ...others];
    final path = HintSolver.solveInput(SolveInput.of(board));
    expect(path, isNotEmpty);
    for (int k = 0; k < path.length; k += 2) {
      final to = board[path[k + 1]];
      expect(board[path[k]].pourInto(to), greaterThan(0));
      if (to.isCompleted) BottleModel.onBottleCompleted(board, to.topColor!);
    }
    expect(locked.lockColor, -1);
    expect(board.every((b) => b.isEmpty || b.isCompleted), isTrue);
    // 열쇠 색이 아예 없으면 못 풂
    final impossible = [
      BottleModel(layers: [1, 1, 1], lockColor: 5),
      BottleModel(layers: [1]),
      BottleModel(layers: []),
    ];
    expect(HintSolver.solvable(SolveInput.of(impossible)), isFalse);
  });
}
