extends Node
## 곤충 종류 데이터베이스 (오토로드: InsectDB)
## 새 곤충을 추가하려면 SPECIES 에 항목을 하나 더 넣으면 됩니다.
##  - shape: 그리는 모양 (beetle, stag, mantis, ant, ladybug, grasshopper)
##  - rarity: 0 = 일반, 1 = 희귀, 2 = 전설
##  - weight: 곤충 잡기에서 나올 확률 가중치

const RARITY_NAMES := ["일반", "희귀", "전설"]
const RARITY_COLORS := [Color(0.85, 0.85, 0.85), Color(0.45, 0.75, 1.0), Color(1.0, 0.75, 0.2)]

## 속성: 물 > 땅 > 비행 > 물  (유리한 상대에게 1.3배, 불리한 상대에게 0.8배)
const ELEMENTS := {
	"water": {"name": "물", "color": Color(0.35, 0.65, 1.0), "starter": "water_egg",
		"desc": "땅 속성에 강하고 비행 속성에 약해요.\n체력이 높고 꾸준히 싸워요."},
	"earth": {"name": "땅", "color": Color(0.8, 0.55, 0.25), "starter": "earth_egg",
		"desc": "비행 속성에 강하고 물 속성에 약해요.\n튼튼하고 힘이 세요."},
	"flying": {"name": "비행", "color": Color(0.6, 0.95, 0.6), "starter": "sky_egg",
		"desc": "물 속성에 강하고 땅 속성에 약해요.\n빠르고 공격이 잦아요."},
}
const ELEMENT_BEATS := {"water": "earth", "earth": "flying", "flying": "water"}

