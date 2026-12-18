import 'dart:math';
import 'dart:math' as math;
import '../models/bottle_model.dart';
import 'hint_solver.dart';

/// 레벨 종류 (월드 맵 표시, 안내 문구, 보상에 씀)
enum LevelKind { normal, special, mystery, ice, lock, boss }

/// 8차 병 장치: 바위, 커튼, 색 전용, 사슬, 파이프
enum Gadget { rock, curtain, only, chain, pipe }

/// 8차 레벨 설계: 종류 + 장치 + 판 모양
class LevelSpec {
  final LevelKind kind;
  final Set<Gadget> gadgets;

  /// 어둠 레벨: 모든 병이 맨 위 한 칸만 보임 (보스·오늘의 도전용)
  final bool dark;

  /// 대형 레벨: 병 30개
  final bool big;

  /// 자유 배치: 선반 줄 대신 병이 여기저기 놓임
  final bool scatter;

  /// 가운데 큰 목표 병 (완성된 색이 모여 차오름)
  final bool goal;

  const LevelSpec(this.kind,
      {this.gadgets = const {}, this.dark = false, this.big = false, this.scatter = false, this.goal = false});

  /// 이 레벨에서 처음 나오는 장치 (안내 문구용)
  bool get hasNew => gadgets.isNotEmpty || big || scatter || goal || dark;
}

/// 역산(Reverse Shuffle) 방식의 스테이지 생성기.
///
/// 1. 모든 병이 한 가지 색 4칸으로 채워진 "정답 상태"에서 시작합니다.
/// 2. 정답 쪽으로 되돌아갈 수 있는 "역방향 이동"만 수백 번 반복해서 섞습니다.
///    역방향 이동 하나하나는 정상적인 물 붓기 한 번으로 정확히 되돌릴 수 있으므로,
///    섞인 판은 언제나 이동을 거꾸로 따라가기만 하면 풀립니다(100% 풀 수 있음).
/// 3. 섞는 도중에 "색이 든 병은 모두 4칸 가득, 빈 병은 정확히 2개"인 깔끔한 모양이
///    나오면 그중 가장 잘 섞인 상태를 골라 시작판으로 씁니다.
class LevelGenerator {
  static const int emptyBottles = 2;
  static const int _cap = BottleModel.maxCapacity;

  /// 레벨별 색 개수 (난이도)
  /// 10차: 병을 더 많이. 레벨 46부터 9색(병 11개), 71부터 10색(병 12개)
  static int colorCountFor(int level) {
    // 11차: 초반부터 병을 더 많이 (1레벨 튜토리얼도 4색)
    if (level <= 1) return 4;
    if (level <= 3) return 5;
    if (level <= 6) return 6;
    if (level <= 12) return 7;
    if (level <= 22) return 8;
    if (level <= 40) return 9;
    return 10;
  }

  /// 같은 레벨은 항상 같은 퍼즐이 나오도록 레벨 번호를 시드로 씁니다.
  /// 보스 레벨은 색이 더 많은 큰 판, 얼음·자물쇠 레벨은 풀 수 있는 자리에만 얼음·자물쇠를 둡니다.
  static List<BottleModel> generateLevel(int level) {
    final spec = specOf(level);
    List<BottleModel> board;
    switch (spec.kind) {
      case LevelKind.boss:
        board = _generate(bossColorsFor(level), level * 7717 + 3, level);
      case LevelKind.ice:
        board = _generate(colorCountFor(level), level * 9973 + 17, level);
        _placeIce(board, Random(level * 131 + 5), count: level >= 30 ? 2 : 1, layers: level >= 45 ? 2 : 1);
      case LevelKind.lock:
        board = _generate(colorCountFor(level), level * 9973 + 17, level);
        _placeLock(board, Random(level * 137 + 11), allowEmpty: level >= 40);
      default:
        board = spec.big ? _generateBig(level) : _generate(colorCountFor(level), level * 9973 + 17, level);
    }
    _placeGadgets(board, spec, level);
    if (spec.dark) {
      for (final b in board) {
        b.hidden = b.isEmpty ? 0 : b.layers.length - 1;
      }
    }
    return board;
  }

