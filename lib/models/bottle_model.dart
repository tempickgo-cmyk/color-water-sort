import 'dart:math' as math;

import 'package:flutter/material.dart';

class BottleModel {
  static const int maxCapacity = 4;

  /// 아래층(index 0)부터 위층(index n-1)까지 쌓인 색상 인덱스 리스트
  final List<int> layers;

  /// 물음표 레벨: 아래에서부터 가려진 칸 수. 맨 위 칸은 항상 보임.
  int hidden;

  /// 얼음 병: 다른 병을 이만큼 더 완성하면 녹음 (0이면 얼음 없음). 얼어 있는 동안은 붓지도 받지도 못함.
  int frozen;

  /// 자물쇠 병: 이 색의 병을 완성하면 열림 (-1이면 자물쇠 없음). 잠긴 동안은 붓지도 받지도 못함.
  int lockColor;

  /// 8차 커튼 병: 자물쇠처럼 [lockColor] 색 병을 완성하면 열리고, 그때까지 안이 천으로 가려짐
  bool curtain;

  /// 8차 바위 병: 바닥이 바위에 박혀 물을 받기만 하고 뺄 수는 없음. 다른 병을 이만큼 완성하면 부서짐 (0이면 없음)
  int rock;

  /// 8차 색 전용 병: 이 색 물만 받음 (-1이면 아무 색이나)
  int onlyColor;

  /// 8차 사슬 병: 이만큼 더 옮기면(어느 병이든) 사슬이 풀림 (0이면 없음). 묶인 동안은 붓지도 받지도 못함
  int chain;

  /// 8차 파이프: 이 병으로 들어가고 남은 물이 흘러갈 다음 병 번호 (-1이면 파이프 없음)
  int pipeNext;

  /// 8차 파이프 병: 위가 막혀 있어서 직접 받지 못하고 깔때기 병의 파이프로만 물을 받음
  bool capped;

  BottleModel({
    required List<int> layers,
    this.hidden = 0,
    this.frozen = 0,
    this.lockColor = -1,
    this.curtain = false,
    this.rock = 0,
    this.onlyColor = -1,
    this.chain = 0,
    this.pipeNext = -1,
    this.capped = false,
  }) : layers = List<int>.from(layers);

  BottleModel clone() => BottleModel(
        layers: List<int>.from(layers),
        hidden: hidden,
        frozen: frozen,
        lockColor: lockColor,
        curtain: curtain,
        rock: rock,
        onlyColor: onlyColor,
        chain: chain,
        pipeNext: pipeNext,
        capped: capped,
      );

  /// 얼음·자물쇠·커튼·사슬 때문에 지금은 손댈 수 없는 병
  bool get blocked => frozen > 0 || lockColor >= 0 || chain > 0;

  /// 물을 뺄 수 있는 병 (바위에 박힌 병은 못 뺌)
  bool get canSend => !blocked && rock == 0;

  /// 깔때기 병 (파이프의 시작)
  bool get isFunnel => pipeNext >= 0 && !capped;

  /// [color] 물을 지금 받을 수 있는지 (파이프로 받는 경우 포함, 막힌 뚜껑은 따로 봄)
  bool accepts(int color) =>
      !blocked && !isFull && (onlyColor < 0 || onlyColor == color) && (isEmpty || topColor == color);

  /// [to] 병에 부었을 때 물이 들어가는 병들: [to] 부터 파이프를 따라 차례로
  static List<int> receivers(List<BottleModel> bottles, int to) {
    final out = <int>[to];
    var k = bottles[to].pipeNext;
    while (k >= 0 && k < bottles.length && !out.contains(k)) {
      out.add(k);
      k = bottles[k].pipeNext;
    }
    return out;
  }

  /// [from] 에서 [to] 로 부을 때 어느 병에 몇 칸씩 들어가는지. 부을 수 없으면 빈 목록.
  /// 받을 수 있는 병부터 차례로 채우고, 남는 물은 파이프를 따라 다음 병으로 흘러감.
  static List<(int, int)> flowOf(List<BottleModel> bottles, int from, int to) {
    if (from == to || from < 0 || to < 0 || from >= bottles.length || to >= bottles.length) return const [];
    final src = bottles[from];
    final dst = bottles[to];
    if (src.isEmpty || !src.canSend || dst.blocked || dst.capped) return const [];
    // 12차: 완성된 병은 보물이 되어 자리를 떠나므로, 완성된 깔때기에는 더 붓지 못함 (힌트와 화면을 맞춤)
    if (dst.isCompleted || src.isCompleted) return const [];
    final color = src.topColor!;
    var left = src.topColorCount;
    final out = <(int, int)>[];
    for (final k in receivers(bottles, to)) {
      if (k == from) continue;
      final b = bottles[k];
      if (!b.accepts(color)) continue;
      final n = math.min(left, b.emptySpace);
      if (n <= 0) continue;
      out.add((k, n));
      left -= n;
      if (left == 0) break;
    }
    return out;
  }

  static bool canMove(List<BottleModel> bottles, int from, int to) => flowOf(bottles, from, to).isNotEmpty;

