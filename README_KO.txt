가장 약한 영혼
==============

실행
  build\weakest_soul.exe 를 더블클릭
  또는 Godot 4.8 로 이 폴더의 project.godot 을 열고 F5
  C:\Godot\godot.exe --path G:\game\weakest_soul

웹으로 내보내기
  Godot 4.8 의 프로젝트 > 내보내기에서 Web 을 고르고 build/web/index.html 로 내보낸 뒤, 나온 파일을 zip 으로 묶어 올린다
  models 폴더가 있어야 하고, 웹 게임에는 모델이 함께 들어간다. index.html 을 더블클릭해서는 켜지지 않는다

조작
  걷기      WASD, 마우스, E (문 열기, 앉기)
  탁자      마우스 클릭 / 오른쪽 버튼 드래그로 둘러보기
  일반전    병사가 알아서 싸운다. 휠로 확대, 1배속 / 2배속
            적을 왼쪽 클릭하면 악마의 손가락이 튕긴다 (전투마다 2번, 첫 번째 무료, 다음은 영혼 조각 5개)
            첫 판의 첫 전투 앞에서 튕기기를 연습한다. 오른쪽 위에서 건너뛸 수 있고, 탁자에서 Esc 를 누르면 다시 볼 수 있다
  보스전    WASD 이동, 마우스 시점, 왼쪽 클릭 공격, 오른쪽 클릭 방어, F 패링, Space 회피 (사냥)
            패링은 왼팔의 방패로 쳐낸다. 두 번 쳐내면 보스의 자세가 무너지고 다음 공격이 3배로 들어간다
            보스의 몸을 보고 피한다. 때리기 0.4초 전에 무기가 번쩍이며 소리가 나고, 막을 수 없는 공격은 붉게 빛난다
  Esc       멈춤, 설정, 연출 건너뛰기
  Space     도입에서 3초 동안 누르고 있으면 책상 앞으로 건너뛴다

주고받기 (깃허브, Windows)
  받기      깃허브_받기.bat 을 더블클릭. 친구의 수정이 내 폴더에 합쳐진다. 작업 시작 전에 한다
  올리기    깃허브_올리기.bat 을 더블클릭하고 무엇을 바꿨는지 적는다. 열리는 화면에서 Create pull request,
            둘이 확인한 뒤 Merge 를 누르면 main 에 들어간다
  처음 한 번  Git 이 없으면 설치되고, 깃허브 아이디와 로그인을 묻는다
  제목      "어디: 무엇을 한다" 한 줄, 자세한 내용은 "- " 로 한 줄씩
  모델      models 폴더는 깃허브에 올라가지 않는다. 메일로 받은 models 폴더를 게임 폴더에 넣어야 게임이 켜진다.
            모델을 바꾸면 models 폴더를 통째로 다시 보낸다
  큰 파일   .blend 원본과 50MB 넘는 파일은 메일로 보낸다 (올리기가 알아서 막는다)
  하는 일은 tools/git_share.ps1 에 있다. 기록은 %LOCALAPPDATA%\weakest_soul_git 에 둔다