  // ───────────────────────── 8차: 장치와 레벨 곡선 ─────────────────────────

  /// 장치가 처음 나오는 레벨까지의 순서 (보통 레벨 11부터 차례로 하나씩 소개)
  static const List<Set<Gadget>> _introGadgets = [
    {Gadget.rock},
    {Gadget.curtain},
    {Gadget.only},
    {Gadget.chain},
    {Gadget.pipe},
  ];

  /// 소개가 끝난 뒤 보통 레벨에 돌아가며 섞는 조합 (두 가지 장치를 함께 쓰는 판 포함)
  static const List<(Set<Gadget>, String)> _mixes = [
    ({}, ''),
    ({Gadget.rock, Gadget.chain}, ''),
    ({Gadget.curtain, Gadget.only}, ''),
    ({Gadget.pipe, Gadget.rock}, ''),
    ({}, 'goal+scatter'),
    ({Gadget.chain, Gadget.curtain}, ''),
    ({}, 'big'),
    ({Gadget.pipe, Gadget.only}, ''),
  ];

  /// 보통 레벨(스페셜·물음표·얼음·자물쇠·보스가 아닌 판) 중 11레벨부터 몇 번째인지
  static int _normalIndex(int level) {
    int n = -1;
    for (int l = 11; l <= level; l++) {
      if (kindOf(l) == LevelKind.normal) n++;
    }
    return n;
  }

  /// 레벨마다 장치와 판 모양
  static LevelSpec specOf(int level) {
    final kind = kindOf(level);
    if (kind == LevelKind.boss) return LevelSpec(kind, dark: level % 40 == 0, goal: true); // 보스는 큰 왕관 물병
    if (kind == LevelKind.ice) {
      return LevelSpec(kind, gadgets: level >= 49 && level % 8 == 1 ? {Gadget.rock} : const {});
    }
    if (kind == LevelKind.lock) {
      return LevelSpec(kind, gadgets: level >= 59 && level % 8 == 3 ? {Gadget.chain} : const {});
    }
    if (kind != LevelKind.normal || level < 11) return LevelSpec(kind);
    final n = _normalIndex(level);
    if (n < _introGadgets.length) return LevelSpec(kind, gadgets: _introGadgets[n]);
    final intro = n - _introGadgets.length;
    if (intro == 0) return LevelSpec(kind, goal: true); // 목표 병 소개
    if (intro == 1) return LevelSpec(kind, scatter: true); // 자유 배치 소개
    if (intro == 2) return LevelSpec(kind, big: true); // 대형 레벨 소개
    final (gadgets, shape) = _mixes[(intro - 3) % _mixes.length];
    return LevelSpec(kind,
        gadgets: gadgets, goal: shape.contains('goal'), scatter: shape.contains('scatter'), big: shape == 'big');
  }

  /// 오늘의 도전: 나흘에 한 번은 어둠 판
  static bool isDarkDaily(int dayNumber) => dayNumber % 4 == 0;

  /// 대형 레벨: 색 8개 + 빈 병 2개짜리 작은 판 세 개를 섞어 병 30개.
  /// 작은 판마다 따로 풀 수 있으므로 합친 판도 반드시 풀 수 있음.
  static const int bigParts = 3;
  static const int bigPartColors = 8;
  static List<BottleModel> _generateBig(int level) {
    final all = <BottleModel>[];
    for (int k = 0; k < bigParts; k++) {
      all.addAll(_generate(bigPartColors, level * 9973 + 17 + k * 1543, level * 3 + k));
    }
    final filled = all.where((b) => !b.isEmpty).toList()..shuffle(Random(level * 61 + 9));
    final empties = all.where((b) => b.isEmpty).toList();
    return [...filled, ...empties];
  }

