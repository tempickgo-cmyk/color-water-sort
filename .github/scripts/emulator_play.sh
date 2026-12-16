#!/usr/bin/env bash
# 에뮬레이터에서 앱을 켜고 로비 → PLAY → 물 붓기까지 눌러 보며 화면을 찍는 스크립트
set -u
PKG=com.colorwatersort.color_water_sort
adb install -r app.apk
adb logcat -c
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1
sleep 30
SIZE=$(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tail -1)
W=${SIZE%x*}; H=${SIZE#*x}
echo "screen ${W}x${H}"
tap() { adb shell input tap $((W*$1/100)) $((H*$2/100)); }
shot() { adb exec-out screencap -p > "$1.png"; }

shot shot0_daily               # 처음 켜면 출석 보상 창이 뜸
adb shell input keyevent 4; sleep 2   # 뒤로 가기로 닫기
shot shot1_home
tap 50 71; sleep 8            # PLAY
shot shot2_game
tap 12 52; sleep 0.7          # 레벨 1 첫 병 선택
shot shot3_selected
tap 88 52; sleep 0.45         # 오른쪽 끝 빈 병에 붓기
shot shot4_moving
sleep 0.35
shot shot5_pouring
sleep 3
shot shot6_after
tap 37 86; sleep 3            # 힌트 버튼
shot shot6b_hint
tap 12 52; sleep 1.3          # 힌트 표시 지우기
for fx in 31 50 69 88 12 31 69 50 88 12; do tap $fx 52; sleep 1.3; done
sleep 4
shot shot7_more
adb shell pidof $PKG || echo "APP NOT RUNNING"
adb logcat -d > logcat.txt
grep -n -E "FATAL|E/flutter|AndroidRuntime" logcat.txt | grep -v -E "^.*AndroidRuntime.*(START|Calling main|VM exiting)" | head -60 || true
