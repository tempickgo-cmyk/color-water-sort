컬러 워터 소트 (color_water_sort) - 테스트 빌드용 전체 프로젝트
=================================================================

프로젝트 폴더 구조 (4차 업그레이드)
  pubspec.yaml                      패키지: google_mobile_ads, shared_preferences, audioplayers
  assets/sounds/                    효과음 10개(select, pour, cork_pop, win, tap, error, undo, coin, unlock, hint)
                                    + 배경음악 bgm.mp3 (모두 임시 음원, 같은 이름으로 교체 가능)
  lib/main.dart                     앱 시작, 저장 데이터 불러오기, 광고/사운드 초기화
  lib/models/bottle_model.dart      병 데이터와 붓기 규칙
  lib/models/cosmetics.dart         병 모양 6종(시험관, 플라스크, 다이아몬드, 하트, 별, 물방울), 배경 테마 3종과 가격
  lib/models/game_data.dart         레벨, 코인, 스킨·테마, 소리·음악·진동·모양 섞기 설정, 7일 출석 보상 저장
  lib/utils/level_generator.dart    100% 풀리는 역산(Reverse Shuffle) 레벨 생성기
  lib/utils/ad_helper.dart          배너 / 3판마다 전면 / 보상형 광고
  lib/utils/sound_manager.dart      audioplayers 효과음·배경음악 + 햅틱 진동 (파일이 없어도 오류 없음, 앱이 뒤로 가면 음악 멈춤)
  lib/utils/hint_solver.dart        힌트용 풀이 계산기, 더 옮길 수 없는 막힘 판정
  lib/widgets/bottle_painter.dart   유리병·액체 입체 렌더링, 60도 붓기 물줄기, 코르크, 파티클
  lib/widgets/theme_background.dart 움직이는 배경 3종
  lib/widgets/game_ui.dart          3D 버튼, 코인 표시, 둥근 아이콘 버튼, 유리 패널
  lib/screens/home_screen.dart      로비 (로고, 레벨, PLAY, 상점, 배경 테마, 출석 보상, 설정)
  lib/screens/popups.dart           설정 창, 7일 출석 보상 창
  lib/screens/shop_sheet.dart       상점/테마 팝업 (코인 구매, 광고로 열기)
  lib/screens/game_screen.dart      플레이 화면, 병마다 다른 모양, 포물선 붓기, 힌트, 막힘 안내, 아이템, 클리어 팝업
  test/                             레벨 1~150 풀이·힌트 검사, 화면·붓기·힌트·출석·설정·상점 위젯 테스트

4차 업그레이드에서 바뀐 것 (프리미엄 UI)
1. 배경: 다크 인디고 → 미드나잇 그라데이션, 천천히 떠다니는 보라·남색·하늘색 빛 번짐,
   위에서 내려오는 은은한 조명 줄기, 빛나는 별, 아래쪽 지평선 빛.
2. 유리 시험관: 양옆 가장자리가 더 밝은 유리 테두리, 안쪽 두께 선, 바닥 그림자,
   물 색깔이 병 아래로 은은하게 번지는 빛(완성된 병은 더 밝게).
3. 무대: 병들 뒤 스포트라이트, 줄마다 빛나는 유리 선반.
4. 화면 구성: 상단 유리 바(홈, 코인, 소리 켜기/끄기, 설정), 가운데 큰 그라데이션 LEVEL 제목,
   하단 유리 독에 아이템 버튼 4개.
5. 클리어 별점: 아이템 없이 풀면 별 3개, 아이템 1~2번이면 2개, 그보다 많으면 1개.
   별이 하나씩 튀어나오는 연출.
6. 붓기 각도는 2차 요청대로 60도 유지 (lib/screens/game_screen.dart 의 _tiltMax 한 줄로 45도로 바꿀 수 있음).

3차 업그레이드에서 바뀐 것
1. 병 모양: 하트 병(500코인), 별 병(600코인, 황금 캡), 물방울 병(400코인) 추가. 상점에서 구매.
   설정의 "가진 병 모양 섞어서 내기"를 켜면 한 판에 가진 모양들이 섞여 나옴(기본 켜짐).
   5레벨마다 스페셜 스테이지: 가진 것과 상관없이 모든 모양이 나오고 클리어 코인 2배.
   하트·별은 목이 긴 향수병 모양이라 몸통이 차면 목으로 물이 올라감(칸 수는 같음).
2. 효과음: 버튼 터치, 못 붓는 병(실패), 되돌리기, 코인, 해금, 힌트 소리 추가.
   반복 배경음악(오르골풍) 추가, 설정에서 끄고 켬, 앱이 뒤로 가면 멈춤.
3. 힌트: 판마다 1번 무료, 그다음은 보상형 광고. 지금 판을 끝까지 풀어 보고 첫 수를
   알려 줌(부을 병이 반짝이며 들썩이고, 받을 병 위에 화살표).
4. 막힘 안내: 더 옮길 수 있는 수가 없으면 되돌리기, 빈 병 추가(광고), 다시 시작 중 고르는 창.
5. 출석 보상: 7일 연속 30, 40, 50, 70, 90, 120, 200코인. 하루 빠지면 1일차부터.
   광고 보면 2배. 로비 선물 버튼, 받을 게 있으면 처음 켤 때 자동으로 뜸.