const SPECIES := {
	"beetle": {
		"name": "장수풍뎅이", "shape": "beetle", "element": "earth", "rarity": 0, "weight": 30,
		"color": Color(0.48, 0.25, 0.12), "accent": Color(0.25, 0.12, 0.05),
		"hp": 130.0, "atk": 11.0, "speed": 55.0, "range": 46.0, "atk_interval": 1.1, "size": 1.1,
	},
	"stag": {
		"name": "사슴벌레", "shape": "stag", "element": "earth", "rarity": 0, "weight": 25,
		"color": Color(0.22, 0.14, 0.1), "accent": Color(0.55, 0.3, 0.15),
		"hp": 105.0, "atk": 14.0, "speed": 60.0, "range": 50.0, "atk_interval": 1.2, "size": 1.05,
	},
	"ant": {
		"name": "왕개미", "shape": "ant", "element": "earth", "rarity": 0, "weight": 30,
		"color": Color(0.12, 0.1, 0.1), "accent": Color(0.4, 0.2, 0.15),
		"hp": 70.0, "atk": 7.0, "speed": 100.0, "range": 36.0, "atk_interval": 0.6, "size": 0.85,
	},
	"ladybug": {
		"name": "무당벌레", "shape": "ladybug", "element": "flying", "rarity": 0, "weight": 25,
		"color": Color(0.85, 0.12, 0.1), "accent": Color(0.08, 0.08, 0.08),
		"hp": 85.0, "atk": 8.0, "speed": 70.0, "range": 38.0, "atk_interval": 0.8, "size": 0.8,
	},
	"grasshopper": {
		"name": "방아깨비", "shape": "grasshopper", "element": "earth", "rarity": 1, "weight": 12,
		"color": Color(0.45, 0.75, 0.25), "accent": Color(0.25, 0.5, 0.15),
		"hp": 90.0, "atk": 12.0, "speed": 95.0, "range": 44.0, "atk_interval": 0.9, "size": 1.0,
	},
	"mantis": {
		"name": "사마귀", "shape": "mantis", "element": "earth", "rarity": 1, "weight": 10,
		"color": Color(0.35, 0.7, 0.3), "accent": Color(0.2, 0.45, 0.15),
		"hp": 85.0, "atk": 19.0, "speed": 80.0, "range": 54.0, "atk_interval": 1.0, "size": 1.1,
	},
	"hercules": {
		"name": "헤라클레스장수풍뎅이", "shape": "beetle", "element": "earth", "rarity": 2, "weight": 3,
		"color": Color(0.85, 0.75, 0.35), "accent": Color(0.12, 0.08, 0.05),
		"hp": 200.0, "atk": 20.0, "speed": 60.0, "range": 52.0, "atk_interval": 1.1, "size": 1.35,
	},
	"golden_stag": {
		"name": "황금사슴벌레", "shape": "stag", "element": "earth", "rarity": 2, "weight": 3,
		"color": Color(0.9, 0.7, 0.15), "accent": Color(0.6, 0.4, 0.05),
		"hp": 160.0, "atk": 24.0, "speed": 70.0, "range": 56.0, "atk_interval": 1.0, "size": 1.25,
	},
	# ---- 물 속성
	"diving_beetle": {
		"name": "물방개", "shape": "diving", "element": "water", "rarity": 0, "weight": 25,
		"color": Color(0.12, 0.22, 0.16), "accent": Color(0.85, 0.75, 0.25),
		"hp": 120.0, "atk": 11.0, "speed": 65.0, "range": 42.0, "atk_interval": 1.0, "size": 1.05,
	},
	"water_strider": {
		"name": "소금쟁이", "shape": "strider", "element": "water", "rarity": 0, "weight": 22,
		"color": Color(0.25, 0.22, 0.2), "accent": Color(0.4, 0.35, 0.3),
		"hp": 75.0, "atk": 9.0, "speed": 110.0, "range": 40.0, "atk_interval": 0.7, "size": 0.9,
	},
	"giant_water_bug": {
		"name": "물장군", "shape": "diving", "element": "water", "rarity": 1, "weight": 10,
		"color": Color(0.38, 0.3, 0.2), "accent": Color(0.25, 0.18, 0.1),
		"hp": 140.0, "atk": 17.0, "speed": 60.0, "range": 50.0, "atk_interval": 1.1, "size": 1.3,
	},
	# ---- 비행 속성
	"dragonfly": {
		"name": "잠자리", "shape": "dragonfly", "element": "flying", "rarity": 0, "weight": 25,
		"color": Color(0.85, 0.3, 0.15), "accent": Color(0.75, 0.9, 1.0, 0.45),
		"hp": 95.0, "atk": 12.0, "speed": 95.0, "range": 44.0, "atk_interval": 0.85, "size": 1.0,
	},
	"butterfly": {
		"name": "호랑나비", "shape": "butterfly", "element": "flying", "rarity": 1, "weight": 10,
		"color": Color(0.15, 0.12, 0.1), "accent": Color(0.95, 0.8, 0.2),
		"hp": 90.0, "atk": 15.0, "speed": 90.0, "range": 52.0, "atk_interval": 0.9, "size": 1.1,
	},
}


func get_species(id: String) -> Dictionary:
	if SPECIES.has(id):
		return SPECIES[id]
	if EvolutionData.SPECIES.has(id):  # 진화로만 얻는 곤충 (scripts/data/evolution_data.gd)
		return EvolutionData.SPECIES[id]
	return SPECIES["beetle"]


func display_name(id: String) -> String:
	return get_species(id)["name"]


func element_of(id: String) -> String:
	return String(get_species(id).get("element", "earth"))


func element_name(element: String) -> String:
	if ELEMENTS.has(element):
		return String(ELEMENTS[element]["name"])
	return "-"


func element_color(element: String) -> Color:
	if ELEMENTS.has(element):
		return ELEMENTS[element]["color"]
	return Color.WHITE


## 공격 속성이 방어 속성에 대해 갖는 데미지 배율
func element_multiplier(attacker: String, defender: String) -> float:
	if ELEMENT_BEATS.get(attacker, "") == defender:
		return 1.3
	if ELEMENT_BEATS.get(defender, "") == attacker:
		return 0.8
	return 1.0


## 가중치에 따라 무작위 곤충 id 를 고릅니다.
func random_species_id(rarity_bonus: float = 0.0) -> String:
	var total := 0.0
	var weights := {}
	for id in SPECIES:
		var sp: Dictionary = SPECIES[id]
		var w: float = float(sp["weight"]) * (1.0 + rarity_bonus * float(sp["rarity"]))
		weights[id] = w
		total += w
	var roll := randf() * total
	for id in weights:
		roll -= float(weights[id])
		if roll <= 0.0:
			return id
	return "beetle"
