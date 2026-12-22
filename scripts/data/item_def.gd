class_name ItemDef
extends Resource
## 장비 하나의 정의. 값은 data/items/*.tres 에 있다. 전투 중 횟수는 여기 두지 않고 Fight.cnt 에 둔다.

@export var id := ""
@export var name := ""
@export_enum("일반", "희귀", "영웅", "저주", "전설") var rarity := "일반"
@export var price := 8
@export_multiline var desc := ""
## 시너지 계열 (scripts/data/traits.gd)
@export var traits: Array[String] = []
## 늘 적용되는 수치: atk armor max_hp crit(더하기) / speed interval dodge_cd dmg(곱하기, 0.2 = 20% 증가), 그리고 RunState.EXTRA 의 이름들
@export var mods := {}
## 특수 효과 이름과 그 수치 (scripts/combat/fight.gd 가 읽는다)
@export var effect := ""
@export var p := {}