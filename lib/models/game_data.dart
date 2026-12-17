import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cosmetics.dart';

/// 진행도·코인·스킨·테마·설정을 기기에 저장하고 화면들에 알려 주는 저장소
class GameData extends ChangeNotifier {
  GameData._();
  static final GameData instance = GameData._();

  static const _kLevel = 'water_sort_level';
  static const _kCoins = 'water_sort_coins';
  static const _kSkins = 'water_sort_owned_skins';
  static const _kThemes = 'water_sort_owned_themes';
  static const _kSkin = 'water_sort_skin';
  static const _kTheme = 'water_sort_theme';
  static const _kSound = 'water_sort_sound_on';
  static const _kVibration = 'water_sort_vibration_on';
  static const _kMusic = 'water_sort_music_on';
  static const _kMix = 'water_sort_mix_shapes';
  static const _kDailyDate = 'water_sort_daily_date';
  static const _kDailyStreak = 'water_sort_daily_streak';
  static const _kTreasures = 'water_sort_treasures';
  // 6차
  static const _kTreasureCounts = 'water_sort_treasure_counts';
  static const _kClaimedSets = 'water_sort_claimed_sets';
  static const _kChallengeDate = 'water_sort_challenge_date';
  static const _kChallengeWins = 'water_sort_challenge_wins';
  static const _kSpinDate = 'water_sort_spin_date';
  static const _kAdSpinDate = 'water_sort_ad_spin_date';
  static const _kHintTokens = 'water_sort_hint_tokens';
  static const _kMapBg = 'water_sort_map_background';

  /// 보물 색 가짓수 (물 색 10가지)
  static const int treasureColors = 10;

  /// 오늘의 도전 보상
  static const int challengeReward = 300;

  /// 출석 보상 (1~7일차, 7일 뒤엔 다시 1일차)
  static const List<int> dailyRewards = [30, 40, 50, 70, 90, 120, 200];

  SharedPreferences? _prefs;

  int level = 1;
  int coins = 0;
  Set<BottleSkin> ownedSkins = {BottleSkin.tube};
  Set<BgTheme> ownedThemes = {BgTheme.midnight};
  BottleSkin skin = BottleSkin.tube;
  BgTheme theme = BgTheme.midnight;
  bool soundOn = true;
  bool vibrationOn = true;
  bool musicOn = true;

  /// 한 판에 내가 가진 병 모양을 섞어서 내기
  bool mixShapes = true;

  /// 마지막으로 출석 보상을 받은 날 (yyyy-mm-dd), 연속 출석 일수
  String dailyDate = '';
  int dailyStreak = 0;

  /// 지금까지 모은 보물 수 (병을 완성할 때마다 하나)
  int treasures = 0;

  /// 색(보물 종류)별로 모은 수
  List<int> treasureCounts = List.filled(treasureColors, 0);

  /// 보상을 받은 도감 세트 id
  Set<String> claimedSets = {};

  /// 오늘의 도전을 마지막으로 깬 날, 지금까지 깬 횟수
  String challengeDate = '';
  int challengeWins = 0;

  /// 행운 룰렛: 무료로 돌린 날, 광고로 돌린 날
  String spinDate = '';
  String adSpinDate = '';

  /// 룰렛 등으로 받은 힌트 (광고 없이 쓰는 힌트)
  int hintTokens = 0;

  /// 게임 중에 월드 맵 지역 배경 쓰기
  bool mapBackground = true;

