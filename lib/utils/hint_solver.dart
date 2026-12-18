import 'dart:collection';
import 'dart:math' as math;
import '../models/bottle_model.dart';

/// 힌트 계산기에 넘기는 판 (Isolate 로 보낼 수 있게 단순한 값만)
class SolveInput {
  /// 병마다 아래→위 색 목록
  final List<List<int>> layers;

  /// 병마다 남은 얼음 (0 = 없음)
  final List<int> frozen;

  /// 병마다 자물쇠·커튼 색 (-1 = 없음)
  final List<int> locks;

  /// 8차: 병마다 바위 (0 = 없음), 사슬 남은 이동 수, 색 전용(-1 = 없음), 파이프 다음 병(-1), 막힌 뚜껑
  final List<int> rock;
  final List<int> chain;
  final List<int> only;
  final List<int> pipeNext;
  final List<bool> capped;

  SolveInput(this.layers,
      {List<int>? frozen,
      List<int>? locks,
      List<int>? rock,
      List<int>? chain,
      List<int>? only,
      List<int>? pipeNext,
      List<bool>? capped})
      : frozen = frozen ?? List.filled(layers.length, 0),
        locks = locks ?? List.filled(layers.length, -1),
        rock = rock ?? List.filled(layers.length, 0),
        chain = chain ?? List.filled(layers.length, 0),
        only = only ?? List.filled(layers.length, -1),
        pipeNext = pipeNext ?? List.filled(layers.length, -1),
        capped = capped ?? List.filled(layers.length, false);

  factory SolveInput.of(List<BottleModel> bottles) => SolveInput(
        [for (final b in bottles) List<int>.from(b.layers)],
        frozen: [for (final b in bottles) b.frozen],
        locks: [for (final b in bottles) b.lockColor],
        rock: [for (final b in bottles) b.rock],
        chain: [for (final b in bottles) b.chain],
        only: [for (final b in bottles) b.onlyColor],
        pipeNext: [for (final b in bottles) b.pipeNext],
        capped: [for (final b in bottles) b.capped],
      );
}

/// 지금 판에서 정답까지 가는 길을 찾아 "다음 한 수"를 알려 주는 힌트 계산기.
/// 별도 Isolate(compute)에서 돌리므로 입력과 출력은 단순한 리스트만 씁니다.
/// 얼음·자물쇠·커튼·바위·사슬·색 전용·파이프 병 규칙을 게임과 똑같이 계산합니다.
class HintSolver {
  static const int _cap = BottleModel.maxCapacity;
  static const int maxStates = 120000;

  /// 얼음·자물쇠 없는 판 (예전 호출 방식 그대로)
  static List<int> solve(List<List<int>> state) => solveInput(SolveInput(state));

  /// 풀 수 있으면 정답까지의 이동을 [from, to, from, to, ...] 로, 막혔으면 빈 리스트.
  static List<int> solveInput(SolveInput input, {int limit = maxStates}) {
    final rules = _Rules(input);
    final start = rules.start(input);
    if (_solved(start)) return const [];
    final startKey = start.key;
    // 상태 키 → (이전 상태 키, from, to)
    final parent = HashMap<String, (String, int, int)>();
    final visited = HashSet<String>()..add(rules.canon(start));
    final stack = <(_State, String)>[(start, startKey)];
    int explored = 0;
    while (stack.isNotEmpty && explored < limit) {
      final (s, key) = stack.removeLast();
      explored++;
      if (_solved(s)) {
        final path = <int>[];
        var k = key;
        while (k != startKey) {
          final (prev, f, t) = parent[k]!;
          path.insertAll(0, [f, t]);
          k = prev;
        }
        return path;
      }
      for (final (a, b, next) in rules.moves(s).reversed) {
        if (visited.add(rules.canon(next))) {
          final nk = next.key;
          parent[nk] = (key, a, b);
          stack.add((next, nk));
        }
      }
    }
    return const [];
  }

