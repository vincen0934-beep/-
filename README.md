# 곤충 키우기 (Godot 4, 2D)

곤충을 키우고, 잡고, 강화해서 팔각형 케이지에서 자동 전투하는 기본 방치형 게임입니다.
그림 파일 없이 곤충/경기장을 코드로 그려서 바로 실행됩니다. (나중에 그림으로 교체 가능)

## 실행 방법
1. Godot 4.3 이상(바탕화면의 Godot_v4.8 도 OK)을 실행
2. **가져오기(Import)** → 이 폴더의 `project.godot` 선택
3. F5 (프로젝트 실행)

## 화면 구성
| 화면 | 내용 |
|---|---|
| 타이틀 | 처음 켜면 나오는 화면. 게임 시작(저장이 있으면 이어하기) / 처음부터 하기 / 종료 |
| 속성 선택 | 처음 시작할 때 물·땅·비행 알 중 하나를 고름. 알을 누르면 부화할 곤충을 고를 수 있음 |
| 메인 | 가운데 사육장에서 곤충들이 돌아다님. 곤충을 누르면 대표 곤충 변경. 왼쪽 정보창, 아래 메뉴, 오른쪽 아래 큰 배틀 버튼 |
| 배틀 | 팔각형 케이지(탑뷰)에서 대표 곤충 vs 상대 자동 전투. 속도 x1/x2/x3. 이기면 다음 스테이지 |
| 곤충 잡기 | 포획망 1개로 20초 탐험. 풀밭에 나타나는 곤충을 눌러서 잡기 (희귀할수록 빠르고 잘 도망감) |
| 상점 | 먹이, 포획망, 황금 수액(경험치), 신비한 알(랜덤 곤충) |
| 강화 | 공격력/체력/속도 강화, 먹이 주기, 대표 설정, 방생 |

속성 상성: **물 → 땅 → 비행 → 물** (화살표 앞쪽이 유리). 유리한 상대에게 데미지 1.3배, 불리한 상대에게 0.8배.

방치형 요소: 가만히 있어도 골드가 초마다 쌓이고, 게임을 껐다 켜면 최대 8시간 치 오프라인 보상을 받습니다.
저장은 10초마다, 화면 이동할 때, 종료할 때 자동으로 됩니다 (`user://save.json`).

## 진화
모든 곤충 키우기는 **알**에서 시작해요.
알 → (알을 누르면) 1단계 2갈래 중 선택 → **Lv.10** 2갈래 중 선택 → **Lv.25** 2갈래 중 선택

| 속성 | 알 | 부화 | Lv.10 | Lv.25 |
|---|---|---|---|---|
| 물 | 물의 알 | 장구애비 유충 / 물방개 유충 | 물방개 / 소금쟁이 | 물장군 / 게아재비 |
| 땅 | 땅의 알 | 왕개미 / 굼벵이 | 사슴벌레 / 쇠똥구리 | 장수풍뎅이 / 왕사슴벌레 |
| 비행 | 하늘의 알 | 애벌레 / 잠자리 유충 | 호랑나비 / 잠자리 | 장수말벌 / 왕잠자리 |

- 진화할 수 있으면 곤충 머리 위에 "진화 가능!"이 뜨고, 곤충을 누르거나 강화 화면의 "진화하기" 버튼으로 진화해요.
- 알은 먹이를 못 먹고 배틀에도 못 나가요. 진화할수록 체력·공격력 보너스(단계마다 +20%)가 붙어요.
- 곤충 이름, 능력치, 진화 갈래는 모두 `scripts/data/evolution_data.gd` 에 있어요 (`SPECIES` = 곤충, `TREE` = 갈래, `EGGS` = 속성별 알).
## 폴더 구조
```
project.godot
themes/main_theme.tres        공통 UI 테마 (한글 폰트, 버튼/패널 모양)
scripts/data/evolution_data.gd  알/진화 갈래/진화 전용 곤충 ← 진화 이름 바꾸기는 여기
scripts/autoload/
  insect_db.gd   (InsectDB)   곤충 종류 데이터 ← 새 곤충 추가는 여기
  game_data.gd   (GameData)   골드/곤충/스테이지, 능력치 공식, 저장/불러오기
  router.gd      (Router)     화면 전환  Router.go("battle")
scenes/
  title/     타이틀(title), 속성 선택(element_select)
  main/      메인 화면 (main, terrarium = 사육장 배경 + 곤충 배치)
  insect/    insect_view.gd = 곤충 그리기, wandering_insect = 돌아다니는 곤충
  battle/    battle(화면), arena(팔각형 케이지), battle_unit(전투 곤충 AI)
  catch/     catch(화면), catch_field(풀밭), catch_bug(나타나는 곤충)
  shop/      상점
  upgrade/   강화
  ui/        currency_bar(재화 표시줄), floating_text(떠오르는 글자), evolution_popup(부화/진화 선택 창)
```

## 둘이 나눠서 작업하기
씬마다 폴더와 스크립트가 따로 있어서, 서로 다른 폴더를 맡으면 충돌이 거의 없습니다.
- 예) 한 명: `scenes/battle/`, `scenes/catch/`  /  다른 한 명: `scenes/main/`, `scenes/shop/`, `scenes/upgrade/`
- 공통 파일(`scripts/autoload/*`, `themes/`, `project.godot`)은 고치기 전에 서로 말하기
- 화면끼리는 직접 연결하지 말고 `GameData`(데이터)와 `Router`(화면 이동)만 거쳐서 주고받기
- Git 을 쓰면 `.gitignore` 가 이미 들어 있어요 (`.godot/` 폴더는 올리지 않기)

## 자주 고칠 곳
- 곤충 추가/밸런스: `scripts/autoload/insect_db.gd` 의 `SPECIES`
- 속성/상성: 같은 파일의 `ELEMENTS`, `ELEMENT_BEATS`
- 진화 갈래/진화 곤충 이름·능력치: `scripts/data/evolution_data.gd`
- 레벨/강화/보상 공식: `scripts/autoload/game_data.gd` (`get_stats`, `upgrade_cost`, `battle_reward`, `income_per_sec`)
- 상점 물건: `scenes/shop/shop.gd` 의 `ITEMS`
- 곤충 그림으로 바꾸기: 각 씬의 `View` 노드(InsectView)를 `Sprite2D`/`AnimatedSprite2D` 로 바꾸면 됩니다. 곤충은 오른쪽(+X)을 보게 그려 두면 이동 방향으로 자동 회전해요.
- 저장 초기화: 개발 중에는 `GameData.reset_save()` 호출, 또는 `%APPDATA%\Godot\app_userdata\곤충 키우기\save.json` 삭제