  /// 테스트에서 날짜를 바꿔 볼 수 있게
  @visibleForTesting
  static DateTime Function() now = DateTime.now;

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _prefs = p;
      level = p.getInt(_kLevel) ?? 1;
      coins = p.getInt(_kCoins) ?? 0;
      ownedSkins = {
        BottleSkin.tube,
        ...?p.getStringList(_kSkins)?.map(_skinByName).whereType<BottleSkin>(),
      };
      ownedThemes = {
        BgTheme.midnight,
        ...?p.getStringList(_kThemes)?.map(_themeByName).whereType<BgTheme>(),
      };
      skin = _skinByName(p.getString(_kSkin) ?? '') ?? BottleSkin.tube;
      theme = _themeByName(p.getString(_kTheme) ?? '') ?? BgTheme.midnight;
      if (!ownedSkins.contains(skin)) skin = BottleSkin.tube;
      if (!ownedThemes.contains(theme)) theme = BgTheme.midnight;
      soundOn = p.getBool(_kSound) ?? true;
      vibrationOn = p.getBool(_kVibration) ?? true;
      musicOn = p.getBool(_kMusic) ?? true;
      mixShapes = p.getBool(_kMix) ?? true;
      dailyDate = p.getString(_kDailyDate) ?? '';
      dailyStreak = p.getInt(_kDailyStreak) ?? 0;
      treasures = p.getInt(_kTreasures) ?? 0;
      final counts = p.getStringList(_kTreasureCounts) ?? const [];
      treasureCounts =
          List.generate(treasureColors, (i) => i < counts.length ? math.max(0, int.tryParse(counts[i]) ?? 0) : 0);
      claimedSets = {...?p.getStringList(_kClaimedSets)};
      challengeDate = p.getString(_kChallengeDate) ?? '';
      challengeWins = p.getInt(_kChallengeWins) ?? 0;
      spinDate = p.getString(_kSpinDate) ?? '';
      adSpinDate = p.getString(_kAdSpinDate) ?? '';
      hintTokens = math.max(0, p.getInt(_kHintTokens) ?? 0);
      mapBackground = p.getBool(_kMapBg) ?? true;
      if (level < 1) level = 1;
      if (coins < 0) coins = 0;
    } catch (_) {
      // 저장소를 못 읽어도 기본값으로 게임 진행
    }
    notifyListeners();
  }

  static BottleSkin? _skinByName(String n) {
    for (final s in BottleSkin.values) {
      if (s.name == n) return s;
    }
    return null;
  }

  static BgTheme? _themeByName(String n) {
    for (final t in BgTheme.values) {
      if (t.name == n) return t;
    }
    return null;
  }

  Future<void> _save() async {
    final p = _prefs ??= await SharedPreferences.getInstance();
    await p.setInt(_kLevel, level);
    await p.setInt(_kCoins, coins);
    await p.setStringList(_kSkins, ownedSkins.map((e) => e.name).toList());
    await p.setStringList(_kThemes, ownedThemes.map((e) => e.name).toList());
    await p.setString(_kSkin, skin.name);
    await p.setString(_kTheme, theme.name);
    await p.setBool(_kSound, soundOn);
    await p.setBool(_kVibration, vibrationOn);
    await p.setBool(_kMusic, musicOn);
    await p.setBool(_kMix, mixShapes);
    await p.setString(_kDailyDate, dailyDate);
    await p.setInt(_kDailyStreak, dailyStreak);
    await p.setInt(_kTreasures, treasures);
    await p.setStringList(_kTreasureCounts, treasureCounts.map((e) => '$e').toList());
    await p.setStringList(_kClaimedSets, claimedSets.toList());
    await p.setString(_kChallengeDate, challengeDate);
    await p.setInt(_kChallengeWins, challengeWins);
    await p.setString(_kSpinDate, spinDate);
    await p.setString(_kAdSpinDate, adSpinDate);
    await p.setInt(_kHintTokens, hintTokens);
    await p.setBool(_kMapBg, mapBackground);
  }

  Future<void>? _saving;
  bool _saveAgain = false;

  /// 저장이 겹치지 않도록 하나씩 (빠르게 여러 번 바뀌어도 마지막 값이 남음)
  void _changed() {
    notifyListeners();
    if (_saving != null) {
      _saveAgain = true;
      return;
    }
    _saving = () async {
      do {
        _saveAgain = false;
        try {
          await _save();
        } catch (_) {
          // 저장 실패는 다음 변경 때 다시 시도
        }
      } while (_saveAgain);
      _saving = null;
    }();
  }

  void setLevel(int value) {
    level = math.max(1, value);
    _changed();
  }

  /// 레벨을 깼을 때: 이미 깬 레벨을 다시 해도 진행도가 내려가지 않음
  void completeLevel(int cleared) {
    if (cleared + 1 > level) {
      level = cleared + 1;
      _changed();
    }
  }

  void addTreasures(int amount) {
    treasures = math.max(0, treasures + amount);
    _changed();
  }

  /// 한 판을 깨고 모은 보물(색 번호들)을 도감에 넣음
  void collectTreasures(Iterable<int> colors) {
    var n = 0;
    for (final c in colors) {
      if (c < 0 || c >= treasureColors) continue;
      treasureCounts[c]++;
      n++;
    }
    if (n == 0) return;
    treasures += n;
    _changed();
  }

  bool canClaimSet(TreasureSet set) => !claimedSets.contains(set.id) && set.progressOf(treasureCounts) >= 1;

  /// 도감 세트 보상 받기. 받은 것 설명을 돌려줌 (못 받으면 null)
  String? claimSet(TreasureSet set) {
    if (!canClaimSet(set)) return null;
    claimedSets.add(set.id);
    final parts = <String>[];
    final skinReward = set.skin;
    final themeReward = set.theme;
    if (skinReward != null) {
      if (ownedSkins.contains(skinReward)) {
        coins += skinReward.price;
        parts.add('${skinReward.label} 대신 ${skinReward.price}코인');
      } else {
        ownedSkins.add(skinReward);
        parts.add(skinReward.label);
      }
    }
    if (themeReward != null) {
      if (ownedThemes.contains(themeReward)) {
        coins += themeReward.price;
        parts.add('${themeReward.label} 대신 ${themeReward.price}코인');
      } else {
        ownedThemes.add(themeReward);
        parts.add('${themeReward.label} 배경');
      }
    }
    coins += set.coins;
    parts.add('${set.coins}코인');
    _changed();
    return parts.join(' + ');
  }

  // ───────────── 오늘의 도전 ─────────────

  /// 오늘 날짜 번호 (2024-01-01 부터 며칠째인지, 기기 시간대 기준)
  int get todayNumber {
    final d = now();
    return DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(2024, 1, 1)).inDays;
  }

  bool get challengeDoneToday => challengeDate == _dateKey(now());

  /// 오늘의 도전 성공. 보상 코인을 돌려줌 (이미 깼으면 0)
  int completeChallenge() {
    if (challengeDoneToday) return 0;
    challengeDate = _dateKey(now());
    challengeWins++;
    coins += challengeReward;
    _changed();
    return challengeReward;
  }

  // ───────────── 행운 룰렛 ─────────────

  bool get freeSpinReady => spinDate != _dateKey(now());
  bool get adSpinReady => adSpinDate != _dateKey(now());

  void useFreeSpin() {
    spinDate = _dateKey(now());
    _changed();
  }

  void useAdSpin() {
    adSpinDate = _dateKey(now());
    _changed();
  }

  void addHintTokens(int n) {
    hintTokens = math.max(0, hintTokens + n);
    _changed();
  }

  /// 힌트 쿠폰 하나 쓰기. 없으면 false
  bool useHintToken() {
    if (hintTokens <= 0) return false;
    hintTokens--;
    _changed();
    return true;
  }

  void setMapBackground(bool v) {
    mapBackground = v;
    _changed();
  }

  void addCoins(int amount) {
    coins += amount;
    _changed();
  }

  /// 코인으로 구매. 성공하면 true
  bool buySkin(BottleSkin s) {
    if (ownedSkins.contains(s) || coins < s.price) return false;
    coins -= s.price;
    ownedSkins.add(s);
    skin = s;
    _changed();
    return true;
  }

  bool buyTheme(BgTheme t) {
    if (ownedThemes.contains(t) || coins < t.price) return false;
    coins -= t.price;
    ownedThemes.add(t);
    theme = t;
    _changed();
    return true;
  }

  /// 보상형 광고 시청으로 잠금 해제
  void unlockSkin(BottleSkin s) {
    ownedSkins.add(s);
    skin = s;
    _changed();
  }

  void unlockTheme(BgTheme t) {
    ownedThemes.add(t);
    theme = t;
    _changed();
  }

  void selectSkin(BottleSkin s) {
    if (!ownedSkins.contains(s)) return;
    skin = s;
    _changed();
  }

  void selectTheme(BgTheme t) {
    if (!ownedThemes.contains(t)) return;
    theme = t;
    _changed();
  }

  void setSound(bool v) {
    soundOn = v;
    _changed();
  }

  void setVibration(bool v) {
    vibrationOn = v;
    _changed();
  }

  void setMusic(bool v) {
    musicOn = v;
    _changed();
  }

  void setMixShapes(bool v) {
    mixShapes = v;
    _changed();
  }

  /// 판에 쓸 병 모양 목록. 섞기가 켜져 있고 2개 이상 가지고 있으면 가진 모양 전부,
  /// 아니면 고른 모양 하나. 5레벨마다 나오는 스페셜 스테이지는 모든 모양을 섞음.
  List<BottleSkin> shapesForLevel(int lvl) {
    if (isSpecialLevel(lvl)) return BottleSkin.values;
    if (mixShapes && ownedSkins.length > 1) {
      return [skin, ...BottleSkin.values.where((s) => s != skin && ownedSkins.contains(s))];
    }
    return [skin];
  }

  static bool isSpecialLevel(int lvl) => lvl % 5 == 0;

  static String _dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  bool get canClaimDaily => dailyDate != _dateKey(now());

  /// 오늘 받으면 몇 일차인지 (0부터)
  int get nextDailyIndex {
    final today = now();
    final yesterday = _dateKey(DateTime(today.year, today.month, today.day - 1));
    if (dailyDate == yesterday) return dailyStreak % dailyRewards.length;
    if (dailyDate == _dateKey(today)) return (dailyStreak - 1) % dailyRewards.length;
    return 0;
  }

  /// 출석 보상 받기. 받은 코인 수를 돌려줌 (이미 받았으면 0)
  int claimDaily({int multiplier = 1}) {
    if (!canClaimDaily) return 0;
    final idx = nextDailyIndex;
    final amount = dailyRewards[idx] * multiplier;
    dailyStreak = idx + 1;
    dailyDate = _dateKey(now());
    coins += amount;
    _changed();
    return amount;
  }

  /// 테스트용 초기화
  @visibleForTesting
  void resetForTest() {
    level = 1;
    coins = 0;
    ownedSkins = {BottleSkin.tube};
    ownedThemes = {BgTheme.midnight};
    skin = BottleSkin.tube;
    theme = BgTheme.midnight;
    soundOn = true;
    vibrationOn = true;
    musicOn = true;
    mixShapes = true;
    dailyDate = '';
    dailyStreak = 0;
    treasures = 0;
    treasureCounts = List.filled(treasureColors, 0);
    claimedSets = {};
    challengeDate = '';
    challengeWins = 0;
    spinDate = '';
    adSpinDate = '';
    hintTokens = 0;
    mapBackground = true;
  }
}

