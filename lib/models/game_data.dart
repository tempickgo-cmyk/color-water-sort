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

  SharedPreferences? _prefs;

  int level = 1;
  int coins = 0;
  Set<BottleSkin> ownedSkins = {BottleSkin.tube};
  Set<BgTheme> ownedThemes = {BgTheme.midnight};
  BottleSkin skin = BottleSkin.tube;
  BgTheme theme = BgTheme.midnight;
  bool soundOn = true;
  bool vibrationOn = true;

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
  }

  void _changed() {
    notifyListeners();
    _save();
  }

  void setLevel(int value) {
    level = value;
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
  }
}
