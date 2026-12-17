import 'package:flutter/material.dart';

/// 병 모양 스킨
enum BottleSkin {
  tube('기본 시험관', 0),
  flask('둥근 플라스크', 300),
  diamond('다이아몬드 병', 800),
  heart('하트 병', 500),
  star('별 병', 600),
  drop('물방울 병', 400),
  // 5차: 새 병 디자인
  gourd('호리병', 450),
  vase('항아리 병', 550),
  potion('마법 물약병', 650),
  hourglass('모래시계 병', 700),
  // 10차: 새 병 디자인 4종
  bell('종 병', 340),
  lantern('등불 병', 520),
  rocket('로켓 병', 620),
  crystal('크리스탈 병', 780);

  const BottleSkin(this.label, this.price);
  final String label;
  final int price;

  /// 완성됐을 때 닫히는 마개 모양
  CapStyle get cap => switch (this) {
        BottleSkin.diamond || BottleSkin.hourglass || BottleSkin.crystal || BottleSkin.lantern => CapStyle.golden,
        BottleSkin.heart => CapStyle.heart,
        BottleSkin.star => CapStyle.star,
        BottleSkin.potion => CapStyle.gem,
        _ => CapStyle.cork,
      };

  /// 황금빛 마개를 쓰는 고급 병
  bool get goldenCap => cap != CapStyle.cork;

  /// 8차: 등급 (0 기본, 1 일반, 2 희귀, 3 영웅, 4 전설). 상점 희귀도와 같은 기준(가격).
  /// 등급이 오를수록 게임 화면과 상점에서 이펙트가 더해짐.
  int get tier => price <= 0
      ? 0
      : price <= 350
          ? 1
          : price <= 550
              ? 2
              : price <= 650
                  ? 3
                  : 4;
}

/// 마개 종류: 코르크, 황금 캡, 보석 마개, 하트 마개, 별 마개
enum CapStyle { cork, golden, gem, heart, star }

/// 배경 테마
enum BgTheme {
  midnight('딥 미드나잇', 0),
  aurora('몽환적 오로라', 300),
  wood('따뜻한 우드 테이블', 500);

  const BgTheme(this.label, this.price);
  final String label;
  final int price;

  /// 테마별 버튼·패널 강조색
  Color get accent => switch (this) {
        BgTheme.midnight => const Color(0xFF6366F1),
        BgTheme.aurora => const Color(0xFF22D3EE),
        BgTheme.wood => const Color(0xFFF59E0B),
      };

  /// 테마별 반투명 패널색
  Color get panel => switch (this) {
        BgTheme.midnight => const Color(0xFF1E293B),
        BgTheme.aurora => const Color(0xFF2E1065),
        BgTheme.wood => const Color(0xFF3B2414),
      };
}
