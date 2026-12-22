class_name Traits
extends RefCounted
## 시너지: 장비 칸에 같은 계열을 정해진 수만큼 끼면 단계가 켜진다. 낮은 단계의 효과는 높은 단계에서도 남는다.
## 계열마다 단계의 수와 필요한 개수가 다르다. 장비의 계열은 tools/make_data.gd (data/items/*.tres 의 traits) 에 있다.
## 숫자를 바꾸려면 mods 와 설명을 함께 고친다. mods 의 뜻은 RunState.EXTRA 를 본다.

const LIST := {
	"blood": {"name": "출혈", "color": Color(0.95, 0.25, 0.2), "tiers": [
		{"n": 2, "desc": "타격마다 출혈이 1 더 쌓인다.", "mods": {"bleed_hit": 1}},
		{"n": 4, "desc": "출혈이 2 일찍 터지고, 터지는 피해가 40% 늘어난다 (보스에게는 터지는 피해가 30% 줄어든다).", "mods": {"bleed_need": 2, "burst": 0.4}},
		{"n": 6, "desc": "피바다: 출혈이 터지면 체력 2를 회복하고, 주변 적도 절반의 피해와 출혈 4를 받는다.", "mods": {"burst_heal": 2, "burst_splash": 0.5}}]},
	"plague": {"name": "역병", "color": Color(0.55, 0.85, 0.3), "tiers": [
		{"n": 2, "desc": "타격마다 4초 독을 건다. 독에 걸린 적은 공격이 20% 약해진다.", "mods": {"poison_hit": 4}},
		{"n": 4, "desc": "독 피해가 2 늘고, 독에 걸린 적이 모든 피해를 15% 더 받는다.", "mods": {"poison_dmg": 2, "poison_amp": 0.15}},
		{"n": 5, "desc": "광역: 독에 걸린 적이 쓰러지면 독 구름이 퍼져 주변 적에게 피해 6과 6초 독을 준다.", "mods": {"poison_cloud": 6}}]},
	"ember": {"name": "불씨", "color": Color(1.0, 0.55, 0.2), "tiers": [
		{"n": 2, "desc": "타격마다 화상을 1 쌓는다 (최대 5). 쌓일수록 1초마다 더 크게 탄다.", "mods": {"burn_hit": 1}},
		{"n": 4, "desc": "화상이 3 더 쌓이고, 피해가 1 늘어난다.", "mods": {"burn_max": 3, "burn_dmg": 1}},
		{"n": 5, "desc": "불타는 적이 쓰러지면 폭발해 주변 적에게 피해 8과 화상 3을 준다.", "mods": {"burn_boom": 8}}]},
	"frost": {"name": "서리", "color": Color(0.6, 0.85, 1.0), "tiers": [
		{"n": 2, "desc": "타격마다 냉기를 1 쌓는다. 6이 되면 적이 0.8초 얼어붙는다.", "mods": {"chill_hit": 1}},
		{"n": 3, "desc": "얼어붙은 적에게 주는 직접 피해가 40% 늘어난다.", "mods": {"shatter": 0.4}},
		{"n": 4, "desc": "냉기 4에 얼어붙고, 0.4초 더 얼어 있다.", "mods": {"chill_need": 2, "freeze_time": 0.4}},
		{"n": 5, "desc": "광역: 적이 얼어붙을 때 냉기가 터져 주변 적에게 피해 6과 냉기 2를 준다.", "mods": {"ice_burst": 6}}]},
	"storm": {"name": "벼락", "color": Color(0.75, 0.75, 1.0), "tiers": [
		{"n": 2, "desc": "타격 5회마다 벼락이 떨어져 맞은 적과 가까운 적 하나에게 피해 5를 준다.", "mods": {"bolt_dmg": 5, "bolt_jump": 1}},
		{"n": 3, "desc": "벼락의 피해가 3 늘고 한 명에게 더 튄다.", "mods": {"bolt_dmg": 3, "bolt_jump": 1}},
		{"n": 4, "desc": "벼락이 타격 3회마다 떨어진다.", "mods": {"bolt_fast": 2}},
		{"n": 5, "desc": "광역: 벼락이 세 명에게 더 튀고 피해가 2 늘어난다.", "mods": {"bolt_jump": 3, "bolt_dmg": 2}}]},
	"reaper": {"name": "처형자", "color": Color(0.85, 0.7, 0.55), "tiers": [
		{"n": 2, "desc": "치명타율이 8%p 늘어난다.", "mods": {"crit": 0.08}},
		{"n": 3, "desc": "치명타 피해가 0.3배 늘어난다.", "mods": {"crit_mul": 0.3}},
		{"n": 5, "desc": "치명타율이 12%p 더 늘고, 체력 25% 이하인 일반 적은 치명타에 바로 쓰러진다.", "mods": {"crit": 0.12, "exec_kill": 0.25}}]},
	"wall": {"name": "성벽", "color": Color(0.7, 0.72, 0.78), "tiers": [
		{"n": 2, "desc": "방어력이 1 늘어난다.", "mods": {"armor": 1}},
		{"n": 4, "desc": "전투마다 피해를 10까지 대신 받는 보호막을 두르고 시작한다.", "mods": {"ward": 10}},
		{"n": 6, "desc": "방어력이 2 더 늘고, 방어할 때마다 주변 적에게 방어력의 2배만큼 피해를 준다. 재사용 1초.", "mods": {"armor": 2, "block_wave": 2}}]},
	"shade": {"name": "그림자", "color": Color(0.65, 0.5, 0.9), "tiers": [
		{"n": 2, "desc": "이동 속도가 8% 늘고 회피 대기가 15% 줄어든다.", "mods": {"speed": 0.08, "dodge_cd": -0.15}},
		{"n": 3, "desc": "빈틈을 보인 적에게 주는 직접 피해가 20% 늘어난다.", "mods": {"open_dmg": 0.2}},
		{"n": 4, "desc": "빈틈을 보인 적에게는 치명타율이 25%p 늘어난다.", "mods": {"open_crit": 0.25}}]},
	"clock": {"name": "태엽", "color": Color(0.9, 0.72, 0.4), "tiers": [
		{"n": 2, "desc": "공격 간격이 6% 짧아진다.", "mods": {"interval": -0.06}},
		{"n": 3, "desc": "타격 6회마다 절반 피해로 한 번 더 친다 (태엽 심장이 있으면 1회 빨라진다).", "mods": {"echo_fast": 1}},
		{"n": 5, "desc": "한 번 더 치는 타격이 2회 빨라지고, 공격 간격이 10% 더 짧아진다.", "mods": {"echo_fast": 2, "interval": -0.10}}]},
	"holy": {"name": "성가", "color": Color(1.0, 0.9, 0.6), "tiers": [
		{"n": 2, "desc": "전투 중 5초마다 체력 1을 회복한다.", "mods": {"regen": 1}},
		{"n": 3, "desc": "전투 중 모든 회복이 1 늘어난다.", "mods": {"heal_add": 1}},
		{"n": 5, "desc": "전투마다 한 번, 쓰러질 공격을 버티고 체력 12로 일어선다.", "mods": {"revive": 12}},
		{"n": 6, "desc": "광역: 전투 중 체력을 회복할 때마다 주변 적에게 피해 3 + 회복량의 2배를 준다. 재사용 1초.", "mods": {"heal_wave": 2}}]},
	"grave": {"name": "묘지", "color": Color(0.55, 0.75, 0.65), "tiers": [
		{"n": 2, "desc": "적을 쓰러뜨릴 때마다 그 전투 동안 공격력이 1 늘어난다 (최대 6).", "mods": {"soul": 1}},
		{"n": 4, "desc": "공격력 3을 얻은 채 전투를 시작하고, 적을 쓰러뜨리면 체력 1을 회복한다.", "mods": {"soul_start": 3, "heal_kill": 1}},
		{"n": 5, "desc": "광역: 적이 쓰러지면 영혼이 터져 주변 적에게 피해 4 + 이 전투에서 얻은 공격력만큼을 준다.", "mods": {"soul_boom": 1.0}}]},
	"curse": {"name": "저주", "color": Color(0.86, 0.35, 0.75), "tiers": [
		{"n": 2, "desc": "직접 공격 피해가 10% 늘어난다.", "mods": {"dmg": 0.10}},
		{"n": 3, "desc": "적을 쓰러뜨리면 체력 2를 회복한다.", "mods": {"heal_kill": 2}},
		{"n": 4, "desc": "체력이 절반 이하인 동안 직접 공격 피해가 25% 늘고 공격 간격이 15% 짧아진다.", "mods": {"low_dmg": 0.25, "low_fast": 0.15}}]},
	"gale": {"name": "칼바람", "color": Color(0.55, 0.9, 0.85), "tiers": [
		{"n": 2, "desc": "광역: 때릴 때 앞에 있는 다른 적도 모두 35%의 피해로 함께 벤다.", "mods": {"cleave": 0.35}},
		{"n": 3, "desc": "함께 베인 적에게도 타격마다 쌓이는 출혈, 화상, 냉기가 1씩 쌓인다.", "mods": {"cleave_fx": 1}},
		{"n": 5, "desc": "광역: 타격 7회마다 한 바퀴 돌며 주변의 모든 적에게 온전한 피해를 준다.", "mods": {"whirl": 1.0}}]},
	"king": {"name": "왕", "color": Color(1.0, 0.8, 0.2), "tiers": [
		{"n": 1, "desc": "다른 장비는 모두 힘을 잃는다. 전투 중 적의 공격을 5번 이어서 맞지 않고 넘기면 왕이 깨어나, 전투가 끝날 때까지 압도적으로 강해진다. 방패로 막은 것은 맞은 것으로 치지 않는다.", "mods": {}}]},
}


## 장비 목록 -> {계열: 개수}
static func count(eq: Array) -> Dictionary:
	var c := {}
	for id in eq:
		if id != "":
			for t in DB.item(id).traits:
				c[t] = int(c.get(t, 0)) + 1
	return c


## 켜진 단계의 수 (0 = 아직)
static func tier(id: String, n: int) -> int:
	return LIST[id]["tiers"].filter(func(t): return n >= t["n"]).size()


## 다음 단계에 필요한 개수 (다 켜졌으면 마지막 단계)
static func goal(id: String, n: int) -> int:
	for t in LIST[id]["tiers"]:
		if n < t["n"]:
			return t["n"]
	return LIST[id]["tiers"][-1]["n"]