  /// 판을 풀 수 있는지 (생성기에서 장치 자리를 고를 때)
  static bool solvable(SolveInput input, {int limit = maxStates}) {
    final rules = _Rules(input);
    if (_solved(rules.start(input))) return true;
    return solveInput(input, limit: limit).isNotEmpty;
  }

  /// 아직 할 수 있는 이동이 하나라도 있는지 (완전히 막힘 판정용)
  static bool hasAnyMove(List<BottleModel> bottles) {
    for (int a = 0; a < bottles.length; a++) {
      if (bottles[a].isCompleted) continue; // 완성된 병은 보물이 되어 움직일 수 없음
      for (int b = 0; b < bottles.length; b++) {
        if (a != b && BottleModel.canMove(bottles, a, b)) return true;
      }
    }
    return false;
  }

  /// 모든 병이 비었거나 한 색으로 가득 (잠긴 빈 병도 비었으면 됨)
  static bool _solved(_State s) => s.b.every((b) => b.isEmpty || (b.length == _cap && b.every((c) => c == b.first)));

  static int _topRun(List<int> b) {
    if (b.isEmpty) return 0;
    int n = 1;
    for (int i = b.length - 2; i >= 0 && b[i] == b.last; i--) {
      n++;
    }
    return n;
  }
}

/// 상태 값 한 칸에 넣는 병의 변하는 장애물: 자물쇠 색+1 (4비트), 얼음 (2비트), 바위 (2비트), 사슬 (나머지)
int _pack(int lock, int frozen, int rock, int chain) =>
    (lock + 1) | (frozen.clamp(0, 3) << 4) | (rock.clamp(0, 3) << 6) | (chain << 8);
int _lockOf(int st) => (st & 15) - 1;
int _frozenOf(int st) => (st >> 4) & 3;
int _rockOf(int st) => (st >> 6) & 3;
int _chainOf(int st) => st >> 8;

/// 판마다 바뀌지 않는 규칙 (색 전용, 파이프, 막힌 뚜껑)
class _Rules {
  static const int _cap = BottleModel.maxCapacity;
  final List<int> only;
  final List<int> pipeNext;
  final List<bool> capped;

  /// 정적 규칙이 있는 병 (같은 모양이라도 다른 병으로 봐야 함)
  final List<bool> special;
  late final List<List<int>> chains;

  _Rules(SolveInput input)
      : only = List<int>.from(input.only),
        pipeNext = List<int>.from(input.pipeNext),
        capped = List<bool>.from(input.capped),
        special = [
          for (int i = 0; i < input.layers.length; i++) input.only[i] >= 0 || input.pipeNext[i] >= 0 || input.capped[i]
        ] {
    chains = [
      for (int i = 0; i < only.length; i++)
        () {
          final out = <int>[i];
          var k = pipeNext[i];
          while (k >= 0 && k < only.length && !out.contains(k)) {
            out.add(k);
            k = pipeNext[k];
          }
          return out;
        }()
    ];
  }

  _State start(SolveInput input) => _State([
        for (final b in input.layers) List<int>.from(b)
      ], [
        for (int i = 0; i < input.layers.length; i++)
          _pack(input.locks[i], input.frozen[i], input.rock[i], input.chain[i])
      ]);