  /// 판에 장치를 둠. 하나 둘 때마다 힌트 계산기로 풀 수 있는지 확인한 자리만 씀.
  static void _placeGadgets(List<BottleModel> board, LevelSpec spec, int level) {
    final rand = Random(level * 211 + 29);
    final g = spec.gadgets;
    // 파이프는 같은 줄에 붙은 병이 필요해서 가장 먼저
    if (g.contains(Gadget.pipe)) _placePipe(board, rand, size: level >= 60 ? 3 : 2);
    if (g.contains(Gadget.curtain)) _placeCurtain(board, rand, count: level >= 50 ? 2 : 1);
    if (g.contains(Gadget.rock)) _placeRock(board, rand, count: level >= 45 ? 2 : 1);
    if (g.contains(Gadget.only)) _placeOnly(board, rand);
    if (g.contains(Gadget.chain)) _placeChain(board, rand, moves: math.min(8, 3 + level ~/ 25));
  }

  static bool _ok(List<BottleModel> board) => HintSolver.solvable(SolveInput.of(board), limit: 60000);

  static bool _free(BottleModel b) => !b.blocked && b.rock == 0 && b.onlyColor < 0 && b.pipeNext < 0 && !b.capped;

  /// 커튼 병: 안 보이는 병 하나를 커튼으로 가리고, 꼬리표 색 병을 완성하면 걷힘
  static void _placeCurtain(List<BottleModel> board, Random rand, {required int count}) {
    final colors = {for (final b in board) ...b.layers}.toList()..sort();
    for (int n = 0; n < count; n++) {
      final used = {
        for (final b in board)
          if (b.lockColor >= 0) b.lockColor
      };
      final pairs = <(int, int)>[
        for (int i = 0; i < board.length; i++)
          if (board[i].layers.isNotEmpty && _free(board[i]))
            for (final c in colors)
              if (!board[i].layers.contains(c) && !used.contains(c)) (i, c)
      ]..shuffle(rand);
      bool placed = false;
      for (final (i, c) in pairs.take(14)) {
        board[i]
          ..lockColor = c
          ..curtain = true;
        if (_ok(board)) {
          placed = true;
          break;
        }
        board[i]
          ..lockColor = -1
          ..curtain = false;
      }
      if (!placed) return;
    }
  }

  /// 바위 병: 바닥이 바위에 박혀 받기만 함. 다른 병을 하나 완성하면 부서짐
  static void _placeRock(List<BottleModel> board, Random rand, {required int count}) {
    for (int n = 0; n < count; n++) {
      final candidates = [
        for (int i = 0; i < board.length; i++)
          if (board[i].layers.isNotEmpty && _free(board[i])) i
      ]..shuffle(rand);
      bool placed = false;
      for (final i in candidates.take(10)) {
        board[i].rock = 1;
        if (_ok(board)) {
          placed = true;
          break;
        }
        board[i].rock = 0;
      }
      if (!placed) return;
    }
  }

  /// 색 전용 병: 빈 병 하나(없으면 색이 든 병)가 한 가지 색만 받음
  static void _placeOnly(List<BottleModel> board, Random rand) {
    final colors = {for (final b in board) ...b.layers}.toList()
      ..sort()
      ..shuffle(rand);
    final empties = [
      for (int i = 0; i < board.length; i++)
        if (board[i].isEmpty && _free(board[i])) i
    ];
    final filled = [
      for (int i = 0; i < board.length; i++)
        if (!board[i].isEmpty && _free(board[i])) i
    ]..shuffle(rand);
    for (final i in [...empties, ...filled.take(6)]) {
      for (final c in colors.take(5)) {
        board[i].onlyColor = c;
        if (_ok(board)) return;
        board[i].onlyColor = -1;
      }
    }
  }

  /// 사슬 병: [moves] 번 옮기면 풀림
  static void _placeChain(List<BottleModel> board, Random rand, {required int moves}) {
    final candidates = [
      for (int i = 0; i < board.length; i++)
        if (board[i].layers.isNotEmpty && _free(board[i])) i
    ]..shuffle(rand);
    for (final i in candidates.take(10)) {
      board[i].chain = moves;
      if (_ok(board)) return;
      board[i].chain = 0;
    }
  }

