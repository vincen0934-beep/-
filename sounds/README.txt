사운드
======
bgm_title 은 직접 받은 곡이고, 나머지 .ogg 는 cursed_dice 에서 가져온 합성음입니다 (tools/make_audio.py).
.wav 는 이 게임용으로 새로 합성했습니다 (tools/make_audio2.py).
같은 이름의 .ogg / .wav / .mp3 로 바꿔 넣으면 게임이 그 소리를 사용합니다.
이름_2, 이름_3 ... 처럼 번호를 붙이면 번갈아 재생됩니다 (최대 5개).
크기(dB)는 scripts/sfx.gd 위쪽의 SOUNDS, AMBIENT 숫자로 바꿉니다.

  음악   bgm_title 처음 화면 / bgm_normal 탁자와 일반전 / bgm_boss 보스전 / bgm_gameover 죽음
  배경   amb_room 방 / amb_candle 촛불 / amb_drone 보스전의 낮은 울림 / amb_breath 투구 안의 숨소리
  전투   swing slash 검 / clang 막기 / parry 정확한 방어 / roll 회피 / flesh 맞음 / tick_step 작은 발소리
         spike 못 / boom 내려찍기 / shoot 석궁 / thread snip 실 / toll 보스의 종 / holy 금 간 성종
         glint 보스가 때리기 직전 (막을 수 있음) / glint_red 막을 수 없음
  탁자   equip 장비 / shard 영혼 조각 / mend 회복 / visor 투구 / ui 버튼
  죽음   shriek 악마가 달려드는 소리 / crunch 턱이 빠지고 이빨이 닫힘 / gulp 삼킴
  도입   call 부르는 소리 / dust 바닥 짚기 / door 문 / chair 의자 / tumble 병사가 구르는 소리 / crawl 틈에서 기어 나옴