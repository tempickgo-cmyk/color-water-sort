import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 12차: 스테이지 보석. 가운데 큰 병 속에 들어 있다가, 병이 '팡' 터지면 꺼내서 보석 상자(도감)에 모음.
/// 보석 12가지 x 모양 6가지 = 72가지. 1~72레벨은 레벨마다 서로 다른 보석이 들어 있음.
enum GemKind {
  ruby('루비', Color(0xFFE11D48), Color(0xFFFFC2D1)),
  sapphire('사파이어', Color(0xFF1D4ED8), Color(0xFFBFD7FF)),
  emerald('에메랄드', Color(0xFF059669), Color(0xFFB6F5D8)),
  topaz('토파즈', Color(0xFFF59E0B), Color(0xFFFFE9A8)),
  amethyst('자수정', Color(0xFF7C3AED), Color(0xFFE2D4FF)),
  rose('로즈쿼츠', Color(0xFFF472B6), Color(0xFFFFE0F0)),
  aquamarine('아쿠아마린', Color(0xFF06B6D4), Color(0xFFCFFAFE)),
  citrine('시트린', Color(0xFFEAB308), Color(0xFFFFF7C2)),
  peridot('페리도트', Color(0xFF65A30D), Color(0xFFE4F9B5)),
  garnet('가넷', Color(0xFF9F1239), Color(0xFFF9A8B8)),
  opal('오팔', Color(0xFF93C5FD), Color(0xFFFFFFFF)),
  diamond('다이아몬드', Color(0xFFCBD5E1), Color(0xFFFFFFFF));

  const GemKind(this.label, this.color, this.light);
  final String label;
  final Color color;
  final Color light;
}

enum GemCut {
  round('라운드'),
  oval('오벌'),
  heart('하트'),
  pear('물방울'),
  cushion('쿠션'),
  marquise('마키즈');

  const GemCut(this.label);
  final String label;
}

class StageGem {
  final GemKind kind;
  final GemCut cut;
  const StageGem(this.kind, this.cut);

  String get id => '${kind.name}.${cut.name}';
  String get name => '${kind.label} ${cut.label}';

  static int get total => GemKind.values.length * GemCut.values.length;

  /// 레벨마다 정해진 보석. 1~72레벨은 모두 다르고, 이웃한 레벨끼리 색과 모양이 다름.
  static StageGem forLevel(int level) {
    final l = math.max(1, level) - 1;
    final k = l % GemKind.values.length;
    final a = (l ~/ GemKind.values.length) % GemCut.values.length;
    return StageGem(GemKind.values[k], GemCut.values[(a + k) % GemCut.values.length]);
  }

  static StageGem? fromId(String id) {
    final parts = id.split('.');
    if (parts.length != 2) return null;
    for (final k in GemKind.values) {
      if (k.name != parts[0]) continue;
      for (final c in GemCut.values) {
        if (c.name == parts[1]) return StageGem(k, c);
      }
    }
    return null;
  }

  static List<StageGem> get all => [
        for (final k in GemKind.values)
          for (final c in GemCut.values) StageGem(k, c)
      ];

  @override
  bool operator ==(Object other) => other is StageGem && other.kind == kind && other.cut == cut;

  @override
  int get hashCode => Object.hash(kind, cut);
}