  /// 파이프: 같은 줄에 나란한 병 [size] 개. 첫 병 위 깔때기로 부으면 받을 수 있는 병부터
  /// 차례로 채우고, 나머지 병은 위가 막혀 파이프로만 받음
  static void _placePipe(List<BottleModel> board, Random rand, {required int size}) {
    final n = board.length;
    final perRow = rowLength(n);
    final starts = <int>[
      for (int s = 0; s + size <= n; s++)
        if (s ~/ perRow == (s + size - 1) ~/ perRow) s
    ]..shuffle(rand);
    for (final s in starts.take(12)) {
      final group = [for (int k = 0; k < size; k++) s + k];
      if (!group.every((i) => _free(board[i]))) continue;
      for (int k = 0; k < size; k++) {
        board[group[k]].pipeNext = k + 1 < size ? group[k + 1] : -1;
        board[group[k]].capped = k > 0;
      }
      if (_ok(board)) return;
      for (final i in group) {
        board[i]
          ..pipeNext = -1
          ..capped = false;
      }
    }
  }

  /// 한 줄에 놓이는 병 수 (게임 화면 배치와 같음)
  static int rowLength(int n) => n <= 5 ? n : (n <= 12 ? (n + 1) ~/ 2 : 6);

  /// 보스 스테이지: 지역마다 마지막 레벨 (20레벨마다)
  static bool isBossLevel(int level) => level > 0 && level % 20 == 0;

  /// 보스 판의 색 수: 그 구간보다 2색 많게 (최대 10색 = 병 12개)
  static int bossColorsFor(int level) => min(colorCountFor(level) + 2, BottleModel.colorPalette.length);

  /// 얼음 병 레벨: 9레벨부터 4레벨마다 (다른 특별 레벨과 겹치면 그쪽 우선)
  static bool isIceLevel(int level) => kindOf(level) == LevelKind.ice;

  /// 자물쇠 병 레벨: 19레벨부터 4레벨마다
  static bool isLockLevel(int level) => kindOf(level) == LevelKind.lock;

  static LevelKind kindOf(int level) {
    if (isBossLevel(level)) return LevelKind.boss;
    if (level % 5 == 0) return LevelKind.special;
    if (isMysteryLevel(level)) return LevelKind.mystery;
    if (level >= 19 && level % 4 == 3) return LevelKind.lock;
    if (level >= 9 && level % 4 == 1) return LevelKind.ice;
    return LevelKind.normal;
  }

  /// 얼음 병 [count]개를 둠. 얼음이 있어도 풀 수 있는지 힌트 계산기로 확인한 자리만 씀.
  static void _placeIce(List<BottleModel> board, Random rand, {required int count, int layers = 1}) {
    for (int n = 0; n < count; n++) {
      final candidates = [
        for (int i = 0; i < board.length; i++)
          if (board[i].layers.isNotEmpty && !board[i].blocked) i
      ]..shuffle(rand);
      bool placed = false;
      for (final i in candidates.take(8)) {
        board[i].frozen = layers;
        if (HintSolver.solvable(SolveInput.of(board), limit: 60000)) {
          placed = true;
          break;
        }
        board[i].frozen = 0;
      }
      if (!placed) return; // 더 둘 자리가 없으면 그대로 (풀 수 있는 판 유지)
    }
  }

  /// 자물쇠 병 하나와 그 열쇠 색을 둠. 풀 수 있는 조합만 씀.
  static void _placeLock(List<BottleModel> board, Random rand, {bool allowEmpty = false}) {
    final colors = {for (final b in board) ...b.layers}.toList()..sort();
    final pairs = <(int, int)>[
      for (int i = 0; i < board.length; i++)
        if (board[i].layers.isNotEmpty || allowEmpty)
          for (final c in colors)
            if (!board[i].layers.contains(c)) (i, c)
    ]..shuffle(rand);
    for (final (i, c) in pairs.take(12)) {
      board[i].lockColor = c;
      if (HintSolver.solvable(SolveInput.of(board), limit: 60000)) return;
      board[i].lockColor = -1;
    }
  }

