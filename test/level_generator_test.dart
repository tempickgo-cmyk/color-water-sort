import 'package:color_water_sort/models/bottle_model.dart';
import 'package:color_water_sort/utils/level_generator.dart';
import 'package:flutter_test/flutter_test.dart';

/// 정방향 규칙(실제 게임 규칙)으로 풀어 보는 깊이 우선 탐색 풀이기
bool _solvable(List<BottleModel> start) {
  final seen = <String>{};
  String key(List<BottleModel> s) {
    final parts = s.map((b) => b.layers.join(',')).toList()..sort();
    return parts.join('|');
  }

  bool solved(List<BottleModel> s) => s.every((b) => b.isEmpty || b.isCompleted);

  final stack = <List<BottleModel>>[start.map((b) => b.clone()).toList()];
  while (stack.isNotEmpty) {
    final s = stack.removeLast();
    if (solved(s)) return true;
    if (!seen.add(key(s))) continue;
    if (seen.length > 400000) return false;
    for (int a = 0; a < s.length; a++) {
      if (s[a].isEmpty || s[a].isCompleted) continue;
      for (int b = 0; b < s.length; b++) {
        if (a == b || !s[a].canPourInto(s[b])) continue;
        // 같은 색 한 가지뿐인 병을 빈 병으로 옮기는 건 의미 없는 이동
        if (s[b].isEmpty && s[a].topColorCount == s[a].layers.length) continue;
        final next = s.map((x) => x.clone()).toList();
        next[a].pourInto(next[b]);
        stack.add(next);
      }
    }
  }
  return false;
}

void main() {
  test('레벨 1~150 모두 모양이 올바르고 풀 수 있음', () {
    for (int level = 1; level <= 150; level++) {
      final bottles = LevelGenerator.generateLevel(level);
      final colors = LevelGenerator.colorCountFor(level);

      expect(bottles.length, colors + 2, reason: 'level $level 병 개수');
      // 마지막 두 병은 빈 병, 나머지는 4칸 가득
      expect(bottles.sublist(colors).every((b) => b.isEmpty), isTrue, reason: 'level $level 빈 병');
      expect(bottles.sublist(0, colors).every((b) => b.layers.length == 4), isTrue,
          reason: 'level $level 가득 찬 병');
      // 색마다 정확히 4칸
      final counts = <int, int>{};
      for (final b in bottles) {
        for (final c in b.layers) {
          counts[c] = (counts[c] ?? 0) + 1;
        }
      }
      expect(counts.length, colors);
      expect(counts.values.every((n) => n == 4), isTrue);
      // 이미 풀린 판이 아님
      expect(bottles.every((b) => b.isEmpty || b.isCompleted), isFalse, reason: 'level $level 이미 풀림');
      // 실제 규칙으로 풀 수 있음
      expect(_solvable(bottles), isTrue, reason: 'level $level 풀 수 없음');
    }
  });

  test('같은 레벨은 항상 같은 판', () {
    final a = LevelGenerator.generateLevel(37).map((b) => b.layers.join()).join('|');
    final b = LevelGenerator.generateLevel(37).map((b) => b.layers.join()).join('|');
    expect(a, b);
  });
}
