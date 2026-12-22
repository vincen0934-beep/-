class_name EnemyDef
extends Resource
## 적 하나의 정의. 값은 data/enemies/*.tres 에 있다.

@export var id := ""
@export var name := ""
@export var model := ""
@export var size := 1.0
@export var max_hp := 10
@export var armor := 0
@export var speed := 2.0
@export var radius := 0.4
@export var keep := 0.0                    ## 유지하려는 거리 (원거리)
@export var boss := false
@export var ranged := false
@export var fixed := false                 ## 움직이지 않는 것 (매듭)
@export var special := ""
@export var jab := 2                       ## 평타: 붙었을 때 예고 없이 치는 피해 (0 = 없음. 보스와 고정된 것은 치지 않는다)
@export var reach_max := 99.0              ## 이 y 보다 앞으로는 나오지 못한다 (악마의 손)
@export_multiline var behavior := ""       ## 준비 화면: 핵심 행동
@export_multiline var danger := ""         ## 준비 화면: 위험한 공격
## 공격 목록. 열쇠: id name shape wind dmg len wid rad ang unblock open rest cd min max w cue bells half ...
@export var attacks: Array[Dictionary] = []
## 보스 페이지: 체력 비율이 이 값 아래로 떨어질 때마다 다음 페이지 (예: [0.5] 는 2페이지, [0.66, 0.33] 은 3페이지)
@export var phases: Array[float] = []
## 페이지가 바뀔 때 나오는 몸의 다른 부분 {phase, e, x, y}. 체력은 본체와 함께 쓴다
@export var spawns: Array[Dictionary] = []