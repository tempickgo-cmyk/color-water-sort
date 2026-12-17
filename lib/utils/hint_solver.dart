import 'dart:collection';
import '../models/bottle_model.dart';

/// 지금 판에서 정답까지 가는 길을 찾아 "다음 한 수"를 알려 주는 힌트 계산기.
/// 별도 Isolate(compute)에서 돌리므로 입력과 출력은 단순한 리스트만 씁니다.
class HintSolver {
  static const int _cap = BottleModel.maxCapacity;
  static const int maxStates = 120000;

  /// [state] 병마다 아래→위 색 목록.
  /// 풀 수 있으면 정답까지의 이동을 [from, to, from, to, ...] 로, 막혔으면 빈 리스트.
  static List<int> solve(List<List<int>> state) {
    final start = [for (final b in state) List<int>.from(b)];
    if (_solved(start)) return const [];
    final startKey = _key(start);
    // 상태 키 → (이전 상태 키, from, to)
    final parent = HashMap<String, (String, int, int)>();
    final visited = HashSet<String>()..add(_canon(start));
    final stack = <(List<List<int>>, String)>[(start, startKey)];
    int explored = 0;
    while (stack.isNotEmpty && explored < maxStates) {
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
        if (visited.add(_canon(next))) {
          final nk = _key(next);
          parent[nk] = (key, m[0], m[1]);
          stack.add((next, nk));
        }
      }
    }
    return const [];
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

  static bool _solved(List<List<int>> s) =>
      s.every((b) => b.isEmpty || (b.length == _cap && b.every((c) => c == b.first)));

  /// 병 순서까지 구분하는 키 (경로의 병 번호가 그대로 맞도록)
  static String _key(List<List<int>> s) => [for (final b in s) b.join('.')].join('|');

  /// 병 순서와 상관없는 키 (같은 모양의 판을 두 번 보지 않게)
  static String _canon(List<List<int>> s) => ([for (final b in s) b.join('.')]..sort()).join('|');

  static int _topRun(List<int> b) {
    if (b.isEmpty) return 0;
    int n = 1;
    for (int i = b.length - 2; i >= 0 && b[i] == b.last; i--) {
      n++;
    }
    return n;
  }

  /// 쓸모 있는 이동만 (좋은 수부터 정렬)
  static List<List<int>> _moves(List<List<int>> s) {
    final out = <(int, List<int>)>[];
    for (int a = 0; a < s.length; a++) {
      bool emptyTried = false;
      final src = s[a];
      if (src.isEmpty) continue;
      final run = _topRun(src);
      final srcUniform = run == src.length;
      if (srcUniform && src.length == _cap) continue; // 이미 완성된 병
      for (int b = 0; b < s.length; b++) {
        if (a == b) continue;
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
        // 대상이 완성되는 수, 출발 병을 비우는 수를 먼저
        int score = 2;
        if (dst.length + moved == _cap && _topRun(dst) == dst.length) score = 4;
        if (moved == run && run == src.length) score = 3;
        out.add((score, [a, b]));
      }
    }
    out.sort((x, y) => y.$1.compareTo(x.$1));
    return [for (final e in out) e.$2];
  }

  static List<List<int>> _apply(List<List<int>> s, int a, int b) {
    final next = [for (final x in s) List<int>.from(x)];
    final run = _topRun(next[a]);
    final space = _cap - next[b].length;
    final n = run < space ? run : space;
    for (int k = 0; k < n; k++) {
      next[b].add(next[a].removeLast());
    }
    return next;
  }
}
