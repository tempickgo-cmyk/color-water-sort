#!/usr/bin/env bash
# 스토어 등록용 스크린샷: STORE_SHOTS 빌드(광고 없음, 22레벨 진행 상태)를 1080x1920 화면에서 찍음
set -u
PKG=com.colorwatersort.color_water_sort
sleep 45
adb shell settings put global hide_error_dialogs 1
adb shell pm disable-user --user 0 com.google.android.apps.nexuslauncher || true
adb shell am force-stop com.google.android.apps.nexuslauncher || true
# 제스처 내비게이션(아래 버튼 3개 대신 얇은 막대)
adb shell cmd overlay enable com.android.internal.systemui.navbar.gestural || true
# 상태 바를 깔끔하게 (데모 모드: 10:00, 배터리 가득, 알림 아이콘 없음)
adb shell settings put global sysui_demo_allowed 1
dm() { adb shell am broadcast -a com.android.systemui.demo -e command "$@" >/dev/null; }
dm enter; dm clock -e hhmm 1000; dm battery -e level 100 -e plugged false
dm network -e wifi show -e level 4 -e mobile hide; dm notifications -e visible false
adb install -r app.apk
adb logcat -c
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1
sleep 50
SIZE=$(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tail -1)
W=${SIZE%x*}; H=${SIZE#*x}
echo "screen ${W}x${H}"
# 소수점 퍼센트 허용 (예: tap 11.5 18.6)
tap() { adb shell input tap "$(awk -v w=$W -v p=$1 'BEGIN{printf "%d", w*p/100}')" "$(awk -v h=$H -v p=$2 'BEGIN{printf "%d", h*p/100}')"; }
alive() {
  if [ "$(timeout 20 adb get-state 2>/dev/null)" != "device" ]; then echo "EMULATOR GONE before $1"; exit 3; fi
  if ! adb shell pidof $PKG >/dev/null; then
    echo "APP DIED before $1"; adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null; sleep 25
  fi
}
shot() { alive "$1"; adb exec-out screencap -p > "$1.png"; }
front() {
  if ! adb shell dumpsys window | grep -q "mCurrentFocus.*$PKG"; then
    echo "app not in front before $1"; adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null; sleep 20
  fi
}
back() { adb shell input keyevent 4; sleep 5; }

shot store1_lobby
tap 50 66; sleep 25            # PLAY → 22레벨 (병 12개, 가운데 큰 병)
shot store2_board
tap 14.6 35; sleep 1.5; tap 71.3 74   # 0번 병 → 10번 병 (풀이 가능한 첫 수)
sleep 0.6; shot store3_pour_a
sleep 0.8; shot store3_pour_b
sleep 6; shot store3_after
back; back                     # 게임에서 로비로 (나가기 확인 창이 있으면 두 번째 뒤로가 닫음)
front shop; shot store_dbg_lobby2
tap 31 80; sleep 8
shot store4_shop
tap 50 23.5; sleep 4; shot store4b_shop_caps
back
front map
tap 11.5 18.6; sleep 10
shot store5_map
back
front codex
tap 69.2 18.6; sleep 8
shot store6_codex
back
front missions
tap 50.9 18.6; sleep 8
shot store7_missions
back
front roulette
tap 88 18.6; sleep 8
shot store8_roulette
tap 50 72; sleep 1.8; shot store8b_spinning
sleep 6; shot store8c_result
adb shell pidof $PKG || echo "APP NOT RUNNING"
adb logcat -d > logcat.txt
grep -n -E "FATAL|E/flutter" logcat.txt | head -30 || true
