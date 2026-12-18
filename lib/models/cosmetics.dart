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
  crystal('크리스탈 병', 780),
  // 12차: 새 병 디자인 10종 (일반 3, 희귀 3, 영웅 2, 전설 2)
  pear('서양배 병', 260),
  milk('우유병', 300),
  cloud('구름 병', 340),
  snowman('눈사람 병', 420),
  tower('성탑 병', 480),
  pumpkin('호박 병', 540),
  perfume('향수병', 600),
  moon('달빛 병', 640),
  phoenix('불사조 병', 850),
  planet('행성 구슬병', 950);

  const BottleSkin(this.label, this.price);
  final String label;
  final int price;

  /// 완성됐을 때 닫히는 마개 모양
  CapStyle get cap => switch (this) {
        BottleSkin.diamond ||
        BottleSkin.hourglass ||
        BottleSkin.crystal ||
        BottleSkin.lantern ||
        BottleSkin.tower ||
        BottleSkin.planet =>
          CapStyle.golden,
        BottleSkin.heart => CapStyle.heart,
        BottleSkin.star || BottleSkin.moon => CapStyle.star,
        BottleSkin.potion || BottleSkin.perfume => CapStyle.gem,
        BottleSkin.pumpkin || BottleSkin.pear => CapStyle.flower,
        BottleSkin.phoenix => CapStyle.crown,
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

/// 마개 종류: 코르크, 황금 캡, 보석 마개, 하트 마개, 별 마개, 11차: 꽃 마개, 왕관 마개
enum CapStyle { cork, golden, gem, heart, star, flower, crown }

/// 11차: 상점에서 사는 마개. auto는 병마다 정해진 마개를 그대로 씀
enum CapPick {
  auto('병에 맞춤', 0, null),
  cork('나무 코르크', 120, CapStyle.cork),
  golden('황금 캡', 300, CapStyle.golden),
  heart('하트 마개', 380, CapStyle.heart),
  star('별 마개', 380, CapStyle.star),
  gem('보석 마개', 450, CapStyle.gem),
  flower('꽃 마개', 520, CapStyle.flower),
  crown('왕관 마개', 680, CapStyle.crown);

  const CapPick(this.label, this.price, this.style);
  final String label;
  final int price;
  final CapStyle? style;

  /// 이 선택으로 병에 실제로 닫히는 마개
  CapStyle capFor(BottleSkin skin) => style ?? skin.cap;
}

/// 11차: 물을 따를 때 물줄기를 따라 흩날리는 효과
enum PourTrail {
  none('효과 없음', 0),
  sparkle('반짝이 가루', 250),
  bubbles('비눗방울', 300),
  hearts('하트 뿅뿅', 400),
  petals('벚꽃잎', 500),
  rainbow('무지개 물줄기', 550),
  galaxy('은하수 별가루', 750);

  const PourTrail(this.label, this.price);
  final String label;
  final int price;
}

/// 11차: 한 번 쓰면 없어지는 아이템 묶음
enum ShopItem {
  hint1('힌트 1개', 80, '막힐 때 다음 수를 알려 줘요'),
  hint5('힌트 5개 묶음', 350, '한 개씩 살 때보다 50코인 아껴요'),
  bottle3('빈 병 쿠폰 3장', 240, '광고 없이 빈 병을 하나 더 놓아요'),
  undo5('되돌리기 쿠폰 5장', 150, '되돌리기를 다 쓴 뒤에도 광고 없이 한 수 무르기');

  const ShopItem(this.label, this.price, this.desc);
  final String label;
  final int price;
  final String desc;
}

/// 배경 테마
enum BgTheme {
  midnight('딥 미드나잇', 0),
  aurora('몽환적 오로라', 300),
  wood('따뜻한 우드 테이블', 500),
  // 11차: 새 배경 3종
  sakura('벚꽃 정원', 400),
  sunset('노을 바닷가', 450),
  galaxy('은하수 밤하늘', 700);

  const BgTheme(this.label, this.price);
  final String label;
  final int price;

  /// 테마별 버튼·패널 강조색
  Color get accent => switch (this) {
        BgTheme.midnight => const Color(0xFF6366F1),
        BgTheme.aurora => const Color(0xFF22D3EE),
        BgTheme.wood => const Color(0xFFF59E0B),
        BgTheme.sakura => const Color(0xFFF472B6),
        BgTheme.sunset => const Color(0xFFFB923C),
        BgTheme.galaxy => const Color(0xFFA78BFA),
      };

  /// 테마별 반투명 패널색
  Color get panel => switch (this) {
        BgTheme.midnight => const Color(0xFF1E293B),
        BgTheme.aurora => const Color(0xFF2E1065),
        BgTheme.wood => const Color(0xFF3B2414),
        BgTheme.sakura => const Color(0xFF4A1D3A),
        BgTheme.sunset => const Color(0xFF3B1A2E),
        BgTheme.galaxy => const Color(0xFF1A1240),
      };
}
