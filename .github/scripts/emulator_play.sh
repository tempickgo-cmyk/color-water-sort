#!/usr/bin/env bash
# 에뮬레이터에서 앱을 켜고 로비 → PLAY → 물 붓기까지 눌러 보며 화면을 찍는 스크립트
set -u
PKG=com.colorwatersort.color_water_sort
# 부팅 직후에는 시스템 앱들이 몰려서 느리므로 잠시 기다림
sleep 45
# 다른 시스템 앱(런처 등)의 '응답 없음' 창이 화면을 가리지 않게 끔
adb shell settings put global hide_error_dialogs 1
# 느린 에뮬레이터에서 런처가 계속 '응답 없음'을 띄워 화면을 가리므로 런처를 잠시 끔 (앱은 직접 실행)
adb shell pm disable-user --user 0 com.google.android.apps.nexuslauncher || true
adb shell am force-stop com.google.android.apps.nexuslauncher || true
adb install -r app.apk
adb logcat -c
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1
sleep 50
SIZE=$(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tail -1)
W=${SIZE%x*}; H=${SIZE#*x}
echo "screen ${W}x${H}"
tap() { adb shell input tap $((W*$1/100)) $((H*$2/100)); }
# '응답 없음' 창이 떠 있으면 기록하고 '기다리기'로 닫음 (어느 앱의 창인지 로그에 남김)
anr() {
  if adb shell dumpsys window | grep -q "Application Not Responding"; then
    echo "ANR dialog seen before $1:"; adb shell dumpsys window | grep "Application Not Responding" | head -2
    adb exec-out screencap -p > "anr_$1.png"
    adb shell input keyevent 4; sleep 2
  fi
}
# 시스템 서비스(구글 플레이 서비스 등)가 죽으면서 앱이 같이 꺼진 경우를 기록하고 다시 켬
alive() {
  if [ "$(timeout 20 adb get-state 2>/dev/null)" != "device" ]; then
    echo "EMULATOR GONE before $1 (the emulator itself stopped, not only the app)"; exit 3
  fi
  if ! adb shell pidof $PKG >/dev/null; then
    echo "APP DIED before $1"
    timeout 30 adb logcat -d | grep -E "Killing [0-9]+:$PKG|FATAL EXCEPTION" | tail -3
    adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null; sleep 20
  fi
}
shot() { anr "$1"; alive "$1"; adb exec-out screencap -p > "$1.png"; }
# 앱이 앞에 없으면(뒤로 키로 나갔을 때 등) 다시 앞으로 불러옴
front() {
  if ! adb shell dumpsys window | grep -q "mCurrentFocus.*$PKG"; then
    echo "app not in front before $1, bringing it back"
    adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null; sleep 15
  fi
}

shot shot0_daily               # 처음 켜면 출석 보상 창이 뜸
tap 50 62; sleep 12           # '받기' 눌러 출석 보상 받기 (창이 닫힘, 느린 에뮬레이터라 넉넉히 기다림)
shot shot0b_claimed
shot shot1_home
tap 50 72; sleep 10           # PLAY
shot shot2_game               # 7차: 처음 설치하면 1레벨 손가락 튜토리얼이 보임
# 레벨 1을 끝까지 풀기 (병 5개, 위치 12/31/50/69/88%). 처음 두 번은 손가락이 가리키는 그대로
pour() { tap $1 60; sleep 1.2; tap $2 60; }
pour 12 69; sleep 1.2
shot shot3_pouring            # 천천히 흐르는 물줄기
sleep 5
shot shot4_after
pour 31 12; sleep 6
shot shot5_tutorial_done      # 튜토리얼 마지막 안내 ('알겠어요')
tap 87 48; sleep 3            # '알겠어요'
for mv in "50 31" "12 50" "12 88" "69 12" "50 88" "31 50" "31 88" "31 12"; do
  pour $mv; sleep 5
done
sleep 6
shot shot6_cleared            # 레벨 1 클리어 창
# 앱을 새로 켜서 로비에서 새 기능 화면 확인
adb shell am force-stop $PKG; sleep 2
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null; sleep 40
tap 50 62; sleep 6            # 출석 창이 다시 떴다면 '받기' (없으면 빈 곳이라 아무 일 없음)
shot shot8_lobby
# 7차: 기능 버튼 줄이 5개 (월드 맵, 오늘의 도전, 미션, 보물 도감, 행운 룰렛)
tap 88 15; sleep 6            # 행운 룰렛
tap 50 72; sleep 8            # 무료로 돌리기 (3.5초 회전)
shot shot9_roulette
tap 50 80; sleep 6            # 룰렛 결과 '닫기' (알림 권한 묻는 창이 뜰 수 있음)
shot shot9b_after_roulette
adb shell input keyevent 4; sleep 3
front missions
tap 51 15; sleep 6            # 미션과 업적
shot shot10_missions
adb shell input keyevent 4; sleep 4
front codex
tap 69 15; sleep 6            # 보물 도감
shot shot10b_codex
adb shell input keyevent 4; sleep 4
front map
tap 12 15; sleep 8            # 월드 맵
shot shot11_map
adb shell input keyevent 4; sleep 5
front challenge
tap 31 15; sleep 15           # 오늘의 도전
shot shot12_challenge
adb shell pidof $PKG || echo "APP NOT RUNNING"
adb logcat -d > logcat.txt
grep -n -E "FATAL|E/flutter|AndroidRuntime" logcat.txt | grep -v -E "^.*AndroidRuntime.*(START|Calling main|VM exiting)" | head -60 || true