  /// 물음표 칸 레벨: 10레벨부터 3레벨마다 (5의 배수 스페셜 스테이지와 겹치면 스페셜 우선).
  /// 색을 가리기만 하므로 판 자체는 역산 생성 그대로 100% 풀 수 있음.
  static bool isMysteryLevel(int level) => level >= 10 && level % 3 == 0 && level % 5 != 0 && !isBossLevel(level);

  /// 오늘의 도전: 날짜(일 번호)마다 같은 판, 색 6개로 조금 어렵게
  static const int dailyColors = 6;

  /// 8차 타임어택: [stage] 번째 판 (0부터). 색 4개에서 시작해 두 판마다 하나씩, 8개까지
  static int timeAttackColors(int stage) => min(4 + stage ~/ 2, 10);
  static List<BottleModel> generateTimeAttack((int, int) stageSeed) {
    final (stage, seed) = stageSeed;
    return _generate(timeAttackColors(stage), seed * 131 + stage * 977 + 7, 200000 + seed + stage * 13);
  }

  static List<BottleModel> generateDaily(int dayNumber) =>
      _generate(dailyColors, dayNumber * 7919 + 101, 100000 + dayNumber);

  static List<BottleModel> _generate(int colorCount, int seed, int paletteSeed) {
    final rand = Random(seed);

    List<List<int>>? best;
    int bestScore = -1;
    final minGoodScore = (colorCount * 3 * 0.75).floor(); // 충분히 섞였다고 볼 기준
    const int maxRounds = 30;

    for (int round = 0; round < maxRounds; round++) {
      final result = _shuffleRound(colorCount, rand, 300 + colorCount * 80);
      if (result != null) {
        final score = _shuffleScore(result);
        if (score > bestScore) {
          bestScore = score;
          best = result;
        }
      }
      if (bestScore >= minGoodScore) break;
    }

    // 이론상 거의 없지만, 깔끔한 모양을 못 찾으면 가장 간단한 한 번 섞인 판으로 대체
    best ??= _fallbackLayout(colorCount);

    // 색이 든 병을 앞쪽에, 빈 병을 뒤쪽에 배치 (순서만 바꾸므로 풀이 가능 여부는 그대로)
    final filled = best.where((b) => b.isNotEmpty).toList();
    final empties = best.where((b) => b.isEmpty).toList();
    // 판마다 10가지 물 색 중에서 골라 칠함 (같은 레벨은 항상 같은 색).
    // 색 번호만 바꾸므로 풀이 가능 여부는 그대로이고, 모든 색의 보물을 모을 수 있음
    final palette = List<int>.generate(BottleModel.colorPalette.length, (i) => i)
      ..shuffle(Random(paletteSeed * 31 + 7));
    return [...filled, ...empties].map((l) => BottleModel(layers: [for (final c in l) palette[c]])).toList();
  }

  /// 정답 상태에서 역방향 이동을 [steps]번 하면서 가장 잘 섞인 깔끔한 상태를 찾습니다.
  static List<List<int>>? _shuffleRound(int colorCount, Random rand, int steps) {
    List<List<int>> state = _solvedState(colorCount);
    List<List<int>>? best;
    int bestScore = -1;

    for (int i = 0; i < steps; i++) {
      final moves = _reverseMoves(state);
      if (moves.isEmpty) {
        state = _solvedState(colorCount); // 막다른 상태면 처음부터 다시
        continue;
      }

      // 다음 상태 후보마다 점수를 매겨, 잘 섞이고 모양이 깔끔한 쪽을 더 자주 고릅니다.
      final candidates = <List<List<int>>>[];
      final weights = <double>[];
      double maxValue = double.negativeInfinity;
      final values = <double>[];
      for (final m in moves) {
        final next = _apply(state, m);
        final v = _walkValue(next);
        candidates.add(next);
        values.add(v);
        if (v > maxValue) maxValue = v;
      }
      double total = 0;
      for (final v in values) {
        final w = exp((v - maxValue) * 1.4);
        weights.add(w);
        total += w;
      }
      double pick = rand.nextDouble() * total;
      int chosen = candidates.length - 1;
      for (int k = 0; k < weights.length; k++) {
        pick -= weights[k];
        if (pick <= 0) {
          chosen = k;
          break;
        }
      }
      state = candidates[chosen];

      if (_isCleanShape(state, colorCount)) {
        final score = _shuffleScore(state);
        if (score > bestScore) {
          bestScore = score;
          best = state.map((b) => List<int>.from(b)).toList();
        }
      }
    }
    return best;
  }

