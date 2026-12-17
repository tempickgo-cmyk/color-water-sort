import 'package:flutter/material.dart';

/// 월드 맵 지역. 20레벨마다 다음 지역, 우주 다음엔 다시 바다(2바퀴째)부터.
enum Region {
  ocean('푸른 바다', Icons.water_rounded, Color(0xFF0EA5E9), Color(0xFF0C4A6E), Color(0xFF082F49)),
  forest('반딧불 숲', Icons.forest_rounded, Color(0xFF22C55E), Color(0xFF14532D), Color(0xFF052E16)),
  desert('황금 사막', Icons.wb_sunny_rounded, Color(0xFFF59E0B), Color(0xFF9A3412), Color(0xFF431407)),
  snow('눈의 왕국', Icons.ac_unit_rounded, Color(0xFF93C5FD), Color(0xFF1E3A8A), Color(0xFF0F172A)),
  space('별빛 우주', Icons.rocket_launch_rounded, Color(0xFFA78BFA), Color(0xFF2E1065), Color(0xFF020617));

  const Region(this.label, this.icon, this.accent, this.top, this.bottom);
  final String label;
  final IconData icon;
  final Color accent; // 강조색
  final Color top; // 배경 위쪽
  final Color bottom; // 배경 아래쪽

  static const int levelsPerRegion = 20;

  /// 지역마다 마지막 레벨(20레벨마다)에 나오는 보스 이름
  String get bossName => const ['심해 소용돌이', '고목 정령', '모래 폭풍', '얼음 여왕', '블랙홀'][index];
}

/// 레벨이 속한 지역
Region regionForLevel(int level) {
  final idx = ((level < 1 ? 1 : level) - 1) ~/ Region.levelsPerRegion;
  return Region.values[idx % Region.values.length];
}

/// 레벨이 속한 지역 구간 번호 (0부터, 바퀴 수 포함)
int areaIndexOf(int level) => ((level < 1 ? 1 : level) - 1) ~/ Region.levelsPerRegion;

/// 몇 바퀴째인지 (1부터)
int lapOf(int level) => areaIndexOf(level) ~/ Region.values.length + 1;
