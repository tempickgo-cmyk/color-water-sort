효과음 폴더 (assets/sounds/)

select.mp3   병을 고를 때
pour.mp3     물을 부을 때 (1칸 붓기, 0.9초)
cork_pop.mp3 병 하나가 완성되어 마개가 닫힐 때
win.mp3      스테이지 클리어
tap.mp3      버튼 누를 때
error.mp3    못 붓는 병을 눌렀을 때
undo.mp3     되돌리기
coin.mp3     코인 받기 (출석 보상, 클리어 보상)
unlock.mp3   구매·잠금 해제·빈 병 추가
hint.mp3     힌트
bgm.mp3      배경음악 (반복 재생, 설정에서 켜고 끔)
             12차: 바흐 '평균율 1권 1번 전주곡 다장조 BWV 846'(1722년, 저작권 끝난 곡)을 피아노 독주로
             tool/make_bgm12.py 가 직접 합성 (샘플·남의 녹음 없음)

whoosh.mp3   완성된 병이 위로 날아오를 때
sparkle.mp3  보물로 변신할 때 반짝반짝
treasure.mp3 보물이 진열대에 들어갈 때
combo.mp3    연속으로 병을 완성했을 때
pour2.mp3, pour3.mp3, pour4.mp3  2칸, 3칸, 4칸 붓기 ('보통'(기본값) 속도의 물줄기 길이와 같음. 13차: 1칸 0.9초 ~ 4칸 1.8초)
pour_slow1~4.mp3 '느리게' 붓기 1.575초~3초, pour_fast1~4.mp3 '빠르게' 붓기 0.57초~1.14초 (13차)
select2.mp3  병 고르기 (물방울 '똑', select.mp3와 번갈아)
splash.mp3   물을 다 옮기고 수면이 '찰랑'

tick.mp3         행운 룰렛 칸이 지날 때
spin.mp3         룰렛을 돌리기 시작할 때
jackpot.mp3      룰렛 당첨
reveal.mp3       물음표 칸의 색이 드러날 때
set_complete.mp3 보물 도감 세트를 완성했을 때

ice.mp3          얼음 병이 녹을 때
boss.mp3         보스 스테이지 시작
mission.mp3      미션·업적 달성
drip.mp3         물줄기가 끊길 때 물방울

11차: pour, pour2~4, pour_slow1~4, pour_fast1~4 는 tool/make_pour11.py 로 새로 만든 '조르륵' 소리입니다.
배경음악은 tool/make_bgm11.py 로 다시 다듬었습니다 (같은 곡, 잔향과 낮은 울림을 줄임).

물소리(drip, splash, select2)는 물속 작은 기포들이 울리는 소리를 합쳐 만들었습니다.
(만든 스크립트: tool/make_sounds7.py, 화이트노이즈 없이)

지금 들어 있는 파일은 임시로 만든 효과음입니다.
같은 이름의 mp3 파일로 바꿔 넣고 다시 빌드하면 바로 적용됩니다.
파일이 없거나 재생에 실패해도 게임은 멈추지 않고 진동/기본 클릭음으로 대신합니다.

12차: 배경음악은 tool/make_bgm12.py (바흐 전주곡 다장조, 피아노 독주), pour_slow1~4 는 tool/make_pour12.py.
13차: pour, pour_slow, pour_fast 1~4 는 tool/make_pour13.py 로 새 길이에 맞춰 다시 만듦.
