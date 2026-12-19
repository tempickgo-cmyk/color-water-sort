import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cosmetics.dart';
import 'gems.dart';
import 'missions.dart';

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
  static const _kGems = 'water_sort_gems';
  static const _kClaimedSets = 'water_sort_claimed_sets';
  static const _kChallengeDate = 'water_sort_challenge_date';
  static const _kChallengeWins = 'water_sort_challenge_wins';
  static const _kSpinDate = 'water_sort_spin_date';
  static const _kAdSpinDate = 'water_sort_ad_spin_date';
  static const _kHintTokens = 'water_sort_hint_tokens';
  static const _kMapBg = 'water_sort_map_background';
  // 7차
  static const _kStatTotal = 'water_sort_stat_total';
  static const _kStatToday = 'water_sort_stat_today';
  static const _kMissionDate = 'water_sort_mission_date';
  static const _kMissionIds = 'water_sort_mission_ids';
  static const _kMissionClaimed = 'water_sort_mission_claimed';
  static const _kMissionBonus = 'water_sort_mission_bonus';
  static const _kAchClaimed = 'water_sort_ach_claimed';
  static const _kTutorial = 'water_sort_tutorial_done';
  static const _kNotif = 'water_sort_notif_on';
  static const _kNotifAsked = 'water_sort_notif_asked';
  static const _kPourSpeed = 'water_sort_pour_speed';
  static const _kPourSpeedReset13 = 'water_sort_pour_speed_reset13';
  static const _kTaBest = 'water_sort_time_attack_best';
  // 11차
  static const _kCaps = 'water_sort_owned_caps';
  static const _kCap = 'water_sort_cap';
  static const _kTrails = 'water_sort_owned_trails';
  static const _kTrail = 'water_sort_trail';
  static const _kBottleCoupons = 'water_sort_bottle_coupons';
  static const _kUndoCoupons = 'water_sort_undo_coupons';

  /// 보스 격파 보상
  static const int bossCoins = 500;
  static const int bossHints = 3;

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

  /// 12차: 스테이지 보석 수집 (보석 id → 꺼낸 횟수)
  Map<String, int> gemCounts = {};

  /// 한 보석의 여섯 가지 모양을 다 모으면 받는 코인
  static const int gemRowBonus = 150;

  int get gemsFound => gemCounts.length;

  /// 날짜마다 바뀌는 번호 (오늘의 도전 보석)
  int get dayNumber => now().difference(DateTime(2026)).inDays.abs() + 1;
  int gemCount(StageGem g) => gemCounts[g.id] ?? 0;
  int gemCutsOf(GemKind k) => GemCut.values.where((c) => gemCounts.containsKey(StageGem(k, c).id)).length;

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

  /// 기록 (전체, 오늘)
  Map<Stat, int> statTotal = {};
  Map<Stat, int> statToday = {};

  /// 오늘의 미션: 고른 날, 미션 id 3개, 보상 받은 번호, 3개 모두 끝낸 보너스
  String missionDate = '';
  List<String> missionIds = [];
  Set<int> missionClaimed = {};
  bool missionBonus = false;

  /// 업적마다 보상 받은 단계 수
  Map<String, int> achClaimed = {};

  /// 1레벨 손가락 튜토리얼을 봤는지
  bool tutorialDone = false;

  /// 알림 (오늘의 도전, 룰렛) 켜기, 알림 안내를 이미 했는지
  bool notifOn = true;
  bool notifAsked = false;

  /// 붓기 속도: 0 느리게(기본), 1 보통, 2 빠르게
  int pourSpeed = 1; // 13차: 기본은 보통 (12차의 빠르게와 같은 빠르기)

  /// 8차: 타임어택 최고 기록 (한 번에 깬 판 수)
  int timeAttackBest = 0;

  /// 11차: 산 마개와 고른 마개, 산 물줄기 효과와 고른 효과
  Set<CapPick> ownedCaps = {CapPick.auto};
  CapPick capPick = CapPick.auto;
  Set<PourTrail> ownedTrails = {PourTrail.none};
  PourTrail trail = PourTrail.none;

  /// 11차: 광고 없이 쓰는 빈 병 쿠폰, 되돌리기 쿠폰
  int bottleCoupons = 0;
  int undoCoupons = 0;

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
      gemCounts = {
        for (final e in p.getStringList(_kGems) ?? const <String>[])
          if (e.contains(':') && StageGem.fromId(e.split(':').first) != null)
            e.split(':').first: math.max(1, int.tryParse(e.split(':').last) ?? 1)
      };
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
      statTotal = _readStats(p.getStringList(_kStatTotal));
      statToday = _readStats(p.getStringList(_kStatToday));
      missionDate = p.getString(_kMissionDate) ?? '';
      missionIds = [...?p.getStringList(_kMissionIds)];
      missionClaimed = {...?p.getStringList(_kMissionClaimed)?.map(int.tryParse).whereType<int>()};
      missionBonus = p.getBool(_kMissionBonus) ?? false;
      achClaimed = {
        for (final e in p.getStringList(_kAchClaimed) ?? const <String>[])
          if (e.contains(':')) e.split(':').first: math.max(0, int.tryParse(e.split(':').last) ?? 0)
      };
      // 이미 1레벨을 넘긴 사람(#6에서 덮어 설치)은 튜토리얼을 건너뜀
      tutorialDone = (p.getBool(_kTutorial) ?? false) || (p.getInt(_kLevel) ?? 1) > 1;
      notifOn = p.getBool(_kNotif) ?? true;
      pourSpeed = (p.getInt(_kPourSpeed) ?? 1).clamp(0, 2);
      // 13차: 덮어 설치하면 한 번만 새 기본 속도(보통 = 12차의 빠르게)로 맞춤. 그 뒤 고른 속도는 그대로.
      if (!(p.getBool(_kPourSpeedReset13) ?? false)) {
        pourSpeed = 1;
        await p.setBool(_kPourSpeedReset13, true);
        await p.setInt(_kPourSpeed, 1);
      }
      timeAttackBest = math.max(0, p.getInt(_kTaBest) ?? 0);
      notifAsked = p.getBool(_kNotifAsked) ?? false;
      ownedCaps = {
        CapPick.auto,
        ...?p.getStringList(_kCaps)?.map((n) => _byName(CapPick.values, n)).whereType<CapPick>(),
      };
      capPick = _byName(CapPick.values, p.getString(_kCap) ?? '') ?? CapPick.auto;
      if (!ownedCaps.contains(capPick)) capPick = CapPick.auto;
      ownedTrails = {
        PourTrail.none,
        ...?p.getStringList(_kTrails)?.map((n) => _byName(PourTrail.values, n)).whereType<PourTrail>(),
      };
      trail = _byName(PourTrail.values, p.getString(_kTrail) ?? '') ?? PourTrail.none;
      if (!ownedTrails.contains(trail)) trail = PourTrail.none;
      bottleCoupons = math.max(0, p.getInt(_kBottleCoupons) ?? 0);
      undoCoupons = math.max(0, p.getInt(_kUndoCoupons) ?? 0);
      if (level < 1) level = 1;
      if (coins < 0) coins = 0;
    } catch (_) {
      // 저장소를 못 읽어도 기본값으로 게임 진행
    }
    notifyListeners();
  }

  static Map<Stat, int> _readStats(List<String>? list) {
    final m = <Stat, int>{};
    for (final e in list ?? const <String>[]) {
      final i = e.indexOf(':');
      if (i < 0) continue;
      final name = e.substring(0, i);
      final v = int.tryParse(e.substring(i + 1)) ?? 0;
      for (final st in Stat.values) {
        if (st.name == name && v > 0) m[st] = v;
      }
    }
    return m;
  }

  static List<String> _writeStats(Map<Stat, int> m) => [for (final e in m.entries) '${e.key.name}:${e.value}'];

  static BottleSkin? _skinByName(String n) {
    for (final s in BottleSkin.values) {
      if (s.name == n) return s;
    }
    return null;
  }

  static T? _byName<T extends Enum>(List<T> values, String n) {
    for (final v in values) {
      if (v.name == n) return v;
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
    await p.setStringList(_kGems, [for (final e in gemCounts.entries) '${e.key}:${e.value}']);
    await p.setStringList(_kClaimedSets, claimedSets.toList());
    await p.setString(_kChallengeDate, challengeDate);
    await p.setInt(_kChallengeWins, challengeWins);
    await p.setString(_kSpinDate, spinDate);
    await p.setString(_kAdSpinDate, adSpinDate);
    await p.setInt(_kHintTokens, hintTokens);
    await p.setBool(_kMapBg, mapBackground);
    await p.setStringList(_kStatTotal, _writeStats(statTotal));
    await p.setStringList(_kStatToday, _writeStats(statToday));
    await p.setString(_kMissionDate, missionDate);
    await p.setStringList(_kMissionIds, missionIds);
    await p.setStringList(_kMissionClaimed, missionClaimed.map((e) => '$e').toList());
    await p.setBool(_kMissionBonus, missionBonus);
    await p.setStringList(_kAchClaimed, [for (final e in achClaimed.entries) '${e.key}:${e.value}']);
    await p.setBool(_kTutorial, tutorialDone);
    await p.setBool(_kNotif, notifOn);
    await p.setInt(_kPourSpeed, pourSpeed);
    await p.setInt(_kTaBest, timeAttackBest);
    await p.setBool(_kNotifAsked, notifAsked);
    await p.setStringList(_kCaps, ownedCaps.map((e) => e.name).toList());
    await p.setString(_kCap, capPick.name);
    await p.setStringList(_kTrails, ownedTrails.map((e) => e.name).toList());
    await p.setString(_kTrail, trail.name);
    await p.setInt(_kBottleCoupons, bottleCoupons);
    await p.setInt(_kUndoCoupons, undoCoupons);
  }

  Future<void>? _saving;
  bool _saveAgain = false;

  /// 저장이 겹치지 않도록 하나씩 (빠르게 여러 번 바뀌어도 마지막 값이 남음)
  /// 스토어 스크린샷 전용 빌드(--dart-define=STORE_SHOTS=true)에서만 부름.
  /// 처음 설치한 상태를 중반 진행 상태로 바꿔 화면이 풍성하게 보이게 함. 일반 빌드에서는 쓰이지 않음.
  void prepareStoreShots() {
    if (level > 1) return;
    level = 22;
    coins = 3260;
    tutorialDone = true;
    notifAsked = true;
    dailyDate = _dateKey(now());
    dailyStreak = 3;
    ownedSkins = {...BottleSkin.values.take(9)};
    treasures = 41;
    treasureCounts = List.generate(treasureColors, (i) => 2 + (i * 3) % 5);
    hintTokens = 3;
    _changed();
  }

  void _changed({bool notify = true}) {
    if (notify) notifyListeners();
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

  /// 12차: 큰 병에서 꺼낸 보석을 보석 상자에 넣음. (처음 얻은 보석인지, 이번에 한 보석의 모양을 다 모았는지)
  (bool, bool) collectGem(StageGem g) {
    final isNew = !gemCounts.containsKey(g.id);
    gemCounts[g.id] = (gemCounts[g.id] ?? 0) + 1;
    final rowDone = isNew && gemCutsOf(g.kind) == GemCut.values.length;
    if (rowDone) coins += gemRowBonus;
    _changed();
    return (isNew, rowDone);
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

  /// 11차: 마개 사기·고르기
  bool buyCap(CapPick c) {
    if (ownedCaps.contains(c) || coins < c.price) return false;
    coins -= c.price;
    ownedCaps.add(c);
    capPick = c;
    _changed();
    return true;
  }

  void unlockCap(CapPick c) {
    ownedCaps.add(c);
    capPick = c;
    _changed();
  }

  void selectCap(CapPick c) {
    if (!ownedCaps.contains(c)) return;
    capPick = c;
    _changed();
  }

  /// 11차: 물줄기 효과 사기·고르기
  bool buyTrail(PourTrail t) {
    if (ownedTrails.contains(t) || coins < t.price) return false;
    coins -= t.price;
    ownedTrails.add(t);
    trail = t;
    _changed();
    return true;
  }

  void unlockTrail(PourTrail t) {
    ownedTrails.add(t);
    trail = t;
    _changed();
  }

  void selectTrail(PourTrail t) {
    if (!ownedTrails.contains(t)) return;
    trail = t;
    _changed();
  }

  /// 11차: 아이템 사기 (코인으로 쿠폰·힌트 묶음)
  bool buyItem(ShopItem item) {
    if (coins < item.price) return false;
    coins -= item.price;
    switch (item) {
      case ShopItem.hint1:
        hintTokens += 1;
      case ShopItem.hint5:
        hintTokens += 5;
      case ShopItem.bottle3:
        bottleCoupons += 3;
      case ShopItem.undo5:
        undoCoupons += 5;
    }
    _changed();
    return true;
  }

  /// 지금 가진 개수 (상점 카드에 보여 줌)
  int itemCount(ShopItem item) => switch (item) {
        ShopItem.hint1 || ShopItem.hint5 => hintTokens,
        ShopItem.bottle3 => bottleCoupons,
        ShopItem.undo5 => undoCoupons,
      };

  bool useBottleCoupon() {
    if (bottleCoupons <= 0) return false;
    bottleCoupons--;
    _changed();
    return true;
  }

  bool useUndoCoupon() {
    if (undoCoupons <= 0) return false;
    undoCoupons--;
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

  /// 5레벨마다 스페셜 스테이지 (20레벨마다 오는 보스 스테이지는 제외)
  static bool isSpecialLevel(int lvl) => lvl % 5 == 0 && !isBossLevel(lvl);

  /// 지역마다 마지막 레벨(20, 40, 60...)은 보스 스테이지
  static bool isBossLevel(int lvl) => lvl > 0 && lvl % 20 == 0;

  // ───────────── 미션과 업적 ─────────────

  /// 날짜가 바뀌었으면 오늘의 미션을 새로 고르고 오늘 기록을 비움
  void _rollMissions() {
    final today = _dateKey(now());
    if (missionDate == today && missionIds.length == 3) return;
    missionDate = today;
    missionIds = [for (final m in MissionDef.pickFor(todayNumber, level)) m.id];
    missionClaimed = {};
    missionBonus = false;
    statToday = {};
  }

  List<MissionDef> get todayMissions {
    final before = missionDate;
    _rollMissions();
    // 화면을 그리는 중에 불릴 수 있어서 알리지 않고 저장만 함
    if (before != missionDate) _changed(notify: false);
    return [for (final id in missionIds) MissionDef.byId(id) ?? MissionDef.pool.first];
  }

  int missionProgress(int i) {
    final m = todayMissions[i];
    return math.min(m.goal, statToday[m.stat] ?? 0);
  }

  bool missionDone(int i) => missionProgress(i) >= todayMissions[i].goal;
  bool missionClaimedAt(int i) => missionClaimed.contains(i);
  bool get allMissionsDone => [0, 1, 2].every(missionDone);
  bool get canClaimMissionBonus => allMissionsDone && !missionBonus;

  /// 미션 보상 받기. 받은 코인 (못 받으면 0)
  int claimMission(int i) {
    if (i < 0 || i > 2 || !missionDone(i) || missionClaimedAt(i)) return 0;
    final m = todayMissions[i];
    missionClaimed.add(i);
    coins += m.coins;
    _changed();
    return m.coins;
  }

  /// 3개 모두 끝낸 보너스
  bool claimMissionBonus() {
    if (!canClaimMissionBonus) return false;
    missionBonus = true;
    coins += MissionDef.bonusCoins;
    hintTokens += MissionDef.bonusHints;
    _changed();
    return true;
  }

  /// 기록하기. 이번 기록으로 새로 끝난 오늘의 미션 이름들을 돌려줌 (알림 문구용)
  List<String> track(Stat stat, [int n = 1]) {
    if (n <= 0) return const [];
    _rollMissions();
    final missions = todayMissions;
    final before = [for (int i = 0; i < missions.length; i++) missionDone(i)];
    statTotal[stat] = (statTotal[stat] ?? 0) + n;
    statToday[stat] = (statToday[stat] ?? 0) + n;
    _changed();
    return [
      for (int i = 0; i < missions.length; i++)
        if (!before[i] && missionDone(i)) missions[i].label
    ];
  }

  int statOf(Stat s) => statTotal[s] ?? 0;

  /// 업적의 지금 값
  int achValue(Achievement a) {
    final st = a.stat;
    if (st != null) return statOf(st);
    if (a.id == 'level') return level - 1; // 깬 레벨 수
    if (a.id == 'sets') return claimedSets.length;
    return 0;
  }

  int achReached(Achievement a) => a.tiers.where((t) => achValue(a) >= t).length;
  int achClaimedTiers(Achievement a) => math.min(achClaimed[a.id] ?? 0, a.tiers.length);
  bool canClaimAch(Achievement a) => achClaimedTiers(a) < achReached(a);

  /// 업적 보상 받기 (다음 단계 하나). 받은 설명, 못 받으면 null
  String? claimAchievement(Achievement a) {
    if (!canClaimAch(a)) return null;
    final tier = achClaimedTiers(a);
    achClaimed[a.id] = tier + 1;
    final c = a.coinsFor(tier);
    final h = a.hintsFor(tier);
    coins += c;
    hintTokens += h;
    _changed();
    return h > 0 ? '$c코인 + 힌트 $h개' : '$c코인';
  }

  /// 홈 화면 배지: 받을 수 있는 미션·업적 보상 수
  int get claimableRewards {
    var n = 0;
    for (int i = 0; i < 3 && i < todayMissions.length; i++) {
      if (missionDone(i) && !missionClaimedAt(i)) n++;
    }
    if (canClaimMissionBonus) n++;
    for (final a in Achievement.all) {
      if (canClaimAch(a)) n++;
    }
    return n;
  }

  /// 보스 격파 보상
  void rewardBoss() {
    coins += bossCoins;
    hintTokens += bossHints;
    _changed();
  }

  void finishTutorial() {
    if (tutorialDone) return;
    tutorialDone = true;
    _changed();
  }

  void setNotif(bool v) {
    notifOn = v;
    _changed();
  }

  /// 타임어택 기록 저장. 새 최고 기록이면 true
  bool recordTimeAttack(int boards) {
    if (boards <= timeAttackBest) return false;
    timeAttackBest = boards;
    _save();
    notifyListeners();
    return true;
  }

  void setPourSpeed(int v) {
    pourSpeed = v.clamp(0, 2);
    _changed();
  }

  void markNotifAsked() {
    if (notifAsked) return;
    notifAsked = true;
    _changed();
  }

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
    gemCounts = {};
    claimedSets = {};
    challengeDate = '';
    challengeWins = 0;
    spinDate = '';
    adSpinDate = '';
    hintTokens = 0;
    mapBackground = true;
    statTotal = {};
    statToday = {};
    missionDate = '';
    missionIds = [];
    missionClaimed = {};
    missionBonus = false;
    achClaimed = {};
    tutorialDone = true; // 예전 테스트는 튜토리얼 없이
    notifOn = true;
    notifAsked = true; // 테스트 중엔 알림 안내 창을 띄우지 않음
    timeAttackBest = 0;
    ownedCaps = {CapPick.auto};
    capPick = CapPick.auto;
    ownedTrails = {PourTrail.none};
    trail = PourTrail.none;
    bottleCoupons = 0;
    undoCoupons = 0;
    pourSpeed = 1; // 13차 기본 '보통' (예전 테스트가 쓰던 9차 '보통', 12차 '빠르게'와 같은 빠르기)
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