/// 보물 도감 세트: 정해진 보물을 모으면 특별한 병이나 배경을 줌
class TreasureSet {
  final String id;
  final String name;
  final List<int> colors; // 필요한 보물 색 번호
  final int need; // 색마다 필요한 수
  final BottleSkin? skin;
  final BgTheme? theme;
  final int coins;
  const TreasureSet(this.id, this.name, this.colors, this.need, {this.skin, this.theme, this.coins = 0});

  /// 0..1 진행도 (색마다 need 개까지만 셈)
  double progressOf(List<int> counts) {
    var have = 0;
    for (final c in colors) {
      have += math.min(need, c < counts.length ? counts[c] : 0);
    }
    return have / (colors.length * need);
  }

  static const List<TreasureSet> all = [
    TreasureSet('gems', '보석 세트', [0, 6, 8], 3, skin: BottleSkin.diamond, coins: 200),
    TreasureSet('royal', '왕실 세트', [1, 3, 9], 3, skin: BottleSkin.hourglass, coins: 200),
    TreasureSet('magic', '마법 세트', [4, 5, 7], 3, skin: BottleSkin.potion, coins: 200),
    TreasureSet('legend', '전설 세트', [0, 1, 2, 3, 4, 5, 6, 7, 8, 9], 5, theme: BgTheme.aurora, coins: 1000),
  ];
}
