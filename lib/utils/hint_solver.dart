import 'dart:collection';
import '../models/bottle_model.dart';

/// 힌트 계산기에 넘기는 판 (Isolate 로 보낼 수 있게 단순한 값만)
class SolveInput {
  /// 병마다 아래→위 색 목록
  final List<List<int>> layers;

  /// 병마다 남은 얼음 (0 = 없음)
  final List<int> frozen;

  /// 병마다 자물쇠 색 (-1 = 없음)
  final List<int> locks;

  SolveInput(this.layers, {List<int>? frozen, List<int>? locks})
      : frozen = frozen ?? List.filled(layers.length, 0),
        locks = locks ?? List.filled(layers.length, -1);

  factory SolveInput.of(List<BottleModel> bottles) => SolveInput(
        [for (final b in bottles) List<int>.from(b.layers)],
        frozen: [for (final b in bottles) b.frozen],
        locks: [for (final b in bottles) b.lockColor],
      );
}

/// 지금 판에서 정답까지 가는 길을 찾아 "다음 한 수"를 알려 주는 힌트 계산기.
/// 별도 Isolate(compute)에서 돌리므로 입력과 출력은 단순한 리스트만 씁니다.
/// 얼음 병(다른 병을 완성하면 녹음)과 자물쇠 병(열쇠 색 병을 완성하면 열림)도 계산에 넣습니다.
class HintSolver {
  static const int _cap = BottleModel.maxCapacity;
  static const int maxStates = 120000;

  /// 얼음·자물쇠 없는 판 (예전 호출 방식 그대로)
  static List<int> solve(List<List<int>> state) => solveInput(SolveInput(state));

  /// 풀 수 있으면 정답까지의 이동을 [from, to, from, to, ...] 로, 막혔으면 빈 리스트.
  static List<int> solveInput(SolveInput input, {int limit = maxStates}) {
    final start = _State([for (final b in input.layers) List<int>.from(b)],
        [for (int i = 0; i < input.layers.length; i++) _status(input.frozen[i], input.locks[i])]);
    if (_solved(start)) return const [];
    final startKey = start.key;
    // 상태 키 → (이전 상태 키, from, to)
    final parent = HashMap<String, (String, int, int)>();
    final visited = HashSet<String>()..add(start.canon);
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
      for (final m in _moves(s).reversed) {
        final next = _apply(s, m[0], m[1]);
        if (visited.add(next.canon)) {
          final nk = next.key;
          parent[nk] = (key, m[0], m[1]);
          stack.add((next, nk));
        }
      }
    }
    return const [];
  }

  /// 판을 풀 수 있는지 (생성기에서 얼음·자물쇠 자리를 고를 때)
  static bool solvable(SolveInput input, {int limit = maxStates}) {
    final s = _State([for (final b in input.layers) List<int>.from(b)],
        [for (int i = 0; i < input.layers.length; i++) _status(input.frozen[i], input.locks[i])]);
    if (_solved(s)) return true;
    return solveInput(input, limit: limit).isNotEmpty;
  }

  /// 아직 할 수 있는 이동이 하나라도 있는지 (완전히 막힘 판정용)
  static bool hasAnyMove(List<BottleModel> bottles) {
    for (int a = 0; a < bottles.length; a++) {
      if (bottles[a].isCompleted) continue; // 완성된 병은 보물이 되어 움직일 수 없음
      for (int b = 0; b < bottles.length; b++) {
        if (a != b && bottles[a].canPourInto(bottles[b])) return true;
      }
    }
    return false;
  }

  // 상태 값: 얼음 수 * 16 + (자물쇠 색 + 1). 0 이면 자유로운 병
  static int _status(int frozen, int lock) => frozen * 16 + (lock + 1);
  static bool _blocked(int st) => st != 0;

  /// 모든 병이 비었거나 한 색으로 가득 (잠긴 빈 병도 비었으면 됨)
  static bool _solved(_State s) =>
      s.b.every((b) => b.isEmpty || (b.length == _cap && b.every((c) => c == b.first)));

  static int _topRun(List<int> b) {
    if (b.isEmpty) return 0;
    int n = 1;
    for (int i = b.length - 2; i >= 0 && b[i] == b.last; i--) {
      n++;
    }
    return n;
  }

  /// 쓸모 있는 이동만 (좋은 수부터 정렬)
  static List<List<int>> _moves(_State st) {
    final s = st.b;
    final out = <(int, List<int>)>[];
    for (int a = 0; a < s.length; a++) {
      if (_blocked(st.st[a])) continue;
      bool emptyTried = false;
      final src = s[a];
      if (src.isEmpty) continue;
      final run = _topRun(src);
      final srcUniform = run == src.length;
      if (srcUniform && src.length == _cap) continue; // 이미 완성된 병
      for (int b = 0; b < s.length; b++) {
        if (a == b || _blocked(st.st[b])) continue;
        final dst = s[b];
        if (dst.length >= _cap) continue;
        if (dst.isEmpty) {
          if (srcUniform) continue; // 한 색 병을 빈 병으로 옮기는 건 의미 없음
          if (emptyTried) continue; // 빈 병은 서로 같으니 하나만 시도
          emptyTried = true;
          out.add((0, [a, b]));
          continue;
        }
        if (dst.last != src.last) continue;
        final moved = run < _cap - dst.length ? run : _cap - dst.length;
        // 대상이 완성되는 수(얼음·자물쇠를 풀 수 있음), 출발 병을 비우는 수를 먼저
        int score = 2;
        if (dst.length + moved == _cap && _topRun(dst) == dst.length) score = 4;
        if (moved == run && run == src.length) score = 3;
        out.add((score, [a, b]));
      }
    }
    out.sort((x, y) => y.$1.compareTo(x.$1));
    return [for (final e in out) e.$2];
  }

  static _State _apply(_State s, int a, int b) {
    final next = [for (final x in s.b) List<int>.from(x)];
    final st = List<int>.from(s.st);
    final run = _topRun(next[a]);
    final space = _cap - next[b].length;
    final n = run < space ? run : space;
    for (int k = 0; k < n; k++) {
      next[b].add(next[a].removeLast());
    }
    final dst = next[b];
    if (dst.length == _cap && dst.every((c) => c == dst.first)) {
      // 완성: 얼음은 한 겹 녹고, 이 색 자물쇠는 열림
      for (int i = 0; i < st.length; i++) {
        var frozen = st[i] ~/ 16;
        var lock = st[i] % 16 - 1;
        if (frozen > 0) frozen--;
        if (lock == dst.first) lock = -1;
        st[i] = _status(frozen, lock);
      }
    }
    return _State(next, st);
  }
}

class _State {
  final List<List<int>> b;
  final List<int> st;
  _State(this.b, this.st);

  /// 병 순서까지 구분하는 키 (경로의 병 번호가 그대로 맞도록)
  String get key => [for (int i = 0; i < b.length; i++) '${b[i].join('.')}~${st[i]}'].join('|');

  /// 병 순서와 상관없는 키 (같은 모양의 판을 두 번 보지 않게)
  String get canon => ([for (int i = 0; i < b.length; i++) '${b[i].join('.')}~${st[i]}']..sort()).join('|');
}