  /// 한 번의 이동을 모든 규칙대로 실행: 물 옮기기(파이프 포함), 물음표 드러내기, 사슬 줄이기,
  /// 완성된 병마다 얼음·자물쇠·커튼·바위 풀기. 부을 수 없으면 null.
  static MoveResult? move(List<BottleModel> bottles, int from, int to) {
    final flow = flowOf(bottles, from, to);
    if (flow.isEmpty) return null;
    final src = bottles[from];
    final color = src.topColor!;
    for (final (k, n) in flow) {
      for (int j = 0; j < n; j++) {
        src.layers.removeLast();
        bottles[k].layers.add(color);
      }
      bottles[k]._reveal();
    }
    src._reveal();
    for (final b in bottles) {
      if (b.chain > 0) b.chain--;
    }
    final completed = <int>[
      for (final (k, _) in flow)
        if (bottles[k].isCompleted) k
    ];
    for (int j = 0; j < completed.length; j++) {
      onBottleCompleted(bottles, color);
    }
    return MoveResult(color, flow, completed);
  }

  /// 병 하나가 [color] 색으로 완성됐을 때: 얼음 병은 한 겹 녹고, 그 색 자물쇠는 열림.
  /// 바뀐 병 번호와 종류(true = 다 녹음, false = 열림)를 돌려줌.
  static List<(int, bool)> onBottleCompleted(List<BottleModel> bottles, int color) {
    final changed = <(int, bool)>[];
    for (int i = 0; i < bottles.length; i++) {
      final b = bottles[i];
      if (b.frozen > 0) {
        b.frozen--;
        if (b.frozen == 0 && b.lockColor < 0) changed.add((i, true));
      }
      if (b.lockColor == color) {
        b.lockColor = -1;
        b.curtain = false;
        if (b.frozen == 0) changed.add((i, false));
      }
      if (b.rock > 0) b.rock--;
    }
    return changed;
  }

  /// i 번째 칸(아래가 0)이 가려져 있는지
  bool isHidden(int i) => i < hidden;

  /// 맨 위 칸이 바뀐 뒤 새로 맨 위가 된 칸을 드러냄. 완성된 병은 모두 드러냄.
  void _reveal() {
    if (hidden > layers.length - 1) hidden = layers.isEmpty ? 0 : layers.length - 1;
    if (hidden < 0) hidden = 0;
    if (isCompleted) hidden = 0;
  }

  bool get isEmpty => layers.isEmpty;
  bool get isFull => layers.length >= maxCapacity;
  int get emptySpace => maxCapacity - layers.length;
  int? get topColor => isEmpty ? null : layers.last;

  /// 같은 색으로 4칸이 모두 채워졌는지 확인
  bool get isCompleted {
    if (layers.length != maxCapacity) return false;
    final first = layers.first;
    return layers.every((c) => c == first);
  }

  /// 맨 위에서부터 연속된 같은 색깔 물의 개수
  int get topColorCount {
    if (isEmpty) return 0;
    final target = topColor!;
    int count = 0;
    for (int i = layers.length - 1; i >= 0; i--) {
      if (layers[i] == target) {
        count++;
      } else {
        break;
      }
    }
    return count;
  }

  /// 이 병에서 target 병으로 바로 부을 수 있는지 판정 (파이프는 [flowOf] 로)
  bool canPourInto(BottleModel target) {
    if (isEmpty) return false;
    if (!canSend || target.blocked || target.capped) return false;
    if (identical(this, target)) return false;
    return target.accepts(topColor!);
  }

  /// 실제 물 이동 실행 및 이동된 칸 수 반환
  int pourInto(BottleModel target) {
    if (!canPourInto(target)) return 0;
    final colorToMove = topColor!;
    final movableCount = topColorCount;
    final spaceAvailable = target.emptySpace;
    final actualMove = movableCount < spaceAvailable ? movableCount : spaceAvailable;

    for (int i = 0; i < actualMove; i++) {
      layers.removeLast();
      target.layers.add(colorToMove);
    }
    _reveal();
    target._reveal();
    return actualMove;
  }

  /// 게임 내 물 색상 팔레트 (최대 10색 지원)
  // 8차: 비슷해 보이던 색(앰버·오렌지, 시안·회색, 파랑·보라)을 서로 멀게 다시 고름
  static const List<Color> colorPalette = [
    Color(0xFFEF4444), // 0: 루비 레드
    Color(0xFF2563EB), // 1: 코발트 블루
    Color(0xFF10B981), // 2: 에메랄드 그린
    Color(0xFFFACC15), // 3: 레몬 옐로우
    Color(0xFF9333EA), // 4: 바이올렛 퍼플
    Color(0xFFF472B6), // 5: 체리 핑크
    Color(0xFF22D3EE), // 6: 시안 스카이
    Color(0xFFF97316), // 7: 탠저린 오렌지
    Color(0xFF84CC16), // 8: 라임 그린
    Color(0xFF92400E), // 9: 초콜릿 브라운
  ];
}

/// 한 번 옮긴 결과: 옮긴 색, 병마다 들어간 칸 수, 이번에 완성된 병들
class MoveResult {
  final int color;
  final List<(int, int)> flow;
  final List<int> completed;
  const MoveResult(this.color, this.flow, this.completed);
  int get total => flow.fold(0, (a, e) => a + e.$2);
}
