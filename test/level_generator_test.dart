import 'package:color_water_sort/models/bottle_model.dart';
import 'package:color_water_sort/utils/level_generator.dart';
import 'package:flutter_test/flutter_test.dart';

/// 정방향 규칙(실제 게임 규칙)으로 풀어 보는 깊이 우선 탐색 풀이기
bool _solvable(List<BottleModel> start) {
  final seen = <String>{};
  String key(List<BottleModel> s) {
    final parts = s.map((b) => '${b.layers.join(',')}/${b.frozen}/${b.lockColor}').toList()..sort();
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
        if (next[b].isCompleted) BottleModel.onBottleCompleted(next, next[b].topColor!);
        stack.add(next);
      }
    }
  }
  return false;
}

void main() {
  test('레벨 1~150 모두 모양이 올바르고 풀 수 있음 (얼음·자물쇠·보스 포함)', () {
    for (int level = 1; level <= 150; level++) {
      final bottles = LevelGenerator.generateLevel(level);
      final colors =
          LevelGenerator.isBossLevel(level) ? LevelGenerator.bossColorsFor(level) : LevelGenerator.colorCountFor(level);

      expect(bottles.length, colors + 2, reason: 'level $level 병 개수');
      // 빈 병 2개, 나머지는 4칸 가득 (자물쇠 병은 빈 병일 수도 있어서 순서는 보지 않음)
      expect(bottles.where((b) => b.isEmpty).length, 2, reason: 'level $level 빈 병');
      expect(bottles.where((b) => !b.isEmpty).every((b) => b.layers.length == 4), isTrue,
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
      // 얼음·자물쇠는 그 레벨에만
      final frozen = bottles.where((b) => b.frozen > 0).length;
      final locked = bottles.where((b) => b.lockColor >= 0).toList();
      expect(frozen > 0, LevelGenerator.isIceLevel(level), reason: 'level $level 얼음');
      expect(locked.isNotEmpty, LevelGenerator.isLockLevel(level), reason: 'level $level 자물쇠');
      // 자물쇠 색은 판에 있는 색이고, 잠긴 병 안에는 그 색이 없음
      for (final b in locked) {
        expect(counts.containsKey(b.lockColor), isTrue);
        expect(b.layers.contains(b.lockColor), isFalse);
      }
      // 이미 풀린 판이 아님
      expect(bottles.every((b) => b.isEmpty || b.isCompleted), isFalse, reason: 'level $level 이미 풀림');
      // 실제 규칙으로 풀 수 있음
      expect(_solvable(bottles), isTrue, reason: 'level $level 풀 수 없음');
    }
  });

  test('레벨 종류: 20레벨마다 보스, 얼음은 9레벨부터, 자물쇠는 19레벨부터', () {
    expect(LevelGenerator.kindOf(20), LevelKind.boss);
    expect(LevelGenerator.kindOf(40), LevelKind.boss);
    expect(LevelGenerator.kindOf(5), LevelKind.special);
    expect(LevelGenerator.kindOf(1), LevelKind.normal);
    expect(LevelGenerator.kindOf(9), LevelKind.ice);
    expect(LevelGenerator.kindOf(19), LevelKind.lock);
    for (int l = 1; l < 9; l++) {
      expect(LevelGenerator.isIceLevel(l) || LevelGenerator.isLockLevel(l), isFalse);
    }
    expect(LevelGenerator.isMysteryLevel(60), isFalse); // 보스가 우선
  });

  test('같은 레벨은 항상 같은 판', () {
    final a = LevelGenerator.generateLevel(37).map((b) => b.layers.join()).join('|');
    final b = LevelGenerator.generateLevel(37).map((b) => b.layers.join()).join('|');
    expect(a, b);
  });

  test('물 색 10가지가 모두 나오고 색 번호는 0~9 안', () {
    final seen = <int>{};
    for (int level = 1; level <= 150; level++) {
      for (final b in LevelGenerator.generateLevel(level)) {
        for (final c in b.layers) {
          expect(c, inInclusiveRange(0, BottleModel.colorPalette.length - 1));
          seen.add(c);
        }
      }
    }
    expect(seen.length, BottleModel.colorPalette.length);
  });

  test('오늘의 도전 판: 색 6개, 날마다 다르고 풀 수 있음', () {
    final boards = <String>{};
    for (int day = 0; day < 40; day++) {
      final bottles = LevelGenerator.generateDaily(day);
      expect(bottles.length, LevelGenerator.dailyColors + 2);
      final counts = <int, int>{};
      for (final b in bottles) {
        for (final c in b.layers) {
          counts[c] = (counts[c] ?? 0) + 1;
        }
      }
      expect(counts.length, LevelGenerator.dailyColors);
      expect(counts.values.every((n) => n == 4), isTrue);
      expect(_solvable(bottles), isTrue, reason: 'day $day');
      boards.add(bottles.map((b) => b.layers.join()).join('|'));
    }
    expect(boards.length, 40);
  });

  test('물음표 레벨: 10레벨부터 3의 배수, 스페셜(5의 배수)과 겹치지 않음', () {
    expect(LevelGenerator.isMysteryLevel(9), isFalse);
    expect(LevelGenerator.isMysteryLevel(12), isTrue);
    expect(LevelGenerator.isMysteryLevel(15), isFalse);
    expect(LevelGenerator.isMysteryLevel(18), isTrue);
  });

  test('물음표 칸: 위 칸을 옮기면 바로 아래 칸이 드러남, 완성되면 모두 드러남', () {
    final a = BottleModel(layers: [1, 2, 3, 4], hidden: 3);
    final e = BottleModel(layers: []);
    expect(a.isHidden(2), isTrue);
    expect(a.isHidden(3), isFalse);
    a.pourInto(e);
    expect(a.hidden, 2);
    expect(a.isHidden(2), isFalse);
    expect(a.clone().hidden, 2);
    final b = BottleModel(layers: [5, 5, 5], hidden: 2);
    final c = BottleModel(layers: [5]);
    c.pourInto(b);
    expect(b.isCompleted, isTrue);
    expect(b.hidden, 0);
  });
}
