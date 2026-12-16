# 프로젝트 핸드오프 문서: 「컬러 워터 소트 (Color Water Sort Puzzle)」 (Google Play Store 출시용 Flutter 게임)

지금부터 아래 기획, 레벨 생성 알고리즘, 애드몹 수익화 구조, 그리고 첨부된 **전체 소스 코드 및 설정 파일들**을 바탕으로 구글 플레이스토어 출시용 **워터 소트 퍼즐(Water Sort Puzzle)** 앱의 후속 개발, 그래픽/애니메이션 고도화, 사운드 추가, 출시 빌드를 함께 진행해 주세요.

---

## 1. 프로젝트 개요 및 핵심 콘셉트
* **앱 이름:** 컬러 워터 소트 (`color_water_sort`)
* **타겟 플랫폼:** Google Play Store (Android 우선, 글로벌 동시 출시를 위한 직관적 아이콘/UI 설계)
* **핵심 콘셉트:** 서버 유지비 0원(100% 로컬 저장 및 역산 알고리즘 기반 무한 스테이지 생성)으로 작동하는 하이퍼캐주얼 색깔 물 옮기기 퍼즐 게임.
* **핵심 게임 규칙:**
  1. 각 시험관(병)에는 최대 4칸(capacity = 4)의 색깔 물층이 담깁니다.
  2. 한 병을 탭해 선택한 뒤 다른 병을 탭하면, **① 대상 병에 빈 공간이 있고**, **② 대상 병이 비어 있거나 맨 위 물 색깔이 같을 때** 연속된 같은 색깔 물이 한 번에 이동합니다.
  3. 모든 병이 **단일 색상 4칸으로 가득 차거나 완전히 비어 있으면** 스테이지 클리어!

---

## 2. 수익화 모델 (Google AdMob 극대화 전략)
* **하단 배너 광고 (`BannerAd`):** 게임 플레이 화면 최하단(`bottomNavigationBar`)에 상시 고정 노출.
* **보상형 광고 (`RewardedAd`) — 3가지 핵심 막힘 구간(Bottleneck) 트리거:**
  1. **`🧪 빈 병 +1 추가` 버튼 (최고 전환율):** 레벨당 최대 2개까지 보조 빈 병을 추가해 막힌 퍼즐을 풀게 해주는 핵심 아이템.
  2. **`↩️ 뒤로 물리기 (Undo)` 충전:** 기본 무료 3회 제공 후 소진 시 보상형 광고 시청으로 3회 즉시 충전.
  3. **`⏭️ 스테이지 건너뛰기 (Skip)`:** 도저히 풀리지 않는 레벨에서 광고 시청 후 즉시 다음 레벨로 이동.
* **전면 광고 (`InterstitialAd`):** 3스테이지 클리어할 때마다(예: Lv.3, Lv.6, Lv.9...) 다음 레벨 진입 시 자연스럽게 노출.

---

## 3. 기술 스택 및 파일 구성
첨부된 ZIP 패키지에는 클로드가 바로 프로젝트 구조를 파악하고 확장할 수 있도록 아래 파일들이 분리·완성되어 있습니다.

* `CLAUDE_HANDOFF.md` : 본 프로젝트 기획 및 아키텍처 명세서
* `pubspec.yaml` : `google_mobile_ads`, `shared_preferences`, `flutter_launcher_icons` 패키지 구성
* `lib/main.dart` : 앱 진입점, AdMob 초기화, 테마 설정
* `lib/models/bottle_model.dart` : 시험관(Bottle) 데이터 모델 및 물 이동 유효성/연속 이동 판정 로직
* `lib/utils/level_generator.dart` : **역산 셔플 알고리즘(Reverse Shuffle)** 기반 무한 스테이지 생성기 (풀 수 없는 불량 맵 원천 차단, 레벨에 따라 3색~9색까지 난이도 자동 상승)
* `lib/utils/ad_helper.dart` : 배너·전면·보상형 광고 로드 및 실행 헬퍼
* `lib/screens/game_screen.dart` : 전체 게임 플레이 UI, 커스텀 시험관 페인터(`BottleWidget`), Undo 히스토리 스택, 빈 병 추가, 클리어 축하 다이얼로그 및 로컬 진행도 저장
* `android_config/AndroidManifest_additions.xml` : AdMob 테스트 앱 ID 설정
* `android_config/build_gradle_release_guide.kts` : 플레이스토어 출시 서명(`.jks`) 및 AAB 빌드 설정 가이드

---

## 4. 클로드(Claude)에 전달 후 추천하는 고도화 작업 순서
1. **물 붓기 애니메이션 추가:** 현재는 탭 시 즉시 물이 이동하는데, 병이 기울어지며 물줄기가 쏟아지는 애니메이션(`AnimationController`) 추가.
2. **효과음(SFX) 추가:** 물 따르는 소리(`pour.mp3`), 병 완성 시 맑은 종소리(`complete.mp3`), 스테이지 클리어 팡파르 추가 (`audioplayers` 패키지 활용).
3. **병 스킨/테마 상점:** 클리어 코인 또는 보상형 광고로 하트 병, 별 병, 네온 배경 테마를 잠금 해제하는 수집 요소 추가.
4. **플레이스토어 출시 마무리:** 개인정보처리방침 URL 연결 및 실제 AdMob 광고 단위 ID 교체 후 `flutter build appbundle --release`.