자주 고치는 곳
  장비, 적, 가호, 전투 구성   tools/make_data.gd 를 고치고 아래를 실행 (또는 data/ 의 .tres 를 편집기에서)
      C:\Godot\godot.exe --headless --path . -s res://tools/make_data.gd
  시너지 단계와 효과          scripts/data/traits.gd (장비의 계열은 make_data.gd 의 item 줄)
  숨은 조합, 나올 확률        scripts/run_state.gd 의 SETS, WEIGHT (숨은 조합은 게임 안에 힌트를 적지 않는다)
  출혈, 화상, 냉기, 벼락      scripts/combat/fight.gd 위쪽
  병사 기본 능력치, 상점 값   scripts/run_state.gd 위쪽
  막기, 회피, 정확한 방어     scripts/combat/fight.gd 위쪽
  일반 몬스터의 평타          피해는 make_data.gd 의 jab (안 적으면 2), 간격과 거리는 fight.gd 위쪽의 JAB_
  보스의 공격 신호            scripts/board_view.gd 위쪽의 FAINT(바닥 진하기), GLINT_LEAD(번쩍이는 때), 준비 자세는 figure.gd 의 BOSS_WIND
  튕기기 횟수, 값, 감속       scripts/combat/fight.gd 위쪽의 FLICK_, 강한 공격 기준은 STRONG_DMG
  튜토리얼                    흐름은 scripts/main.gd 의 Tut, TUT_, 글은 scripts/hud.gd 의 _tutorial
  막마다의 적 체력과 피해     tools/make_data.gd 의 enc 에 있는 hp_mul, dmg_mul (전투 하나만은 hpk, dmk)
  자동 병사의 전술            scripts/combat/auto_ai.gd
  잡아먹히는 장면             순서와 시간은 scripts/main.gd 의 _devour, 눈알, 송곳니, 목구멍은 scripts/devil_maw.gd, 얼굴의 때와 피는 shaders/gore.gdshader
  악마의 대사                 scripts/main.gd 의 LINES
  처음 화면                   그림은 images/menu/ (같은 이름으로 바꿔 넣는다), 자리와 밝기는 scripts/title_menu.gd 위쪽
  제작진                      scripts/hud.gd 의 CREDITS
  화질 단계, 자동 화질        scripts/main.gd 의 LEVELS, _pace (설정의 "화질")
  싸움판의 나뭇결             tools/bake_board.gd 를 고쳐 다시 굽는다 (images/board.png)
  조명, 방, 카메라            scripts/stage.gd, scripts/main.gd 위쪽

모델
  models/room2.glb    game_room_two.blend 에서 (tools/export_room.py)
  models/vespers.glb  Vespers_II_ReRig.blend 에서 (tools/blender_export.py, 압축된 새 형식이라 Blender 5.3 으로 연다). 손동작은 scripts/devil.gd 의 _pose, HOLDS, _fingers
  models/player.glb   Human_Tripo.blend 에서 (tools/export_player.py). 걸음은 Walker_White.blend 의 것을 models/player_walk.json 으로 옮겨 쓴다. 자세는 scripts/player.gd
  models/items.glb 의 유리 심장    horror_props.blend 에서
  기어다니는 손       vespers.glb 의 오른손을 게임이 잘라 쓴다. 손가락을 굽힌 모양은 scripts/crawl_hand.gd 의 CURL
  models/items/       장비 85개. 모형과 그림(images/items/)을 tools/item_art 에서 함께 만든다. 모양은 items.py, 재질과 도구는 kit.py
      python 3.11 에 pip install bpy==4.5.18 을 한 뒤   python tools/item_art/make.py [이름 ...]   (이름을 안 적으면 전부)
      예전 도구인 tools/make_item_models.gd, make_item_icons.gd 를 돌리면 옛 모습으로 덮어쓰니 쓰지 않는다
  models/light/       괴물의 털, 내 몸, 기어다니는 손을 가볍게 줄인 것. 없어도 게임은 되지만 느리다. vespers.glb, player.glb 를 바꾸면 다시 만든다
      C:\Godot\godot.exe --headless --path . -s res://tools/make_light_models.gd
  models/figures/     병사와 적. tools/make_figures.py 로 만들었다

시험 (창은 화면 밖에 뜨고 소리는 나지 않는다. 저장 파일은 건드리지 않는다)
  규칙      C:\Godot\godot.exe --headless --path . -s res://tools/rules_test.gd
  실제 입력 C:\Godot\godot.exe --path . --audio-driver Dummy --position 6000,6000 --fixed-fps 60 --disable-vsync -s res://tools/play_test.gd -- act1
            (act1 자리에 intro skip flick tutorial act1 act2 act3 retry eaten save layout ending leave menu)
  악마 손   C:\Godot\godot.exe --headless --path . --fixed-fps 60 -s res://tools/hand_test.gd
  수치      C:\Godot\godot.exe --headless --path . -s res://tools/balance_sim.gd -- 40 guard        (뒤에 build 를 붙이면 시너지를 모으는 판)
  화면      tools/shots.gd 첫머리 참고

글꼴: 나눔고딕, 나눔명조 (fonts/OFL.txt)
소리: sounds/README.txt
