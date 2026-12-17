import 'package:flutter/material.dart';

/// 미션과 업적에 쓰는 기록 종류
enum Stat {
  bottles, // 병 완성
  clears, // 레벨 클리어 (오늘의 도전 포함)
  noHint, // 힌트 없이 클리어
  combo3, // 콤보 x3 이상
  boss, // 보스 격파
  daily, // 오늘의 도전 성공
  spin, // 행운 룰렛
  ice, // 얼음 병 녹이기
  lock, // 자물쇠 병 열기
  mystery, // 물음표 레벨 클리어
}

/// 오늘의 미션 하나
class MissionDef {
  final String id;
  final Stat stat;
  final int goal;
  final int coins;
  final String label;

  /// 이 레벨부터 나오는 미션 (얼음·자물쇠·물음표는 그 레벨이 나온 뒤부터)
  final int minLevel;
  const MissionDef(this.id, this.stat, this.goal, this.coins, this.label, {this.minLevel = 1});

  static const List<MissionDef> pool = [
    MissionDef('bottles15', Stat.bottles, 15, 60, '병 15개 완성하기'),
    MissionDef('bottles30', Stat.bottles, 30, 100, '병 30개 완성하기'),
    MissionDef('clears3', Stat.clears, 3, 60, '레벨 3번 깨기'),
    MissionDef('clears5', Stat.clears, 5, 100, '레벨 5번 깨기'),
    MissionDef('nohint2', Stat.noHint, 2, 80, '힌트 없이 2판 깨기'),
    MissionDef('combo3', Stat.combo3, 1, 80, '콤보 x3 만들기'),
    MissionDef('daily1', Stat.daily, 1, 120, '오늘의 도전 깨기'),
    MissionDef('spin1', Stat.spin, 1, 40, '행운 룰렛 돌리기'),
    MissionDef('ice2', Stat.ice, 2, 80, '얼음 병 2개 녹이기', minLevel: 9),
    MissionDef('lock1', Stat.lock, 1, 80, '자물쇠 병 1개 열기', minLevel: 19),
    MissionDef('mystery1', Stat.mystery, 1, 80, '물음표 레벨 깨기', minLevel: 10),
  ];

  static MissionDef? byId(String id) {
    for (final m in pool) {
      if (m.id == id) return m;
    }
    return null;
  }

  /// 오늘의 미션 3개 고르기: 날짜마다 같고, 종류가 겹치지 않고, 지금 레벨에서 할 수 있는 것만
  static List<MissionDef> pickFor(int dayNumber, int level) {
    final usable = [
      for (final m in pool)
        if (level >= m.minLevel) m
    ];
    final picked = <MissionDef>[];
    var seed = dayNumber * 2654435761 % 4294967296;
    var guard = 0;
    while (picked.length < 3 && guard++ < 200) {
      seed = (seed * 1103515245 + 12345) % 2147483648;
      final m = usable[seed % usable.length];
      if (picked.any((p) => p.stat == m.stat)) continue;
      picked.add(m);
    }
    return picked;
  }

  /// 3개를 모두 끝냈을 때 더 받는 보상
  static const int bonusCoins = 150;
  static const int bonusHints = 1;
}

/// 업적 배지 단계 (동 → 은 → 금 → 다이아 → 무지개)
const List<String> tierNames = ['동', '은', '금', '다이아', '무지개'];
const List<Color> tierColors = [
  Color(0xFFCD7F32),
  Color(0xFFCBD5E1),
  Color(0xFFFFD54F),
  Color(0xFF67E8F9),
  Color(0xFFF0ABFC),
];

/// 업적: 기록이 단계별 목표에 닿으면 배지와 보상
class Achievement {
  final String id;
  final String name;
  final IconData icon;

  /// null 이면 레벨·도감 세트처럼 GameData 에서 따로 셈
  final Stat? stat;
  final List<int> tiers;
  final String unit;
  const Achievement(this.id, this.name, this.icon, this.stat, this.tiers, this.unit);

  /// 단계별 보상 코인 (뒤 단계일수록 큼)
  int coinsFor(int tier) => 50 * (tier + 1) * (tier + 1);

  /// 단계별 힌트 쿠폰 (3단계부터 1개씩)
  int hintsFor(int tier) => tier >= 2 ? 1 : 0;

  static const List<Achievement> all = [
    Achievement('level', '레벨 탐험가', Icons.flag_rounded, null, [10, 25, 50, 100, 200], '레벨'),
    Achievement('bottles', '병 채우기 장인', Icons.local_drink_rounded, Stat.bottles, [50, 200, 500, 1000, 3000], '병'),
    Achievement('boss', '보스 사냥꾼', Icons.whatshot_rounded, Stat.boss, [1, 3, 5, 10], '번'),
    Achievement('daily', '매일 도전', Icons.event_available_rounded, Stat.daily, [1, 7, 30], '번'),
    Achievement('combo', '콤보 달인', Icons.bolt_rounded, Stat.combo3, [1, 10, 50], '번'),
    Achievement('ice', '얼음 깨기', Icons.ac_unit_rounded, Stat.ice, [5, 25, 100], '개'),
    Achievement('lock', '열쇠 장인', Icons.lock_open_rounded, Stat.lock, [5, 25, 100], '개'),
    Achievement('sets', '보물 수집가', Icons.auto_awesome_rounded, null, [1, 2, 3, 4], '세트'),
    Achievement('spin', '행운의 손', Icons.casino_rounded, Stat.spin, [5, 30, 100], '번'),
  ];
}
