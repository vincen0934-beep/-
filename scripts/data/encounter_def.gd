class_name EncounterDef
extends Resource
## 전투 한 번에 나오는 적의 구성.

@export var id := ""
@export var title := ""
@export var elite := false
@export var boss := false
@export var elite_note := ""               ## 정예의 특수 능력 (미리 공개)
@export var units: Array[Dictionary] = []  ## {e: 적 이름, x, y}
@export var hp_mul := 1.0                 ## 막이 깊어질수록 같은 적도 세진다
@export var dmg_mul := 1.0


## 준비 화면의 공격 설명. {공격 이름} 자리에 이 전투의 실제 피해를 넣는다
func danger_text(def: EnemyDef) -> String:
	var v := {}
	for a in def.attacks:
		v[a["id"]] = roundi(int(a["dmg"]) * dmg_mul)
	var jab := " · 평타: 붙으면 피해 %d" % maxi(1, roundi(def.jab * dmg_mul)) if def.jab > 0 and not def.boss and not def.fixed else ""
	return def.danger.format(v) + jab