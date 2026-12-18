import 'package:color_water_sort/models/bottle_model.dart';
import 'package:color_water_sort/utils/hint_solver.dart';
import 'package:color_water_sort/utils/level_generator.dart';
import 'package:flutter_test/flutter_test.dart';

void _replay(List<BottleModel> board) {
  final path = HintSolver.solveInput(SolveInput.of(board));
  expect(path, isNotEmpty);
  for (int k = 0; k < path.length; k += 2) {
    expect(BottleModel.move(board, path[k], path[k + 1]), isNotNull);
  }
  expect(board.every((b) => b.isEmpty || b.isCompleted), isTrue);
}

void main() {
  test('커튼 병: 꼬리표 색 병이 완성되면 천이 걷히고, 그 전엔 손댈 수 없음', () {
    final curtain = BottleModel(layers: [1, 1, 1], lockColor: 0, curtain: true);
    final board = [
      curtain,
      BottleModel(layers: [0, 0, 0, 1]),
      BottleModel(layers: [0]),
      BottleModel(layers: []),
    ];
    expect(BottleModel.canMove(board, 2, 0), isFalse);
    expect(BottleModel.canMove(board, 0, 3), isFalse);
    _replay(board);
    expect(curtain.curtain, isFalse);
    expect(curtain.lockColor, -1);
  });

  test('바위 병: 받기만 되고 빼기는 안 되며, 다른 병이 완성되면 부서짐', () {
    final rocky = BottleModel(layers: [2, 2], rock: 1);
    final board = [
      rocky,
      BottleModel(layers: [0, 0, 0]),
      BottleModel(layers: [0]),
      BottleModel(layers: [2, 2]),
    ];
    expect(BottleModel.canMove(board, 0, 3), isFalse, reason: '바위 병에서는 못 뺌');
    expect(BottleModel.canMove(board, 3, 0), isTrue, reason: '바위 병에 넣기는 됨');
    BottleModel.move(board, 2, 1); // 빨강 완성
    expect(rocky.rock, 0);
    expect(BottleModel.canMove(board, 0, 3), isTrue);
  });

  test('색 전용 병: 정해진 색만 받음', () {
    final only = BottleModel(layers: [], onlyColor: 3);
    final board = [
      only,
      BottleModel(layers: [1]),
      BottleModel(layers: [3])
    ];
    expect(BottleModel.canMove(board, 1, 0), isFalse);
    expect(BottleModel.canMove(board, 2, 0), isTrue);
  });

  test('사슬 병: 정해진 횟수만큼 옮기면 풀림', () {
    final chained = BottleModel(layers: [1], chain: 2);
    final board = [
      chained,
      BottleModel(layers: [0, 0]),
      BottleModel(layers: [0]),
      BottleModel(layers: []),
      BottleModel(layers: [1]),
    ];
    expect(BottleModel.canMove(board, 0, 3), isFalse);
    expect(BottleModel.canMove(board, 4, 0), isFalse);
    BottleModel.move(board, 2, 1);
    expect(chained.chain, 1);
    BottleModel.move(board, 1, 3);
    expect(chained.chain, 0);
    expect(BottleModel.canMove(board, 4, 0), isTrue);
  });

  test('파이프: 깔때기에 부으면 받을 수 있는 연결 병으로 흘러감, 막힌 병에는 바로 못 부음', () {
    // 12차: 다 찼지만 완성되지 않은 깔때기 (완성된 병은 보물이 되어 떠나므로 붓지 못함)
    final head = BottleModel(layers: [3, 1, 1, 1], pipeNext: 1);
    final member = BottleModel(layers: [], capped: true);
    final board = [
      head,
      member,
      BottleModel(layers: [2, 2, 2])
    ];
    expect(BottleModel.canMove(board, 2, 1), isFalse);
    final r = BottleModel.move(board, 2, 0);
    expect(r, isNotNull);
    expect(r!.flow, [(1, 3)]);
    expect(member.layers, [2, 2, 2]);
    final done = [
      BottleModel(layers: [1, 1, 1, 1], pipeNext: 1),
      BottleModel(layers: []),
      BottleModel(layers: [2])
    ];
    expect(BottleModel.canMove(done, 2, 0), isFalse);
  });

  test('어둠 레벨: 맨 위 한 칸만 보이고, 옮길수록 드러남', () {
    final level = [
      for (int l = 1; l <= 200; l++)
        if (LevelGenerator.specOf(l).dark) l
    ].first;
    final board = LevelGenerator.generateLevel(level);
    for (final b in board.where((b) => b.layers.length > 1)) {
      expect(b.isHidden(b.layers.length - 2), isTrue);
      expect(b.isHidden(b.layers.length - 1), isFalse);
    }
    _replay(board);
  });

  test('대형 판은 30병 이상이고 풀이 계산기로 풀림', () {
    final level = [
      for (int l = 1; l <= 200; l++)
        if (LevelGenerator.specOf(l).big) l
    ].first;
    final board = LevelGenerator.generateLevel(level);
    expect(board.length, greaterThanOrEqualTo(30));
    _replay(board);
  });

  test('레벨 곡선: 8가지 장치가 150레벨 안에 모두 나오고, 여러 장치가 섞인 판도 있음', () {
    final seen = <Gadget>{};
    var dark = false, goal = false, scatter = false, big = false, mixed = 0;
    for (int l = 1; l <= 150; l++) {
      final s = LevelGenerator.specOf(l);
      seen.addAll(s.gadgets);
      dark |= s.dark;
      goal |= s.goal;
      scatter |= s.scatter;
      big |= s.big;
      if (s.gadgets.length + (s.goal ? 1 : 0) + (s.scatter ? 1 : 0) >= 2) mixed++;
    }
    expect(seen, Gadget.values.toSet());
    expect(dark && goal && scatter && big, isTrue);
    expect(mixed, greaterThan(3));
  });
}