  static List<List<int>> _solvedState(int colorCount) => [
        for (int c = 0; c < colorCount; c++) List<int>.filled(_cap, c),
        for (int e = 0; e < emptyBottles; e++) <int>[],
      ];

  /// 역방향 이동 목록: (from, to, k) = from 병 맨 위 k칸을 to 병 위로 옮김.
  /// 조건: 정방향으로 to → from 물 붓기를 하면 정확히 k칸이 돌아와야 함.
  ///  - from 맨 위 연속 색 길이 t ≥ k
  ///  - 옮긴 뒤 from 이 비거나(k == 전체 길이) 맨 위가 여전히 같은 색(k < t)
  ///  - to 에 k칸 이상 빈자리가 있고, to 가 비었거나 맨 위 색이 다름
  ///    (같은 색이면 정방향에서 k칸보다 많이 쏟아져 버림)
  static List<List<int>> _reverseMoves(List<List<int>> s) {
    final moves = <List<int>>[];
    for (int a = 0; a < s.length; a++) {
      final from = s[a];
      if (from.isEmpty) continue;
      final color = from.last;
      final t = _topRun(from);
      for (int k = 1; k <= t; k++) {
        if (!(k < t || k == from.length)) continue;
        for (int b = 0; b < s.length; b++) {
          if (b == a) continue;
          final to = s[b];
          if (_cap - to.length < k) continue;
          if (to.isNotEmpty && to.last == color) continue;
          moves.add([a, b, k]);
        }
      }
    }
    return moves;
  }

  static List<List<int>> _apply(List<List<int>> s, List<int> m) {
    final next = s.map((b) => List<int>.from(b)).toList();
    for (int i = 0; i < m[2]; i++) {
      next[m[1]].add(next[m[0]].removeLast());
    }
    return next;
  }

  static int _topRun(List<int> b) {
    if (b.isEmpty) return 0;
    final c = b.last;
    int n = 0;
    for (int i = b.length - 1; i >= 0 && b[i] == c; i--) {
      n++;
    }
    return n;
  }

  /// 병 안에서 색이 바뀌는 경계 수 (많을수록 잘 섞임)
  static int _mix(List<List<int>> s) {
    int n = 0;
    for (final b in s) {
      for (int i = 1; i < b.length; i++) {
        if (b[i] != b[i - 1]) n++;
      }
    }
    return n;
  }

  static int _partialCount(List<List<int>> s) => s.where((b) => b.isNotEmpty && b.length < _cap).length;

  static int _completedCount(List<List<int>> s) =>
      s.where((b) => b.length == _cap && b.every((c) => c == b.first)).length;

  static double _walkValue(List<List<int>> s) => _mix(s) - 1.5 * _partialCount(s) - 1.0 * _completedCount(s);

  static int _shuffleScore(List<List<int>> s) => _mix(s) - 3 * _completedCount(s);

  static bool _isCleanShape(List<List<int>> s, int colorCount) {
    int empty = 0;
    for (final b in s) {
      if (b.isEmpty) {
        empty++;
      } else if (b.length != _cap) {
        return false;
      }
    }
    return empty == emptyBottles && _mix(s) > 0;
  }

  /// 비상용: 정답 상태에서 병 두 개의 맨 위 한 칸씩을 맞바꾼 판 (빈 병 2개로 바로 풀림)
  static List<List<int>> _fallbackLayout(int colorCount) {
    final s = _solvedState(colorCount);
    final a = s[0].removeLast();
    final b = s[1].removeLast();
    s[0].add(b);
    s[1].add(a);
    return s;
  }
}
