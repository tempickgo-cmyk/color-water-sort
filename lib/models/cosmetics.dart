import 'package:flutter/material.dart';

/// 병 모양 스킨
enum BottleSkin {
  tube('기본 시험관', 0),
  flask('둥근 플라스크', 300),
  diamond('다이아몬드 병', 800);

  const BottleSkin(this.label, this.price);
  final String label;
  final int price;
}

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
