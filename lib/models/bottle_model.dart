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

  BottleModel({required List<int> layers, this.hidden = 0, this.frozen = 0, this.lockColor = -1})
      : layers = List<int>.from(layers);

  BottleModel clone() =>
      BottleModel(layers: List<int>.from(layers), hidden: hidden, frozen: frozen, lockColor: lockColor);

  /// 얼음이나 자물쇠 때문에 지금은 손댈 수 없는 병
  bool get blocked => frozen > 0 || lockColor >= 0;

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
        if (b.frozen == 0) changed.add((i, false));
      }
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

  /// 이 병에서 target 병으로 물을 부을 수 있는지 판정
  bool canPourInto(BottleModel target) {
    if (isEmpty) return false;
    if (blocked || target.blocked) return false;
    if (target.isFull) return false;
    if (identical(this, target)) return false;
    if (target.isEmpty) return true;
    return topColor == target.topColor;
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
  static const List<Color> colorPalette = [
    Color(0xFFEF4444), // 0: 루비 레드
    Color(0xFF3B82F6), // 1: 코발트 블루
    Color(0xFF10B981), // 2: 에메랄드 그린
    Color(0xFFF59E0B), // 3: 앰버 옐로우
    Color(0xFF8B5CF6), // 4: 바이올렛 퍼플
    Color(0xFFEC4899), // 5: 핫 핑크
    Color(0xFF06B6D4), // 6: 시안 스카이
    Color(0xFFF97316), // 7: 탠저린 오렌지
    Color(0xFF84CC16), // 8: 라임 그린
    Color(0xFF64748B), // 9: 슬레이트 그레이
  ];
}
