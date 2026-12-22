가장 약한 영혼
==============

실행
  build\weakest_soul.exe 를 더블클릭
  또는 Godot 4.8 로 이 폴더의 project.godot 을 열고 F5
  C:\Godot\godot.exe --path G:\game\weakest_soul

조작
  걷기      WASD, 마우스, E (문 열기, 앉기)
  탁자      마우스 클릭 / 오른쪽 버튼 드래그로 둘러보기
  일반전    병사가 알아서 싸운다. 휠로 확대, 1배속 / 2배속
  보스전    WASD 이동, 마우스 시점, 왼쪽 클릭 공격, 오른쪽 클릭 방어, Space 회피
  Esc       멈춤, 설정, 연출 건너뛰기

주고받기 (깃허브, Windows)
  저장소    https://github.com/vincen0934-beep/-
  시작      git clone 후 Godot 4.8 로 project.godot 열기 (.godot 폴더는 자동으로 다시 생긴다)
  브랜치    문제 하나마다 하나. 같은 .tscn 은 한 사람만 고친다
  받기      깃허브_받기.bat 을 더블클릭. 친구의 수정이 내 폴더에 합쳐진다. 작업 시작 전에 한다
  올리기    깃허브_올리기.bat 을 더블클릭하고 무엇을 바꿨는지 적는다. 열리는 화면에서 Create pull request,
            둘이 확인한 뒤 Merge 를 누르면 main 에 들어간다
  처음 한 번  Git 이 없으면 설치되고, 깃허브 아이디와 로그인을 묻는다
  제목      "어디: 무엇을 한다" 한 줄, 자세한 내용은 "- " 로 한 줄씩
  큰 파일   .blend 원본과 50MB 넘는 파일은 메일로 보낸다 (올리기가 알아서 막는다)
  하는 일은 tools/git_share.ps1 에 있다. 기록은 %LOCALAPPDATA%\weakest_soul_git 에 둔다

자주 고치는 곳
  장비, 적, 가호, 전투 구성   tools/make_data.gd 를 고치고 아래를 실행 (또는 data/ 의 .tres 를 편집기에서)
      C:\Godot\godot.exe --headless --path . -s res://tools/make_data.gd
  병사 기본 능력치, 상점 값   scripts/run_state.gd 위쪽
  막기, 회피, 정확한 방어     scripts/combat/fight.gd 위쪽
  자동 병사의 전술            scripts/combat/auto_ai.gd
  악마의 대사                 scripts/main.gd 의 LINES
  조명, 방, 카메라            scripts/stage.gd, scripts/main.gd 위쪽

모델
  models/room2.glb    game_room_two.blend 에서 (tools/export_room.py)
  models/vespers.glb  Vespers_II_ReRig.blend 에서 (tools/blender_export.py, 압축된 새 형식이라 Blender 5.3 으로 연다). 손동작은 scripts/devil.gd 의 _pose, HOLDS, _fingers
  models/player.glb   Human_Tripo.blend 에서 (tools/export_player.py). 걸음은 Walker_White.blend 의 것을 models/player_walk.json 으로 옮겨 쓴다. 자세는 scripts/player.gd
  models/hands.glb (기어다니는 손), items.glb 의 유리 심장    horror_props.blend 에서
  models/figures/     병사와 적. tools/make_figures.py 로 만들었다

시험 (창은 화면 밖에 뜨고 소리는 나지 않는다. 저장 파일은 건드리지 않는다)
  규칙      C:\Godot\godot.exe --headless --path . -s res://tools/rules_test.gd
  실제 입력 C:\Godot\godot.exe --path . --audio-driver Dummy --position 6000,6000 --fixed-fps 60 --disable-vsync -s res://tools/play_test.gd -- act1
            (act1 자리에 intro skip act1 act2 act3 retry save layout ending)
  악마 손   C:\Godot\godot.exe --headless --path . --fixed-fps 60 -s res://tools/hand_test.gd
  수치      C:\Godot\godot.exe --headless --path . -s res://tools/balance_sim.gd -- 40 guard
  화면      tools/shots.gd 첫머리 참고

글꼴: 나눔고딕, 나눔명조 (fonts/OFL.txt)
소리: sounds/README.txt
