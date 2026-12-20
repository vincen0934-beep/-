class_name EvolutionData
extends RefCounted
## 알 → 진화 데이터 (오토로드 아님. EvolutionData.TREE 처럼 바로 쓰면 됩니다)
##  - 곤충 이름/능력치를 바꾸려면 아래 SPECIES 를 고치면 됩니다.
##  - 진화 갈래(무엇이 무엇으로 진화하는지)를 바꾸려면 TREE 를 고치면 됩니다.
##  - 여기 SPECIES 에 있는 곤충은 진화로만 얻을 수 있어요 (곤충 잡기/적으로는 안 나옴).
##  - TREE 에는 InsectDB.SPECIES 에 있는 곤충 id 도 쓸 수 있어요 (예: "beetle", "dragonfly").

## 속성별 시작 알
const EGGS := {"water": "water_egg", "earth": "earth_egg", "flying": "sky_egg"}

## 진화 단계: 순서대로 [알을 눌렀을 때, Lv.10, Lv.25]
## level = 그 단계로 진화할 수 있는 최소 레벨, options = 고를 수 있는 곤충들 (개수 자유)
const TREE := {
	"water": [
		{"level": 1, "options": ["water_scorpion_larva", "diving_larva"]},
		{"level": 10, "options": ["diving_beetle", "water_strider"]},
		{"level": 25, "options": ["giant_water_bug", "water_scorpion"]},
	],
	"earth": [
		{"level": 1, "options": ["ant", "beetle_larva"]},
		{"level": 10, "options": ["stag", "dung_beetle"]},
		{"level": 25, "options": ["beetle", "giant_stag"]},
	],
	"flying": [
		{"level": 1, "options": ["caterpillar", "dragonfly_larva"]},
		{"level": 10, "options": ["butterfly", "dragonfly"]},
		{"level": 25, "options": ["hornet", "king_dragonfly"]},
	],
}