  String canon(_State s) =>
      ([for (int i = 0; i < s.b.length; i++) '${s.b[i].join('.')}~${s.st[i]}${special[i] ? '#$i' : ''}']..sort())
          .join('|');

  static bool _done(List<int> b) => b.length == _cap && b.every((c) => c == b.first);

  bool _blocked(int st) => _lockOf(st) >= 0 || _frozenOf(st) > 0 || _chainOf(st) > 0;

  bool _accepts(_State s, int k, int color) {
    final b = s.b[k];
    if (_blocked(s.st[k]) || b.length >= _cap) return false;
    if (only[k] >= 0 && only[k] != color) return false;
    return b.isEmpty || b.last == color;
  }

  List<(int, int)> flow(_State s, int a, int to) {
    final src = s.b[a];
    if (src.isEmpty || _blocked(s.st[a]) || _rockOf(s.st[a]) > 0) return const [];
    if (_blocked(s.st[to]) || capped[to]) return const [];
    // 12차: 완성된 병(깔때기 포함)은 화면에서 사라지므로 붓는 곳으로 쓰지 않음
    if (_done(s.b[to]) || _done(src)) return const [];
    final color = src.last;
    var left = HintSolver._topRun(src);
    final out = <(int, int)>[];
    for (final k in chains[to]) {
      if (k == a || !_accepts(s, k, color)) continue;
      final n = math.min(left, _cap - s.b[k].length);
      if (n <= 0) continue;
      out.add((k, n));
      left -= n;
      if (left == 0) break;
    }
    return out;
  }

  _State apply(_State s, int a, List<(int, int)> flow) {
    final next = [for (final x in s.b) List<int>.from(x)];
    final st = List<int>.from(s.st);
    final color = next[a].last;
    for (final (k, n) in flow) {
      for (int j = 0; j < n; j++) {
        next[a].removeLast();
        next[k].add(color);
      }
    }
    // 사슬은 한 번 옮길 때마다 한 칸씩 풀림
    for (int i = 0; i < st.length; i++) {
      final c = _chainOf(st[i]);
      if (c > 0) st[i] = _pack(_lockOf(st[i]), _frozenOf(st[i]), _rockOf(st[i]), c - 1);
    }
    for (final (k, _) in flow) {
      final dst = next[k];
      if (dst.length == _cap && dst.every((c) => c == dst.first)) {
        // 완성: 얼음과 바위는 한 겹씩, 이 색 자물쇠·커튼은 열림
        for (int i = 0; i < st.length; i++) {
          var frozen = _frozenOf(st[i]);
          var lock = _lockOf(st[i]);
          var rock = _rockOf(st[i]);
          if (frozen > 0) frozen--;
          if (lock == color) lock = -1;
          if (rock > 0) rock--;
          st[i] = _pack(lock, frozen, rock, _chainOf(st[i]));
        }
      }
    }
    return _State(next, st);
  }

  /// 쓸모 있는 이동만 (좋은 수부터 정렬)
  List<(int, int, _State)> moves(_State st) {
    final s = st.b;
    final out = <(int, (int, int, _State))>[];
    for (int a = 0; a < s.length; a++) {
      final src = s[a];
      if (src.isEmpty) continue;
      final run = HintSolver._topRun(src);
      final srcUniform = run == src.length;
      if (srcUniform && src.length == _cap) continue; // 이미 완성된 병
      bool emptyTried = false;
      for (int b = 0; b < s.length; b++) {
        if (a == b) continue;
        final f = flow(st, a, b);
        if (f.isEmpty) continue;
        final plainEmpty = !special[b] && f.length == 1 && f.first.$1 == b && s[b].isEmpty;
        if (plainEmpty) {
          if (srcUniform && !special[a]) continue; // 한 색 병을 빈 병으로 옮기는 건 의미 없음
          if (emptyTried) continue; // 보통 빈 병은 서로 같으니 하나만 시도
          emptyTried = true;
        }
        final next = apply(st, a, f);
        // 대상이 완성되는 수(장애물을 풀 수 있음), 출발 병을 비우는 수를 먼저
        int score = plainEmpty ? 0 : 2;
        if (f.any((e) => next.b[e.$1].length == _cap && next.b[e.$1].every((c) => c == src.last))) {
          score = 4;
        } else if (next.b[a].isEmpty) {
          score = 3;
        }
        out.add((score, (a, b, next)));
      }
    }
    out.sort((x, y) => y.$1.compareTo(x.$1));
    return [for (final e in out) e.$2];
  }
}

class _State {
  final List<List<int>> b;
  final List<int> st;
  _State(this.b, this.st);

  /// 병 순서까지 구분하는 키 (경로의 병 번호가 그대로 맞도록)
  String get key => [for (int i = 0; i < b.length; i++) '${b[i].join('.')}~${st[i]}'].join('|');
}