6. 설정 창: 효과음, 배경음악, 진동, 모양 섞기.
7. 연출: 레벨 시작 때 병이 차례로 떨어지며 등장. 안내 문구가 아이템 버튼을 가리지 않음.

2차 업그레이드에서 바뀐 것
1. 붓기: 고른 병이 포물선으로 대상 병 입구 위까지 날아가 60도로 기울고(비워질수록 66도까지),
   입구에서 대상 병 수면까지 물줄기가 이어지며 양쪽 수위가 프레임마다 함께 변함.
   병 위치는 GlobalKey 로 실제 화면 좌표를 읽어 계산. 재생 중에는 터치 잠금.
2. 유리병: CustomPainter 로 둥근 입구 테두리, 왼쪽 세로 반사광, 층별 상하 그라데이션,
   타원형 수면(메니스커스). 병이 기울어도 수면은 수평이고 양은 그대로 보이게 면적 기준으로 계산.
   한 색 4칸이 완성되면 코르크 마개(다이아몬드 병은 황금 캡)가 '퐁' 떨어져 닫히고 반짝이가 터짐.
3. 화면: 로비 → 플레이 → 상점. 병 스킨(기본 시험관, 둥근 플라스크 300코인, 다이아몬드 병 800코인),
   배경(딥 미드나잇, 몽환적 오로라 300코인, 따뜻한 우드 테이블 500코인). 코인 또는 보상형 광고로 열기.
   클리어 보상 20코인부터 레벨 5마다 5코인씩 늘어남, 광고 보면 3배.
4. 소리: SoundManager 가 assets/sounds/ 의 mp3 4개를 저지연 재생, 실패하면 기본 클릭음.
   로비에서 소리·진동을 따로 켜고 끔.
5. 유지: 역산 레벨 생성기, 배너, 3판마다 전면 광고, 보상형(빈 병 +1 최대 2개, 되돌리기 5회 충전, 코인 3배).

1차 수정 내역
1. 빌드 오류: 클리어 축하창 문구의 줄바꿈을 \n 으로 고침 (lib/screens/game_screen.dart)
2. 100% 풀리는 판: 정답 상태에서 "정방향 물 붓기 한 번으로 되돌릴 수 있는 역방향 이동"만
   반복해 섞음. 섞은 판 중 "색 병은 모두 4칸 가득 + 빈 병 정확히 2개"인 상태만 시작판으로 씀
   (lib/utils/level_generator.dart). test/level_generator_test.dart 가 레벨 1~150을
   실제 게임 규칙으로 직접 풀어 보고 모두 풀리는지 확인함.
3. 켜자마자 꺼짐 방지: AndroidManifest.xml 에 INTERNET 권한 + AdMob 테스트 앱 ID,
   android/app/proguard-rules.pro 에 광고 SDK(WorkManager/Room) 보존 규칙,
   build.gradle.kts 에 minSdk = maxOf(23, flutter.minSdkVersion) (현재 Flutter 기본값이 24라
   실제로는 Android 7.0 이상), compileSdk 37.
4. 물 붓기 애니메이션: 병이 날아가 기울어지고, 물줄기가 떨어지며 양쪽 물 높이가 부드럽게
   바뀐 뒤 제자리로 돌아옴 (AnimationController, 1초). 재생 중에는 병·버튼 터치 잠금.
5. 효과음 (1차, 2차에서 mp3 4개로 바뀜).
   audioplayers 저지연 모드로 재생하고, 실패하면 시스템 클릭음(SystemSound)으로 대체.
   다른 앱 음악을 끊지 않음. 상단 스피커 버튼으로 켜고 끔(앱을 껐다 켜도 유지). 진동은 항상 켜짐.
6. 기타: 빈 병 추가 뒤 되돌리기를 하면 추가한 병이 사라지던 문제, 좁은 폰에서 상단 버튼이
   넘치던 문제, 광고 표시 실패 시 다음 광고를 다시 안 불러오던 문제 수정. 판 섞기는 별도
   Isolate 에서 계산해 레벨 시작 때 화면이 멈추지 않음. 세로 화면 고정. 앱 아이콘 추가.

직접 빌드할 때 (컴퓨터에 Flutter 와 Android SDK 가 있을 때)
  flutter pub get
  dart run flutter_launcher_icons      (아이콘을 바꿨을 때만)
  flutter test
  flutter build apk --debug            (빠른 확인용, 큼)
  flutter build apk --release          (테스트 배포용, 디버그 키 서명)
  결과: build/app/outputs/flutter-apk/app-release.apk

GitHub 에서 자동 빌드
  main 브랜치에 올리면 .github/workflows/build-apk.yml 이 분석, 테스트, APK 빌드 후
  Releases 에 "테스트 APK #번호" 로 color_water_sort_test.apk 를 올림.

출시 전에 할 일
  - lib/utils/ad_helper.dart 의 광고 단위 ID 3개와 AndroidManifest.xml 의 앱 ID를 본인 AdMob 값으로 교체
  - android_config/build_gradle_release_guide.kts 대로 업로드 키 서명 설정 후
    flutter build appbundle --release