## 진화로만 얻는 곤충들 (InsectDB.SPECIES 와 같은 형식 + desc 설명)
const SPECIES := {
	# ---- 알
	"water_egg": {
		"name": "물의 알", "shape": "egg", "element": "water", "rarity": 0, "weight": 0,
		"color": Color(0.6, 0.8, 1.0), "accent": Color(0.25, 0.5, 0.85),
		"hp": 30.0, "atk": 1.0, "speed": 0.0, "range": 30.0, "atk_interval": 2.0, "size": 0.9,
		"desc": "눌러서 부화시켜 보세요!",
	},
	"earth_egg": {
		"name": "땅의 알", "shape": "egg", "element": "earth", "rarity": 0, "weight": 0,
		"color": Color(0.9, 0.78, 0.55), "accent": Color(0.55, 0.35, 0.15),
		"hp": 30.0, "atk": 1.0, "speed": 0.0, "range": 30.0, "atk_interval": 2.0, "size": 0.9,
		"desc": "눌러서 부화시켜 보세요!",
	},
	"sky_egg": {
		"name": "하늘의 알", "shape": "egg", "element": "flying", "rarity": 0, "weight": 0,
		"color": Color(0.85, 1.0, 0.85), "accent": Color(0.35, 0.7, 0.4),
		"hp": 30.0, "atk": 1.0, "speed": 0.0, "range": 30.0, "atk_interval": 2.0, "size": 0.9,
		"desc": "눌러서 부화시켜 보세요!",
	},
	# ---- 1단계 (알에서 태어남)
	"water_scorpion_larva": {
		"name": "장구애비 유충", "shape": "larva", "element": "water", "rarity": 0, "weight": 0,
		"color": Color(0.45, 0.4, 0.3), "accent": Color(0.25, 0.2, 0.12),
		"hp": 55.0, "atk": 7.0, "speed": 50.0, "range": 40.0, "atk_interval": 0.9, "size": 0.9,
		"desc": "공격형. 앞다리로 재빨리 낚아채요.",
	},
	"diving_larva": {
		"name": "물방개 유충", "shape": "larva", "element": "water", "rarity": 0, "weight": 0,
		"color": Color(0.55, 0.6, 0.45), "accent": Color(0.3, 0.32, 0.22),
		"hp": 75.0, "atk": 5.0, "speed": 45.0, "range": 38.0, "atk_interval": 1.0, "size": 0.9,
		"desc": "체력형. 오래 버티며 싸워요.",
	},
	"beetle_larva": {
		"name": "굼벵이", "shape": "larva", "element": "earth", "rarity": 0, "weight": 0,
		"color": Color(0.95, 0.9, 0.78), "accent": Color(0.7, 0.45, 0.2),
		"hp": 85.0, "atk": 5.0, "speed": 35.0, "range": 38.0, "atk_interval": 1.1, "size": 1.0,
		"desc": "체력형. 느리지만 아주 튼튼해요.",
	},
	"caterpillar": {
		"name": "애벌레", "shape": "larva", "element": "flying", "rarity": 0, "weight": 0,
		"color": Color(0.5, 0.8, 0.3), "accent": Color(0.2, 0.4, 0.1),
		"hp": 70.0, "atk": 5.0, "speed": 40.0, "range": 38.0, "atk_interval": 1.0, "size": 0.9,
		"desc": "체력형. 나중에 멋진 날개를 가져요.",
	},
	"dragonfly_larva": {
		"name": "잠자리 유충", "shape": "larva", "element": "flying", "rarity": 0, "weight": 0,
		"color": Color(0.45, 0.42, 0.3), "accent": Color(0.25, 0.22, 0.15),
		"hp": 55.0, "atk": 7.0, "speed": 55.0, "range": 40.0, "atk_interval": 0.9, "size": 0.9,
		"desc": "공격형. 날쌔게 덤벼들어요.",
	},
	# ---- 2단계 (Lv.10)
	"dung_beetle": {
		"name": "쇠똥구리", "shape": "diving", "element": "earth", "rarity": 0, "weight": 0,
		"color": Color(0.1, 0.1, 0.12), "accent": Color(0.3, 0.3, 0.35),
		"hp": 150.0, "atk": 10.0, "speed": 50.0, "range": 42.0, "atk_interval": 1.1, "size": 1.05,
		"desc": "체력형. 묵직하게 버텨요.",
	},
	# ---- 3단계 (Lv.25)
	"water_scorpion": {
		"name": "게아재비", "shape": "mantis", "element": "water", "rarity": 2, "weight": 0,
		"color": Color(0.45, 0.38, 0.25), "accent": Color(0.3, 0.24, 0.14),
		"hp": 150.0, "atk": 28.0, "speed": 85.0, "range": 58.0, "atk_interval": 0.95, "size": 1.3,
		"desc": "공격형. 긴 앞다리로 강하게 찔러요.",
	},
	"giant_stag": {
		"name": "왕사슴벌레", "shape": "stag", "element": "earth", "rarity": 2, "weight": 0,
		"color": Color(0.12, 0.08, 0.06), "accent": Color(0.35, 0.2, 0.1),
		"hp": 190.0, "atk": 25.0, "speed": 65.0, "range": 56.0, "atk_interval": 1.1, "size": 1.35,
		"desc": "공격형. 거대한 큰턱으로 집어던져요.",
	},
	"king_dragonfly": {
		"name": "왕잠자리", "shape": "dragonfly", "element": "flying", "rarity": 2, "weight": 0,
		"color": Color(0.2, 0.55, 0.85), "accent": Color(0.8, 0.95, 1.0, 0.5),
		"hp": 150.0, "atk": 24.0, "speed": 115.0, "range": 50.0, "atk_interval": 0.8, "size": 1.3,
		"desc": "균형형. 빠르게 날며 연속 공격해요.",
	},
	"hornet": {
		"name": "장수말벌", "shape": "hornet", "element": "flying", "rarity": 2, "weight": 0,
		"color": Color(0.95, 0.65, 0.1), "accent": Color(0.12, 0.08, 0.05),
		"hp": 140.0, "atk": 30.0, "speed": 120.0, "range": 50.0, "atk_interval": 0.8, "size": 1.25,
		"desc": "공격형. 아주 빠르고 독침이 무서워요.",
	},
}
