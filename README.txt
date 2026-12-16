컬러 워터 소트 (color_water_sort) - 테스트 빌드용 전체 프로젝트
=================================================================

이번에 고친 것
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
5. 효과음: 병 선택, 물 붓기, 병 완성, 스테이지 클리어, 못 붓는 곳 (assets/sounds/*.wav, 직접 합성).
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
