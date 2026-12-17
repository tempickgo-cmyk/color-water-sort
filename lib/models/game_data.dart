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
  }

  void _changed() {
    notifyListeners();
    _save();
  }

  void setLevel(int value) {
    level = value;
    _changed();
  }

  void addTreasures(int amount) {
    treasures += amount;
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
  }
}
