extends SceneTree
## data/ 의 .tres 를 다시 만든다 (처음 값으로 되돌릴 때만 쓴다. 평소에는 .tres 를 고치면 된다).
## godot --headless --path . -s res://tools/make_data.gd


func save(r: Resource, dir: String) -> void:
	ResourceSaver.save(r, "res://data/%s/%s.tres" % [dir, r.id])


func item(id: String, name: String, rarity: String, traits: Array, desc: String, mods := {}, effect := "", p := {}) -> void:
	var r := ItemDef.new()
	r.id = id; r.name = name; r.rarity = rarity; r.desc = desc; r.mods = mods; r.effect = effect; r.p = p
	r.traits.assign(traits)
	r.price = {"일반": 8, "희귀": 14, "영웅": 24, "저주": 6, "전설": 60}[rarity]
	save(r, "items")


func boon(id: String, name: String, desc: String, c: Color) -> void:
	var r := BoonDef.new()
	r.id = id; r.name = name; r.desc = desc; r.color = c
	save(r, "boons")


func enemy(id: String, name: String, v: Dictionary, attacks: Array) -> void:
	var r := EnemyDef.new()
	r.id = id; r.name = name; r.model = id
	for k in v:
		if k in ["phases", "spawns"]:          # 타입이 정해진 배열은 set 으로 들어가지 않는다
			r.get(k).assign(v[k])
		else:
			r.set(k, v[k])
	for a in attacks:
		r.attacks.append(a)
	save(r, "enemies")


func enc(id: String, title: String, units: Array, v := {}) -> void:
	var r := EncounterDef.new()
	r.id = id; r.title = title
	if not v.get("boss", false):
		var ramp := 1.0 + 0.03 * (int(id[3]) - 1) if id[1] == "3" else 1.0     # 3막은 막 안에서도 갈수록 세진다
		r.hp_mul = {"1": 1.2, "2": 2.5, "3": 3.0}[id[1]] * ramp * v.get("hpk", 1.0)      # hpk, dmk: 이 전투만 더하거나 덜기
		r.dmg_mul = {"1": 0.7, "2": 1.15, "3": 1.15}[id[1]] * ramp * v.get("dmk", 1.0)    # 여럿이 때리므로 한 대는 가볍다
	for k in v:                                # 따로 적은 값이 막 기본값보다 앞선다
		if not k in ["hpk", "dmk"]:
			r.set(k, v[k])
	for u in units:
		r.units.append({"e": u[0], "x": float(u[1]), "y": float(u[2])})
	save(r, "encounters")


func _initialize() -> void:
	# ------------------------------------------------ 장비
	item("saw_dagger", "톱니 단검", "일반", ["blood"], "타격할 때마다 출혈을 1 쌓는다. 출혈은 2초마다 1의 피해를 주고, 10이 쌓이면 터지고, 15가 되면 더 크게 터진다.", {"bleed_hit": 1})
	item("blood_thread", "피 묻은 실", "희귀", ["blood", "holy"], "출혈 중인 적을 직접 타격하면 체력 2를 회복한다. 재사용 2초.", {}, "leech", {"heal": 2, "cd": 2.0})
	item("sauce_shield", "종지기 방패", "일반", ["wall", "holy"], "방어에 성공하면 공격자에게 피해 4를 준다. 재사용 1초.", {}, "reflect", {"dmg": 4, "cd": 1.0})
	item("cracked_bell", "금 간 성종", "희귀", ["holy", "wall"], "방어에 3회 성공할 때마다 종이 울려 주변 적에게 피해 12를 준다. 보스에게도 통한다.", {}, "bell", {"every": 3, "dmg": 12, "rad": 5.0})
	item("old_boots", "낡은 군화", "일반", ["shade", "clock"], "회피 재사용 시간이 25% 줄어든다. 회피는 사냥만 쓸 수 있다.", {"dodge_cd": -0.25})
	item("hunter_eye", "사냥꾼의 눈", "일반", ["reaper"], "체력이 35% 이하인 적에게 주는 직접 공격 피해가 30% 늘어난다.", {}, "execute", {"at": 0.35, "mul": 0.3})
	item("ash_armor", "재의 갑옷", "일반", ["wall", "ember"], "방어력이 2 늘고 이동 속도가 10% 줄어든다.", {"armor": 2, "speed": -0.10})
	item("coffin_nail", "장의사의 못", "희귀", ["grave", "clock"], "같은 적을 연속으로 타격하면 타격당 공격력이 1씩 는다(최대 5). 표적을 바꾸면 사라진다.", {}, "combo", {"max": 5})
	item("hungry_crown", "굶주린 왕관", "저주", ["curse", "reaper"], "직접 공격 피해가 50% 늘지만 전투 중 5초마다 체력이 2 줄어든다. 이것으로 죽지는 않는다.", {"dmg": 0.5}, "hunger", {"every": 5.0, "cost": 2})
	item("glass_heart", "유리 심장", "저주", ["curse", "reaper"], "치명타율이 30%p 늘고 최대 체력이 10 줄어든다.", {"crit": 0.30, "max_hp": -10})
	item("lead_heart", "납 심장", "일반", ["wall", "plague"], "최대 체력이 8 늘어난다. 현재 체력은 채워지지 않는다.", {"max_hp": 8})
	item("whetstone", "무딘 숫돌", "일반", ["blood", "ember"], "공격력이 2 늘어난다.", {"atk": 2})
	item("gallows_rope", "교수대 밧줄", "희귀", ["shade", "grave"], "회피에 성공하면 공격한 적에게 피해 8을 준다. 재사용 1초. 회피는 사냥만 쓸 수 있다.", {}, "noose", {"dmg": 8, "cd": 1.0})
	item("broken_compass", "부러진 나침반", "일반", ["shade", "storm"], "이동 속도가 15% 늘어난다.", {"speed": 0.15})
	item("penance_chain", "참회의 사슬", "희귀", ["curse", "clock"], "체력이 절반 이하인 동안 공격 간격이 25% 짧아진다.", {}, "penance", {"at": 0.5, "mul": 0.25})
	item("old_blood", "묵은 피 한 병", "희귀", ["blood", "holy"], "전투를 시작할 때 체력 5를 회복한다.", {}, "sip", {"heal": 5})
	item("cold_wax", "식은 촛농", "일반", ["frost", "wall"], "전투 시작 후 8초 동안 방어력이 3 늘어난다.", {}, "wax", {"time": 8.0, "armor": 3})
	item("liar_tongue", "거짓말쟁이의 혀", "저주", ["curse", "plague"], "방어력이 3 늘지만 공격력이 2 줄어든다.", {"armor": 3, "atk": -2})
	# 새 장비 (Sculta 모델: models/items/<이름>.glb). 계열은 scripts/data/traits.gd, 숨은 조합은 RunState.SETS
	# 출혈
	item("rusty_hook", "녹슨 쇠갈고리", "일반", ["blood", "reaper"], "출혈 중인 적을 직접 타격하면 공격력이 2 늘어난다.", {}, "hook", {"dmg": 2})
	item("blood_chalice", "피의 성배", "희귀", ["blood", "grave"], "출혈 중인 적이 쓰러지면 가까운 적들에게 피가 번져 출혈 4를 쌓고, 체력 2를 회복한다.", {}, "spread", {"rad": 4.0, "add": 4, "heal": 2})
	# 독
	item("viper_fang", "독사 송곳니", "일반", ["plague", "reaper"], "치명타율이 5%p 늘고, 치명타가 터지면 6초 독을 건다 (독에 걸린 적은 공격이 약해진다).", {"crit": 0.05}, "venom", {"time": 6.0})
	item("rot_censer", "썩은 향로", "희귀", ["plague", "grave"], "독에 걸린 적은 모든 피해를 25% 더 받는다. 돌격과 잘 맞는다.", {}, "rot", {"mul": 0.25})
	# 치명타
	item("crow_feather", "까마귀 깃털", "일반", ["reaper", "storm"], "치명타율이 12%p 늘어난다.", {"crit": 0.12})
	item("hangman_hood", "사형수 두건", "희귀", ["reaper", "shade"], "치명타 피해가 1.8배에서 2.4배로 늘어난다.", {}, "headsman", {"mul": 0.6})
	# 방패
	item("thorn_rim", "가시 방패테", "일반", ["wall", "blood"], "정확히 막으면(패리) 공격자에게 피해 6을 준다. 수비와 잘 맞는다.", {}, "thorn", {"dmg": 6})
	item("rosary", "수도사의 묵주", "희귀", ["holy"], "방어력이 1 늘고, 방어에 성공하면 체력 1을 회복한다. 재사용 1.5초.", {"armor": 1}, "rosary", {"heal": 1, "cd": 1.5})
	# 구르기 (사냥)
	item("shade_cloak", "그림자 망토", "희귀", ["shade", "frost"], "구르고 나서 1.5초 동안 공격 간격이 40% 짧아진다. 구르기는 사냥만 쓸 수 있다.", {}, "shade", {"time": 1.5, "mul": 0.4})
	item("shadow_knife", "그림자 단도", "일반", ["shade", "blood"], "구르고 나서 1초 안에 치는 첫 공격의 공격력이 6 늘어난다. 구르기는 사냥만 쓸 수 있다.", {}, "backstab", {"dmg": 6, "time": 1.0})
	# 피를 대가로
	item("martyr_spike", "순교자의 못", "저주", ["curse", "holy"], "공격력이 2 늘고, 체력이 절반 이하인 동안 직접 공격 피해가 30% 더 늘지만 최대 체력이 8 줄어든다.", {"atk": 2, "max_hp": -8}, "martyr", {"at": 0.5, "mul": 0.3})
	# 연타
	item("clock_heart", "태엽 심장", "희귀", ["clock"], "직접 타격 5회마다 태엽이 한 번 더 쳐서 그 타격의 절반만큼 피해를 더 준다.", {}, "echo", {"every": 5, "mul": 0.5})
	# 버티기
	item("grave_lantern", "묘지기 등불", "일반", ["grave", "ember"], "적을 쓰러뜨릴 때마다 체력 1을 회복한다.", {}, "lantern", {"heal": 1})
	# ---- 둘째 묶음 (모형: tools/make_item_models.gd). 대부분 수치(mods)만으로 움직인다. 이름의 뜻은 RunState.EXTRA
	item("bone_saw", "뼈톱", "일반", ["blood", "grave"], "타격할 때마다 출혈을 1 쌓고 공격력이 1 늘지만, 공격 간격이 6% 길어진다.", {"bleed_hit": 1, "atk": 1, "interval": 0.06})
	item("leech_jar", "거머리 단지", "희귀", ["blood", "plague"], "적의 출혈이 터질 때마다 체력 3을 회복한다.", {"burst_heal": 3})
	item("red_shears", "붉은 가위", "희귀", ["blood", "clock"], "타격할 때마다 출혈을 1 쌓고, 출혈이 터지는 피해가 25% 늘어난다.", {"bleed_hit": 1, "burst": 0.25})
	item("rat_tail", "쥐꼬리 부적", "일반", ["plague", "shade"], "타격할 때마다 3초 독을 건다. 독에 걸린 적은 공격이 20% 약해진다.", {"poison_hit": 3})
	item("fly_jar", "파리 떼 병", "희귀", ["plague", "curse"], "독 피해가 1 늘어난다.", {"poison_dmg": 1})
	item("moldy_bread", "곰팡이 핀 빵", "일반", ["plague"], "최대 체력이 6 늘고, 전투 중 5초마다 체력 1을 회복한다.", {"max_hp": 6, "regen": 1})
	item("ember_coal", "꺼지지 않는 숯", "일반", ["ember"], "타격할 때마다 화상을 1 쌓는다 (최대 5). 화상은 쌓일수록 1초마다 더 크게 타고, 4초 동안 때리지 않으면 꺼진다.", {"burn_hit": 1})
	item("torch", "마녀 사냥 횃불", "일반", ["ember", "storm"], "불타는 적을 타격하면 공격력이 2 늘어난다.", {"burn_atk": 2})
	item("tar_flask", "역청 병", "희귀", ["ember", "plague"], "화상 피해가 1 늘어난다.", {"burn_dmg": 1})
	item("ash_veil", "재의 면사포", "희귀", ["ember", "holy"], "불타는 적에게 받는 피해가 15% 줄어든다.", {"burn_weak": 0.15})
	item("cinder_ring", "잿불 반지", "희귀", ["ember", "reaper"], "치명타율이 6%p 늘고, 화상이 2 더 쌓인다.", {"crit": 0.06, "burn_max": 2})
	item("ice_shard", "얼음 송곳", "일반", ["frost"], "타격할 때마다 냉기를 1 쌓는다. 6이 되면 적이 0.8초 얼어붙는다. 한 번 언 적은 잠시 다시 얼지 않는다.", {"chill_hit": 1})
	item("frozen_tear", "언 눈물", "일반", ["frost", "holy"], "방어력이 1, 최대 체력이 3 늘어난다.", {"armor": 1, "max_hp": 3})
	item("winter_key", "겨울 열쇠", "희귀", ["frost", "clock"], "적이 0.4초 더 얼어 있고, 공격 간격이 5% 짧아진다.", {"freeze_time": 0.4, "interval": -0.05})
	item("snow_globe", "눈 덮인 유리구슬", "희귀", ["frost", "storm"], "얼어붙은 적에게 주는 직접 피해가 40% 늘어난다.", {"shatter": 0.4})
	item("white_mask", "서리 낀 가면", "저주", ["frost", "curse"], "치명타율이 18%p 늘지만 방어력이 1 줄어든다.", {"crit": 0.18, "armor": -1})
	item("tuning_fork", "소리굽쇠", "일반", ["storm", "clock"], "공격 간격이 7% 짧아진다.", {"interval": -0.07})
	item("lightning_rod", "피뢰침", "희귀", ["storm", "wall"], "타격 5회마다 벼락이 떨어져 피해 4를 준다. 이미 벼락이 있으면 피해가 4 늘어난다.", {"bolt_dmg": 4})
	item("storm_bottle", "폭풍을 담은 병", "일반", ["storm"], "공격력이 1 늘고, 벼락이 한 명에게 더 튄다.", {"atk": 1, "bolt_jump": 1})
	item("thunder_drum", "천둥 북", "희귀", ["storm", "grave"], "벼락에 맞은 일반 적이 0.4초 기절한다. 공격력이 1 늘어난다.", {"bolt_stun": 0.4, "atk": 1})
	item("broken_watch", "멈춘 회중시계", "희귀", ["clock", "frost"], "전투를 시작하고 8초 동안 공격 간격이 25% 짧아진다.", {"start_fast": 0.25})
	item("metronome", "미친 메트로놈", "일반", ["clock"], "공격 간격이 5% 짧아지고 이동 속도가 8% 늘어난다.", {"interval": -0.05, "speed": 0.08})
	item("skull_cup", "해골 잔", "일반", ["grave", "blood"], "적을 쓰러뜨릴 때마다 체력 2를 회복한다.", {"heal_kill": 2})
	item("grave_dirt", "무덤 흙 한 줌", "일반", ["grave", "wall"], "공격력 1을 얻은 채 전투를 시작하고, 최대 체력이 3 늘어난다.", {"soul_start": 1, "max_hp": 3})
	item("mourning_veil", "상복 베일", "희귀", ["grave", "shade"], "빈틈을 보인 적에게 주는 직접 피해가 20% 늘어난다.", {"open_dmg": 0.2})
	item("holy_water", "성수", "일반", ["holy", "frost"], "전투 중 5초마다 체력 1을 회복한다.", {"regen": 1})
	item("saint_finger", "성인의 손가락뼈", "희귀", ["holy", "grave"], "전투마다 한 번, 쓰러질 공격을 버티고 체력 6으로 일어선다.", {"revive": 6})
	item("iron_mask", "철가면", "일반", ["wall", "reaper"], "전투마다 피해를 5까지 대신 받는 보호막을 두르고 시작한다.", {"ward": 5})
	item("tower_door", "부서진 성문", "일반", ["wall"], "방어력이 1, 최대 체력이 6 늘고 이동 속도가 8% 줄어든다.", {"armor": 1, "max_hp": 6, "speed": -0.08})
	item("smoke_vial", "연막 병", "일반", ["shade", "ember"], "아직 다치지 않은 적을 치는 첫 타격의 피해가 60% 늘어난다.", {"first_dmg": 0.6})
	item("devil_coin", "악마의 동전", "저주", ["curse", "storm"], "직접 공격 피해가 25% 늘지만 방어력이 2 줄어든다.", {"dmg": 0.25, "armor": -2})
	item("black_candle", "검은 초", "저주", ["curse", "ember"], "타격할 때마다 화상을 1 쌓고 공격력이 1 늘지만, 최대 체력이 6 줄어든다.", {"burn_hit": 1, "atk": 1, "max_hp": -6})
	# ---- 셋째 묶음: 칼바람 (여럿을 한꺼번에 벤다)
	item("moon_sickle", "초승달 낫", "희귀", ["gale", "reaper"], "광역: 때릴 때 앞에 있는 다른 적도 25%의 피해로 함께 벤다.", {"cleave": 0.25})
	item("mill_blade", "부러진 풍차 날개", "일반", ["gale", "storm"], "광역: 타격 7회마다 한 바퀴 돌며 주변의 모든 적에게 50%의 피해를 준다.", {"whirl": 0.5})
	item("bone_top", "뼈 팽이", "희귀", ["gale", "clock"], "광역: 타격 7회마다 한 바퀴 돌며 30%의 피해로 휩쓴다. 휩쓸기가 2회 빨라진다.", {"whirl": 0.3, "whirl_fast": 2})
	item("feather_fan", "까마귀 부채", "일반", ["gale", "shade"], "광역: 때릴 때 앞에 있는 다른 적도 15%의 피해로 함께 벤다. 이동 속도가 6% 늘어난다.", {"cleave": 0.15, "speed": 0.06})
	item("fire_whip", "불타는 채찍", "희귀", ["gale", "ember"], "광역: 때릴 때 앞에 있는 다른 적도 15%의 피해로 함께 벤다. 타격할 때마다 화상을 1 쌓는다.", {"cleave": 0.15, "burn_hit": 1})
	item("saw_wheel", "톱니바퀴 날", "일반", ["gale", "blood"], "광역: 때릴 때 앞에 있는 다른 적도 20%의 피해로 함께 벤다.", {"cleave": 0.20})
	item("grave_shovel", "무덤 파는 삽", "일반", ["gale", "grave"], "공격력이 2 늘지만 공격 간격이 5% 길어진다. 광역: 앞에 있는 다른 적도 10%의 피해로 함께 벤다.", {"atk": 2, "interval": 0.05, "cleave": 0.10})
	item("spiked_flail", "가시 도리깨", "일반", ["gale", "wall"], "방어력이 1 늘어난다. 광역: 때릴 때 앞에 있는 다른 적도 10%의 피해로 함께 벤다.", {"armor": 1, "cleave": 0.10})
	# ---- 영웅: 시너지마다 하나씩. 하나만으로도 싸우는 방식이 바뀐다
	item("duke_sword", "피의 대공의 검", "영웅", ["blood", "reaper"], "타격할 때마다 출혈을 2 쌓고, 출혈이 터지는 피해가 30% 늘어난다.", {"bleed_hit": 2, "burst": 0.3})
	item("plague_beak", "역병 의사의 부리", "영웅", ["plague", "grave"], "타격할 때마다 6초 독을 건다. 광역: 독에 걸린 적이 쓰러지면 독 구름이 퍼져 주변 적에게 피해 5와 6초 독을 준다.", {"poison_hit": 6, "poison_cloud": 5})
	item("burning_heart", "꺼지지 않는 심장", "영웅", ["ember", "holy"], "타격할 때마다 화상을 1 쌓고 화상 피해가 1 늘어난다. 광역: 불타는 적이 쓰러지면 폭발해 주변 적에게 피해 8과 화상 3을 준다.", {"burn_hit": 1, "burn_dmg": 1, "burn_boom": 8})
	item("winter_crown", "겨울 여왕의 관", "영웅", ["frost", "storm"], "타격할 때마다 냉기를 1 쌓는다. 광역: 적이 얼어붙을 때 냉기가 터져 주변 적에게 피해 5와 냉기 2를 준다.", {"chill_hit": 1, "ice_burst": 5})
	item("sky_spear", "하늘을 가른 창", "영웅", ["storm", "reaper"], "광역: 타격 5회마다 벼락이 떨어져 피해 6을 주고 두 명에게 튄다. 이미 벼락이 있으면 그만큼 더해진다.", {"bolt_dmg": 6, "bolt_jump": 2})
	item("guillotine", "단두대의 날", "영웅", ["reaper", "gale"], "치명타율이 12%p 늘고, 체력 20% 이하인 일반 적은 치명타에 바로 쓰러진다. 광역: 앞에 있는 다른 적도 20%의 피해로 함께 벤다.", {"crit": 0.12, "exec_kill": 0.2, "cleave": 0.20})
	item("last_bastion", "마지막 성채", "영웅", ["wall", "holy"], "방어력이 2 늘고 전투마다 피해를 8까지 대신 받는 보호막을 두른다. 광역: 방어할 때마다 주변 적에게 방어력만큼 피해를 준다. 재사용 1초.", {"armor": 2, "ward": 8, "block_wave": 1})
	item("night_veil", "밤의 장막", "영웅", ["shade", "curse"], "이동 속도가 10% 늘고 회피 대기가 20% 줄어든다. 빈틈을 보인 적에게 주는 직접 피해가 40% 늘어난다.", {"speed": 0.10, "dodge_cd": -0.20, "open_dmg": 0.4})
	item("grand_clock", "멈추지 않는 대시계", "영웅", ["clock", "frost"], "공격 간격이 14% 짧아지고, 타격 6회마다 절반 피해로 한 번 더 친다 (이미 있으면 1회 빨라진다).", {"interval": -0.14, "echo_fast": 1})
	item("saint_grail", "성녀의 눈물잔", "영웅", ["holy", "blood"], "최대 체력이 8 늘고 전투 중 5초마다 체력 2를 회복한다. 광역: 회복할 때마다 주변 적에게 피해 3 + 회복량을 준다. 재사용 1초.", {"max_hp": 8, "regen": 2, "heal_wave": 1})
	item("grave_scepter", "묘지기의 왕홀", "영웅", ["grave", "plague"], "적을 쓰러뜨릴 때마다 그 전투 동안 공격력이 1 늘어난다 (최대 6). 광역: 쓰러진 적의 영혼이 터져 주변 적에게 피해 4 + 얻은 공격력만큼을 준다.", {"soul": 1, "soul_boom": 1.0})
	item("devil_contract", "피로 쓴 계약서", "영웅", ["curse", "clock"], "직접 공격 피해가 35% 늘어난다. 체력이 절반 이하인 동안 25% 더 늘지만, 최대 체력이 6 줄어든다.", {"dmg": 0.35, "low_dmg": 0.25, "max_hp": -6})
	item("giant_axe", "폭풍 거인의 도끼", "영웅", ["gale", "wall"], "공격력이 1 늘어난다. 광역: 앞에 있는 다른 적도 30%의 피해로 함께 베고, 타격 7회마다 한 바퀴 돌며 주변의 모든 적에게 50%의 피해를 준다.", {"atk": 1, "cleave": 0.30, "whirl": 0.5})
	# 전설: 거의 나오지 않는다 (RunState.WEIGHT)
	item("king_weight", "왕의 무게", "전설", ["king"], "이것을 끼면 다른 장비는 모두 힘을 잃는다. 전투 중 적의 공격을 5번 이어서 맞지 않고 넘기면, 그 전투 동안 왕이 된다.", {}, "king", {"turns": 5, "atk": 3.5, "fast": 0.4, "armor": 8, "crit": 0.25, "heal": 15})
	# ------------------------------------------------ 가호
	boon("love", "사랑의 가호", "최대 체력과 현재 체력이 각각 10 늘어난다.", Color(1.0, 0.45, 0.5))
	boon("patience", "인내의 가호", "전투마다 처음 받는 피해를 1회 무효로 한다.", Color(0.5, 0.75, 1.0))
	boon("revenge", "복수의 가호", "피해를 받으면 3초간 공격력이 3 는다. 겹치지 않고 시간만 갱신된다.", Color(1.0, 0.25, 0.1))
	boon("mercy", "자비의 가호", "일반전에서 승리하면 체력을 5 더 회복한다.", Color(0.6, 1.0, 0.6))
	boon("greed", "탐욕의 가호", "일반전 승리 보상에 영혼 조각 3개를 더한다.", Color(1.0, 0.8, 0.25))
	boon("courage", "용기의 가호", "적이 하나만 남아 있는 동안 공격력이 2 는다.", Color(1.0, 0.6, 0.2))
	boon("silence", "침묵의 가호", "회피에 성공하면 다음 직접 공격이 반드시 치명타가 된다. 1회만 쌓인다. 회피는 사냥만 쓸 수 있다.", Color(0.75, 0.6, 1.0))
	# ------------------------------------------------ 적: 1막
	enemy("lancer", "녹슨 창병", {"max_hp": 18, "speed": 1.7, "size": 1.0,
		"behavior": "멀찍이 서서 창을 뒤로 뺐다가 똑바로 찌른다.", "danger": "찌르기: 바닥에 직선이 그어지고 1.2초 뒤 피해 {thrust}"},
		[{"id": "thrust", "name": "찌르기", "shape": "line", "wind": 1.2, "dmg": 6, "len": 4.2, "wid": 0.9, "open": 1.0, "rest": 0.7, "cd": 0.9, "min": 0.0, "max": 3.4, "w": 1.0, "cue": "thrust"}])
	enemy("starved", "굶은 자", {"max_hp": 18, "speed": 2.6, "jab": 1, "size": 1.0, "radius": 0.38,
		"behavior": "떼 지어 달려들어 손톱으로 할퀸다.", "danger": "할퀴기: 0.7초 웅크린 뒤 앞쪽을 긁어 피해 {claw}"},
		[{"id": "claw", "name": "할퀴기", "shape": "arc", "wind": 0.7, "dmg": 4, "rad": 1.9, "ang": 55.0, "open": 0.8, "rest": 0.5, "cd": 1.1, "min": 0.0, "max": 1.5, "w": 1.0, "cue": "claw"}])
	enemy("crossbow", "석궁병", {"max_hp": 15, "speed": 1.7, "jab": 1, "keep": 6.5, "ranged": true,
		"behavior": "뒤로 물러나며 화살을 쏜다. 붙으면 약하다.", "danger": "저격: 1.1초 조준한 뒤 곧게 날아와 피해 {bolt}"},
		[{"id": "bolt", "name": "저격", "shape": "bolt", "wind": 1.1, "dmg": 6, "len": 14.0, "wid": 0.35, "open": 0.4, "rest": 0.4, "cd": 1.7, "min": 0.0, "max": 13.0, "w": 1.0, "cue": "aim"}])
	enemy("butcher", "갈고리 백정", {"max_hp": 100, "speed": 1.6, "jab": 3, "size": 1.12, "radius": 0.6, "special": "rage",
		"behavior": "느리게 다가와 넓게 휘두른다. 체력이 절반 아래로 떨어지면 빨라진다.", "danger": "내려찍기: 바닥에 원이 그려지고 1.3초 뒤 피해 {chop}, 방어 불가"},
		[{"id": "swing", "name": "큰 칼 휘두르기", "shape": "arc", "wind": 1.0, "dmg": 7, "rad": 2.6, "ang": 75.0, "open": 1.0, "rest": 0.6, "cd": 0.9, "min": 0.0, "max": 2.0, "w": 2.0, "cue": "sweep"},
		{"id": "chop", "name": "내려찍기", "shape": "circle", "wind": 1.3, "dmg": 11, "rad": 1.7, "unblock": true, "open": 1.6, "rest": 0.8, "cd": 1.0, "min": 0.0, "max": 3.2, "w": 1.0, "cue": "slam"}])
	enemy("nailer", "못 든 시종", {"max_hp": 42, "speed": 1.9,
		"behavior": "어깨를 뒤로 당겼다가 긴 못을 찌른다. 이 막의 보스와 같은 동작이다.", "danger": "못 찌르기: 직선 1.2초 뒤 피해 {nail}. 정확히 막으면 비틀거린다"},
		[{"id": "nail", "name": "못 찌르기", "shape": "line", "wind": 1.2, "dmg": 7, "len": 4.6, "wid": 1.0, "open": 1.5, "rest": 0.7, "cd": 1.0, "min": 0.0, "max": 3.6, "w": 1.0, "cue": "thrust"}])
	enemy("hammerer", "망치 든 시종", {"max_hp": 50, "speed": 1.6, "jab": 3, "size": 1.05, "radius": 0.45,
		"behavior": "종소리에 맞춰 망치를 내려찍는다. 이 막의 보스와 같은 동작이다.", "danger": "내려찍기: 종이 두 번 울린 직후 피해 {hammer}, 방어 불가. 빗나가면 망치가 박힌다"},
		[{"id": "hammer", "name": "망치 내려찍기", "shape": "circle", "wind": 1.6, "dmg": 9, "rad": 1.7, "unblock": true, "bells": [0.4, 1.4], "open": 2.0, "rest": 0.8, "cd": 1.1, "min": 0.0, "max": 3.0, "w": 1.0, "cue": "slam"}])
	enemy("executioner", "못 박는 자", {"max_hp": 220, "speed": 1.5, "size": 2.9, "radius": 1.0, "boss": true, "special": "nails", "phases": [0.5],
		"behavior": "녹슨 못과 망치를 든 거대한 사형집행인. 직선은 옆으로, 종소리는 균열 밖으로. 체력이 절반이 되면 2페이지: 못을 폭발시키고 더 빨라지며, 망치를 세 번 이어 찍으며 쫓아오고, 종을 일부러 늦게 치기도 하며, 사슬을 한 바퀴 돌린다.",
		"danger": "망치 내려찍기: 두 번째 종 직후 피해 {hammer}, 방어 불가 · 세 번 찍기: 발밑에 차례로 피해 {triple}, 멈추지 말 것 · 늦은 망치: 종이 울린 뒤 한 박자 늦게 피해 {late}"},
		[{"id": "nail", "name": "못 찌르기", "shape": "line", "wind": 1.2, "dmg": 10, "len": 7.5, "wid": 1.5, "track": 0.25, "open": 1.5, "rest": 0.8, "cd": 0.9, "min": 0.0, "max": 6.0, "w": 1.3, "cue": "thrust"},
		{"id": "hammer", "name": "망치 내려찍기", "shape": "circle", "wind": 1.7, "dmg": 16, "rad": 2.9, "unblock": true, "bells": [0.45, 1.5], "open": 2.0, "rest": 1.0, "cd": 1.0, "min": 0.0, "max": 5.5, "w": 1.0, "cue": "slam"},
		{"id": "nails", "name": "못 폭발", "shape": "nails", "wind": 1.8, "gap": 1.0, "count": 3, "dmg": 8, "rad": 3.6, "unblock": true, "open": 3.0, "rest": 3.0, "cd": 0.8, "start": 2, "w": 0.0, "cue": "plant"},
		# 세 번 찍기: 병사가 선 자리에 차례로 떨어진다. 계속 움직여야 한다
		{"id": "triple", "name": "세 번 찍기", "phase": 2, "shape": "seq", "wind": 1.0, "dmg": 9, "rad": 1.5, "unblock": true, "open": 1.8, "rest": 0.8, "cd": 1.0, "min": 0.0, "max": 13.0, "w": 0.9, "cue": "slam",
			"steps": [{"at": 0.0, "dur": 1.0, "k": "circle", "from": "hero"}, {"at": 0.75, "dur": 0.95, "k": "circle", "from": "hero"}, {"at": 1.5, "dur": 0.9, "k": "circle", "from": "hero", "rad": 1.9, "leap": true}]},
		# 늦은 망치: 종을 두 번 빠르게 치고, 한 박자 쉬었다가 내려찍는다. 종에 맞춰 피하면 맞는다
		{"id": "late", "name": "늦은 망치", "phase": 2, "shape": "seq", "wind": 2.4, "dmg": 15, "rad": 2.4, "unblock": true, "bells": [0.35, 0.8], "open": 2.2, "rest": 1.0, "cd": 1.0, "min": 0.0, "max": 5.5, "w": 0.7, "cue": "slam",
			"steps": [{"at": 0.0, "dur": 2.4, "k": "circle", "from": "hero"}]},
		# 사슬 돌리기: 앞을 쓸고 곧바로 뒤를 쓴다. 막을 수 있다
		{"id": "chain", "name": "사슬 돌리기", "phase": 2, "shape": "seq", "wind": 1.0, "dmg": 9, "rad": 3.3, "ang": 95.0, "open": 1.4, "rest": 0.8, "cd": 0.9, "min": 0.0, "max": 3.0, "w": 0.9, "cue": "sweep",
			"steps": [{"at": 0.0, "dur": 1.0, "k": "arc", "from": "self"}, {"at": 0.55, "dur": 1.0, "k": "arc", "from": "self", "rot": 180.0}]}])
	enemy("candle_child", "촛불 아이", {"jab": 1, "max_hp": 9, "speed": 2.9, "size": 0.72, "radius": 0.28, "special": "burst",
		"behavior": "작고 약하지만 떼로 온다. 쓰러지면 그 자리에서 촛농이 터진다.", "danger": "촛농: 쓰러지고 0.9초 뒤 발밑의 원에 피해 {scald}. 곧바로 비켜서야 한다"},
		[{"id": "scald", "name": "촛농 끼얹기", "shape": "arc", "wind": 0.8, "dmg": 3, "rad": 1.6, "ang": 50.0, "open": 0.9, "rest": 0.5, "cd": 1.3, "min": 0.0, "max": 1.2, "w": 1.0, "cue": "claw"}])
	enemy("plank_guard", "문짝 든 시종", {"max_hp": 34, "speed": 1.7, "size": 1.05, "radius": 0.5, "special": "shield",
		"behavior": "떼어 낸 문 뒤에 숨어 다가온다. 직접 공격은 절반만 통한다. 헛치거나 막혀 비틀거릴 때, 또는 기절했을 때 온전히 맞는다.", "danger": "못 몽둥이: 1.1초 뒤 부채꼴로 피해 {club}"},
		[{"id": "club", "name": "못 몽둥이", "shape": "arc", "wind": 1.1, "dmg": 7, "rad": 2.3, "ang": 60.0, "open": 1.8, "rest": 0.7, "cd": 1.2, "min": 0.0, "max": 1.8, "w": 1.0, "cue": "sweep"}])
	enemy("bell_ringer", "종 치는 시종", {"jab": 1, "max_hp": 24, "speed": 1.6, "size": 1.0, "keep": 6.0, "ranged": true,
		"behavior": "뒤에서 종을 울려 다친 동료를 일으킨다. 먼저 쓰러뜨리거나 기절시키면 종이 끊긴다.", "danger": "치유의 종: 2초 뒤 다친 동료의 체력을 25% 되돌린다. 붙으면 종으로 후려쳐 피해 {swing}"},
		[{"id": "mend", "name": "치유의 종", "shape": "chant", "wind": 2.0, "dmg": 0, "rad": 9.0, "heal": 0.25, "bells": [0.6, 1.3, 1.95], "open": 1.2, "cd": 4.5, "min": 0.0, "max": 20.0, "w": 3.0, "cue": "weave"},
		{"id": "swing", "name": "종 휘두르기", "shape": "arc", "wind": 0.9, "dmg": 5, "rad": 2.0, "ang": 55.0, "open": 1.0, "rest": 0.6, "cd": 1.4, "min": 0.0, "max": 1.5, "w": 1.0, "cue": "sweep"}])
	# ------------------------------------------------ 적: 2막
	enemy("knot", "매듭", {"max_hp": 7, "radius": 0.45, "fixed": true, "behavior": "끊으면 실이 풀린다."}, [])
	enemy("spinner", "실 잣는 아이", {"special": "weaver", "max_hp": 44, "speed": 1.8, "jab": 1, "keep": 5.0, "ranged": true, "radius": 0.35,
		"behavior": "붉은 실로 길을 막는다. 가운데 매듭을 끊으면 실이 풀리고 아이가 비틀거린다.", "danger": "실 조이기: 매듭을 두고 6초가 지나면 실이 조여 피해 {thread}, 방어 불가"},
		[{"id": "thread", "name": "실 조이기", "shape": "thread", "wind": 0.9, "dmg": 8, "life": 6.0, "span": 3.6, "unblock": true, "open": 2.0, "rest": 0.5, "cd": 4.5, "min": 0.0, "max": 13.0, "w": 1.0, "cue": "weave"},
		{"id": "prick", "name": "북 찌르기", "shape": "arc", "wind": 0.7, "dmg": 5, "rad": 1.7, "ang": 45.0, "open": 0.8, "rest": 0.5, "cd": 1.2, "min": 0.0, "max": 1.3, "w": 2.0, "cue": "claw"}])
	enemy("maid", "바늘 시녀", {"max_hp": 36, "speed": 2.5,
		"behavior": "멀리서 단숨에 꿰뚫고 지나간다.", "danger": "꿰뚫기: 긴 직선 1.0초 뒤 피해 {pierce}. 지나간 뒤 등을 보인다"},
		[{"id": "pierce", "name": "꿰뚫기", "shape": "dash", "wind": 1.0, "dmg": 8, "len": 6.0, "wid": 0.9, "open": 1.3, "rest": 0.7, "cd": 1.4, "min": 1.5, "max": 5.2, "w": 1.0, "cue": "thrust"},
		{"id": "stab", "name": "바늘 찌르기", "shape": "line", "wind": 0.8, "dmg": 6, "len": 2.6, "wid": 0.7, "open": 0.8, "rest": 0.5, "cd": 1.0, "min": 0.0, "max": 1.9, "w": 1.0, "cue": "thrust"}])
	enemy("knotter", "매듭 늙은이", {"max_hp": 125, "speed": 1.7, "size": 1.12, "radius": 0.55, "special": "knotshield",
		"behavior": "매듭이 살아 있는 동안 받는 피해가 절반이 된다. 매듭부터 끊어야 한다.", "danger": "갈고리: 넓은 부채꼴 1.0초 뒤 피해 {hook}"},
		[{"id": "thread", "name": "실 조이기", "shape": "thread", "wind": 0.9, "dmg": 9, "life": 6.0, "span": 4.0, "unblock": true, "open": 2.0, "rest": 0.4, "cd": 1.0, "min": 0.0, "max": 12.0, "w": 1.0, "cue": "weave"},
		{"id": "hook", "name": "갈고리", "shape": "arc", "wind": 1.0, "dmg": 9, "rad": 2.8, "ang": 65.0, "open": 1.2, "rest": 0.6, "cd": 1.0, "min": 0.0, "max": 2.3, "w": 2.2, "cue": "sweep"}])
	enemy("widow", "실을 꿰는 과부", {"max_hp": 360, "speed": 1.9, "size": 2.7, "radius": 0.9, "boss": true, "special": "cage", "phases": [0.5],
		"behavior": "실로 길을 막고 매듭으로 묶는다. 매듭을 끊으면 스스로 휘청인다. 체력이 절반이 되면 2페이지: 실 우리를 치고 더 빨라지며, 바늘을 부채처럼 뿌리고, 병사를 가운데 두고 실을 엇갈려 긋고, 거미처럼 뛰어들어 내려앉는다.",
		"danger": "큰 바늘: 실 우리에 가둔 뒤 5초 후 피해 {cage}, 방어 불가. 매듭 하나를 끊고 빠져나와야 한다 · 엇갈린 실: 십자로, 다음엔 X자로 피해 {cross}, 방어 불가 · 거미 내려앉기: 피해 {leap} 뒤 곧바로 주변을 휩쓴다"},
		[{"id": "nail", "name": "바늘 찌르기", "shape": "line", "wind": 1.1, "dmg": 11, "len": 8.5, "wid": 1.3, "track": 0.25, "open": 1.5, "rest": 0.8, "cd": 0.8, "min": 0.0, "max": 7.0, "w": 1.3, "cue": "thrust"},
		{"id": "thread", "name": "실 조이기", "shape": "thread", "wind": 1.0, "dmg": 11, "life": 6.0, "span": 5.5, "unblock": true, "open": 2.5, "rest": 0.4, "cd": 1.0, "min": 0.0, "max": 13.0, "w": 0.9, "cue": "weave"},
		{"id": "rain", "name": "바늘 비", "shape": "needles", "wind": 1.0, "count": 4, "gap": 0.6, "dmg": 8, "rad": 1.5, "unblock": true, "open": 1.6, "rest": 0.8, "cd": 0.9, "min": 0.0, "max": 13.0, "w": 0.9, "cue": "plant"},
		{"id": "sweep", "name": "거미팔 휩쓸기", "shape": "arc", "wind": 1.0, "dmg": 9, "rad": 3.6, "ang": 80.0, "open": 1.3, "rest": 0.8, "cd": 0.8, "min": 0.0, "max": 2.6, "w": 1.2, "cue": "sweep"},
		{"id": "cage", "name": "큰 바늘", "shape": "cage", "wind": 5.0, "dmg": 16, "rad": 3.4, "unblock": true, "open": 3.0, "rest": 1.5, "cd": 0.8, "start": 2, "w": 0.0, "cue": "plant"},
		# 바늘 부채: 다섯 줄이 퍼진다. 줄 사이에 서거나 방패로 받는다
		{"id": "fan", "name": "바늘 부채", "phase": 2, "shape": "seq", "wind": 1.1, "dmg": 8, "len": 10.0, "wid": 0.7, "open": 1.2, "rest": 0.7, "cd": 0.9, "min": 2.5, "max": 13.0, "w": 1.0, "cue": "thrust",
			"steps": [{"at": 0.0, "dur": 1.1, "k": "line", "rot": -36.0}, {"at": 0.0, "dur": 1.1, "k": "line", "rot": -18.0}, {"at": 0.0, "dur": 1.1, "k": "line"},
				{"at": 0.0, "dur": 1.1, "k": "line", "rot": 18.0}, {"at": 0.0, "dur": 1.1, "k": "line", "rot": 36.0}]},
		# 엇갈린 실: 병사를 가운데 두고 + 자, 다음엔 그 자리에 X 자
		{"id": "cross", "name": "엇갈린 실", "phase": 2, "shape": "seq", "wind": 1.2, "dmg": 9, "len": 9.0, "wid": 0.9, "unblock": true, "open": 1.6, "rest": 0.8, "cd": 1.0, "min": 0.0, "max": 13.0, "w": 0.8, "cue": "weave",
			"steps": [{"at": 0.0, "dur": 1.2, "k": "line", "from": "hero"}, {"at": 0.0, "dur": 1.2, "k": "line", "from": "hero", "rot": 90.0},
				{"at": 1.0, "dur": 1.1, "k": "line", "from": "hero", "rot": 45.0}, {"at": 1.0, "dur": 1.1, "k": "line", "from": "hero", "rot": 135.0}]},
		# 거미 내려앉기: 병사 자리로 뛰어내린 뒤 곧바로 주변을 한 번 휩쓴다
		{"id": "leap", "name": "거미 내려앉기", "phase": 2, "shape": "seq", "wind": 1.3, "dmg": 12, "rad": 2.0, "unblock": true, "open": 1.8, "rest": 0.8, "cd": 1.0, "min": 3.0, "max": 13.0, "w": 0.8, "cue": "slam",
			"steps": [{"at": 0.0, "dur": 1.3, "k": "circle", "from": "hero", "leap": true}, {"at": 1.32, "dur": 0.8, "k": "circle", "from": "self", "rad": 3.0, "dmg": 8, "unblock": false, "cue": "sweep"}]}])
	enemy("rag_doll", "누더기 인형", {"jab": 1, "max_hp": 13, "speed": 3.1, "size": 0.8, "radius": 0.3,
		"behavior": "바늘을 들고 떼로 달려든다. 멈칫하는 틈이 짧다.", "danger": "바늘 돌진: 0.8초 뒤 짧게 뛰어들어 피해 {poke}"},
		[{"id": "poke", "name": "바늘 돌진", "shape": "dash", "wind": 0.8, "dmg": 4, "len": 2.6, "wid": 0.7, "open": 0.9, "rest": 0.5, "cd": 1.4, "min": 0.0, "max": 2.3, "w": 1.0, "cue": "thrust"}])
	enemy("needler", "바늘 뿌리는 시녀", {"jab": 1, "max_hp": 26, "speed": 1.9, "keep": 5.5, "ranged": true,
		"behavior": "머리의 바늘을 뽑아 부채처럼 뿌린다. 가까이 붙으면 여러 개를 한꺼번에 맞는다.", "danger": "바늘 부채: 1.2초 뒤 다섯 갈래로 날아와 하나마다 피해 {spray}"},
		[{"id": "spray", "name": "바늘 부채", "shape": "fan", "wind": 1.2, "dmg": 5, "count": 5, "gap": 14.0, "len": 12.0, "wid": 0.35, "open": 0.5, "rest": 0.6, "cd": 2.2, "min": 0.0, "max": 11.0, "w": 1.0, "cue": "sweep"}])
	# ------------------------------------------------ 적: 3막
	enemy("hand", "기어다니는 손", {"max_hp": 30, "speed": 3.0, "radius": 0.5, "size": 1.25,
		"behavior": "악마의 손에서 떨어져 나온 손. 손톱으로 기어와 덮친다. 여럿이 번갈아 뛴다.", "danger": "덮치기: 짧은 직선 0.9초 뒤 뛰어들어 피해 {pounce}"},
		[{"id": "pounce", "name": "덮치기", "shape": "dash", "wind": 0.9, "dmg": 8, "len": 3.6, "wid": 1.0, "open": 1.1, "rest": 0.6, "cd": 1.5, "min": 0.0, "max": 3.2, "w": 1.0, "cue": "claw"}])
	enemy("armor", "버려진 병사", {"max_hp": 125, "armor": 1, "speed": 2.0, "jab": 3, "size": 1.12, "radius": 0.5, "special": "riposte",
		"behavior": "먼저 버려진 병사. 네 번 맞을 때마다 곧바로 크게 휘둘러 되받아친다.", "danger": "되받아치기: 0.9초 뒤 넓은 부채꼴로 피해 {riposte}"},
		[{"id": "thrust", "name": "큰 검 찌르기", "shape": "line", "wind": 1.1, "dmg": 10, "len": 4.4, "wid": 1.0, "open": 1.3, "rest": 0.7, "cd": 1.0, "min": 0.0, "max": 3.4, "w": 1.0, "cue": "thrust"},
		{"id": "riposte", "name": "되받아치기", "shape": "arc", "wind": 0.9, "dmg": 10, "rad": 2.8, "ang": 85.0, "open": 1.2, "rest": 0.6, "cd": 0.8, "min": 0.0, "max": 2.2, "w": 0.6, "cue": "sweep"}])
	enemy("cinder", "타다 남은 신자", {"max_hp": 32, "speed": 2.2, "size": 1.0, "radius": 0.42,
		"behavior": "속에서 아직 타고 있다. 내려친 자리에 불이 남아 설 곳이 줄어든다. 쓰러지면 불도 꺼진다.", "danger": "불 내려치기: 원 1.2초 뒤 피해 {smash}, 방어 불가. 그 자리가 2초 동안 탄다"},
		[{"id": "smash", "name": "불 내려치기", "shape": "circle", "wind": 1.2, "dmg": 7, "rad": 1.5, "unblock": true, "fire": true, "zone": 2.0, "burn": 2, "open": 1.4, "rest": 0.8, "cd": 1.7, "min": 0.0, "max": 3.0, "w": 1.0, "cue": "slam"}])
	enemy("clerk", "계약 서기", {"jab": 1, "max_hp": 28, "speed": 1.8, "size": 1.0, "keep": 6.5, "ranged": true,
		"behavior": "뒤에서 계약서를 읽어 동료를 재촉한다. 재촉받은 적은 6초 동안 공격이 30% 빨라진다. 먼저 쓰러뜨리는 것이 좋다.", "danger": "재촉: 1.8초 뒤 동료 모두가 빨라진다 · 깃펜: 곧게 날아와 피해 {quill}"},
		[{"id": "urge", "name": "재촉", "shape": "chant", "wind": 1.8, "dmg": 0, "rad": 9.0, "haste": 6.0, "bells": [0.5, 1.1, 1.7], "open": 1.2, "cd": 4.0, "min": 0.0, "max": 20.0, "w": 2.0, "cue": "weave"},
		{"id": "quill", "name": "깃펜 던지기", "shape": "bolt", "wind": 1.0, "dmg": 6, "len": 14.0, "wid": 0.35, "open": 0.4, "rest": 0.5, "cd": 1.8, "min": 0.0, "max": 13.0, "w": 1.0, "cue": "thrust"}])
	# 3막 보스: 1페이지 왼손 -> 2페이지 오른손이 들어온다 -> 3페이지 얼굴까지 내려와 불을 뿜는다. 체력은 하나를 함께 쓴다
	enemy("contract", "계약의 주인", {"max_hp": 420, "speed": 3.4, "size": 1.0, "radius": 1.5, "boss": true, "special": "all", "reach_max": 1.5, "phases": [0.66, 0.33],
		"spawns": [{"phase": 2, "e": "contract_r", "x": 3.5, "y": -4.0}, {"phase": 3, "e": "devil_face", "x": 0.0, "y": -5.4}],
		"behavior": "악마 본인. 1페이지는 왼손 하나, 체력 2/3 아래로 2페이지에서 오른손이 들어오고, 1/3 아래로 3페이지에서 얼굴까지 판에 내려와 불을 뿜는다. 손이든 얼굴이든 때리면 같은 체력이 준다.",
		"danger": "주먹: 두 번째 종 직후 피해 {hammer}, 방어 불가 · 계약서 소각(2페이지~): 병사가 있는 쪽 절반, 다음엔 반대쪽 피해 {burn} · 3페이지: 불길과 불바다, 판의 절반이 한동안 탄다"},
		[{"id": "nail", "name": "손가락 찌르기", "shape": "line", "wind": 1.15, "dmg": 12, "len": 9.5, "wid": 1.9, "track": 0.25, "open": 1.7, "rest": 0.9, "cd": 0.8, "min": 0.0, "max": 9.0, "w": 1.3, "cue": "thrust"},
		{"id": "hammer", "name": "주먹", "shape": "circle", "wind": 1.7, "dmg": 18, "rad": 3.2, "unblock": true, "bells": [0.45, 1.5], "open": 2.2, "rest": 1.0, "cd": 0.9, "min": 0.0, "max": 7.0, "w": 1.1, "cue": "slam", "jump": true},
		{"id": "sweep", "name": "손등 휩쓸기", "shape": "arc", "wind": 1.1, "dmg": 11, "rad": 4.6, "ang": 75.0, "open": 1.4, "rest": 0.8, "cd": 0.8, "min": 0.0, "max": 3.8, "w": 1.1, "cue": "sweep"},
		{"id": "thread", "name": "실 조이기", "shape": "thread", "wind": 1.0, "dmg": 12, "life": 6.0, "span": 5.5, "unblock": true, "open": 2.5, "rest": 0.4, "cd": 0.9, "min": 0.0, "max": 13.0, "w": 0.7, "cue": "weave"},
		{"id": "nails", "name": "못 폭발", "shape": "nails", "wind": 1.8, "gap": 1.0, "count": 3, "dmg": 10, "rad": 3.6, "unblock": true, "open": 3.0, "rest": 3.0, "cd": 0.8, "start": 2, "w": 0.0, "cue": "plant"},
		{"id": "burn", "name": "계약서 소각", "phase": 2, "shape": "seq", "wind": 1.6, "dmg": 14, "unblock": true, "open": 2.4, "rest": 1.0, "cd": 1.0, "min": 0.0, "max": 13.0, "w": 0.45, "cue": "plant",
			"steps": [{"at": 0.0, "dur": 1.6, "k": "line", "from": "half"}, {"at": 1.7, "dur": 1.3, "k": "line", "from": "half", "flip": true}]}])
	enemy("contract_r", "계약의 주인 · 오른손", {"max_hp": 420, "speed": 3.6, "size": 1.0, "radius": 1.5, "boss": true, "special": "part", "reach_max": 1.5,
		"behavior": "악마의 오른손. 병사를 쫓아 움켜쥐고 손가락으로 판을 가른다.", "danger": "움켜쥐기: 세 번 쫓아와 피해 {grab} · 손가락 건반: 세로줄 두 번 피해 {keys}"},
		[{"id": "nail", "name": "손가락 찌르기", "shape": "line", "wind": 1.15, "dmg": 12, "len": 9.5, "wid": 1.9, "track": 0.25, "open": 1.7, "rest": 0.9, "cd": 0.8, "min": 0.0, "max": 9.0, "w": 0.8, "cue": "thrust"},
		{"id": "sweep", "name": "손등 휩쓸기", "shape": "arc", "wind": 1.1, "dmg": 11, "rad": 4.6, "ang": 75.0, "open": 1.4, "rest": 0.8, "cd": 0.8, "min": 0.0, "max": 3.8, "w": 1.1, "cue": "sweep"},
		{"id": "grab", "name": "움켜쥐기", "shape": "seq", "wind": 1.15, "dmg": 8, "rad": 1.3, "unblock": true, "open": 2.0, "rest": 0.9, "cd": 0.9, "min": 0.0, "max": 13.0, "w": 0.9, "cue": "slam",
			"steps": [{"at": 0.0, "dur": 1.15, "k": "circle", "from": "hero"}, {"at": 0.55, "dur": 1.0, "k": "circle", "from": "hero"}, {"at": 1.0, "dur": 0.9, "k": "circle", "from": "hero", "rad": 1.8, "leap": true}]},
		{"id": "keys", "name": "손가락 건반", "shape": "seq", "wind": 1.3, "dmg": 11, "wid": 1.3, "unblock": true, "open": 1.8, "rest": 0.8, "cd": 0.9, "min": 0.0, "max": 13.0, "w": 0.9, "cue": "thrust",
			"steps": [{"at": 0.0, "dur": 1.3, "k": "line", "from": "col", "dx": -2.6}, {"at": 0.0, "dur": 1.3, "k": "line", "from": "col", "dx": 0.0}, {"at": 0.0, "dur": 1.3, "k": "line", "from": "col", "dx": 2.6},
				{"at": 1.1, "dur": 1.2, "k": "line", "from": "col", "dx": -1.3}, {"at": 1.1, "dur": 1.2, "k": "line", "from": "col", "dx": 1.3}, {"at": 1.1, "dur": 1.2, "k": "line", "from": "col", "dx": -3.9}, {"at": 1.1, "dur": 1.2, "k": "line", "from": "col", "dx": 3.9}]}])
	enemy("devil_face", "계약의 주인 · 얼굴", {"max_hp": 420, "speed": 0.0, "size": 1.0, "radius": 1.3, "boss": true, "special": "part", "reach_max": -4.0,
		"behavior": "판 끝까지 내려온 악마의 얼굴. 불을 뿜고 판의 절반을 불바다로 만든다. 가까이 가면 때릴 수 있다.", "danger": "불길: 세 갈래로 쓸어 피해 {breath}, 방어 불가 · 불바다: 판 절반이 6초 동안 탄다, 피해 {inferno}"},
		[{"id": "breath", "name": "불길", "shape": "seq", "wind": 1.2, "dmg": 13, "len": 13.0, "wid": 2.4, "unblock": true, "fire": true, "open": 1.8, "rest": 1.0, "cd": 1.0, "min": 0.0, "max": 14.0, "w": 1.0, "cue": "fire",
			"steps": [{"at": 0.0, "dur": 1.2, "k": "line", "rot": -28.0}, {"at": 0.45, "dur": 1.2, "k": "line"}, {"at": 0.9, "dur": 1.2, "k": "line", "rot": 28.0, "zone": 3.0, "burn": 3}]},
		{"id": "inferno", "name": "불바다", "shape": "seq", "wind": 1.5, "dmg": 9, "unblock": true, "fire": true, "start": 3, "open": 2.0, "rest": 1.2, "cd": 1.2, "min": 0.0, "max": 14.0, "w": 0.8, "cue": "fire",
			"steps": [{"at": 0.0, "dur": 1.5, "k": "line", "from": "half", "zone": 6.0, "burn": 4}]}])
	# ------------------------------------------------ 전투 구성
	enc("a1_1", "틈에서 기어 나온 것", [["lancer", 0, -4.5], ["candle_child", -2.5, -4], ["candle_child", 2.5, -4]])
	enc("a1_2", "굶주린 무리", [["starved", -3, -4], ["starved", 3, -4], ["starved", 0, -3.5], ["candle_child", -1.5, -5], ["candle_child", 1.5, -5], ["crossbow", 0, -6]], {"hpk": 0.92, "dmk": 0.78})
	enc("a1_3", "이 빠진 대열", [["lancer", -2.5, -4], ["lancer", 2.5, -4], ["starved", 0, -3.5], ["starved", -4, -4.5], ["candle_child", 4, -4.5], ["candle_child", 1.2, -5], ["crossbow", 3, -6]], {"hpk": 0.95, "dmk": 0.85})
	enc("a1_3e", "도살대", [["butcher", -2, -4], ["butcher", 2, -4], ["starved", -4.5, -4.5], ["starved", 4.5, -4.5], ["candle_child", -1, -5.5], ["candle_child", 1, -5.5], ["candle_child", 0, -3], ["bell_ringer", 0, -6]], {"hpk": 0.58, "dmk": 0.66, "elite": true, "elite_note": "피 냄새: 백정 둘 모두, 체력이 절반 아래로 떨어지면 공격 준비와 간격이 30% 빨라진다."})
	enc("a1_4", "사형집행인의 시종들", [["nailer", -2.5, -4.5], ["hammerer", 2.5, -4.5], ["plank_guard", 0, -3.5], ["candle_child", -4, -4], ["candle_child", 4, -4], ["bell_ringer", 0, -6]], {"hpk": 0.82, "dmk": 0.62})
	enc("a1_boss", "못 박는 자", [["executioner", 0, -4.5]], {"boss": true, "hp_mul": 1.35, "dmg_mul": 1.05})
	enc("a2_1", "붉은 실", [["spinner", 0, -5.5], ["lancer", -2.5, -4], ["lancer", 2.5, -4], ["rag_doll", -4, -4.5], ["rag_doll", 4, -4.5], ["rag_doll", 0, -3.5]], {"hpk": 0.95, "dmk": 0.9})
	enc("a2_2", "바느질방", [["maid", -3, -4.5], ["maid", 3, -4.5], ["rag_doll", -1.2, -3.5], ["rag_doll", 1.2, -3.5], ["needler", 0, -6], ["crossbow", 3, -6]], {"hpk": 0.88, "dmk": 0.68})
	enc("a2_3", "꿰맨 무리", [["maid", 0, -4], ["plank_guard", 0, -3], ["starved", -3, -4], ["starved", 3, -4], ["rag_doll", -4.5, -4.5], ["rag_doll", 4.5, -4.5], ["spinner", -2, -6], ["bell_ringer", 2, -6]])
	enc("a2_3e", "매듭방", [["knotter", -2.2, -4.5], ["knotter", 2.2, -4.5], ["rag_doll", -4.5, -4], ["rag_doll", 4.5, -4], ["rag_doll", -1, -3], ["rag_doll", 1, -3], ["maid", 0, -5.5], ["needler", 0, -6.2]], {"hpk": 0.75, "dmk": 0.8, "elite": true, "elite_note": "실타래 껍질: 늙은이 둘이 번갈아 실을 친다. 제 매듭이 살아 있는 동안 받는 피해가 절반이 된다."})
	enc("a2_4", "과부의 심부름꾼", [["spinner", -2.5, -5], ["maid", 2.5, -4.5], ["maid", 0, -5.5], ["plank_guard", 0, -3.5], ["rag_doll", -4, -4], ["rag_doll", 4, -4], ["needler", 2, -6]], {"hpk": 0.95, "dmk": 0.9})
	enc("a2_boss", "실을 꿰는 과부", [["widow", 0, -4.5]], {"boss": true, "hp_mul": 1.5, "dmg_mul": 1.15})
	enc("a3_1", "다시 울리는 종", [["hammerer", -2.5, -4.5], ["nailer", 2.5, -4.5], ["plank_guard", 0, -3.5], ["cinder", -4.5, -4], ["rag_doll", 4.5, -4], ["rag_doll", 3.5, -5.5], ["spinner", -2, -6], ["bell_ringer", 2, -6]], {"hpk": 0.72, "dmk": 0.62})
	enc("a3_2", "손버릇", [["hand", -3, -4], ["hand", 3, -4], ["hand", 0, -5.5], ["hand", -5, -5], ["hand", 5, -5], ["cinder", 0, -3.5], ["clerk", 0, -6.2]], {"hpk": 0.85, "dmk": 0.72})
	enc("a3_3", "버릇 나쁜 손들", [["hand", -2.5, -4], ["hand", 2.5, -4], ["hand", 0, -3.5], ["cinder", -4.5, -4.5], ["cinder", 4.5, -4.5], ["crossbow", -3, -6], ["crossbow", 3, -6], ["clerk", 0, -6.2]], {"hpk": 0.82, "dmk": 0.7})
	enc("a3_3e", "먼저 온 병사들", [["armor", -2.2, -4.5], ["armor", 2.2, -4.5], ["hand", -4.5, -4], ["hand", 4.5, -4], ["hand", 0, -3.5], ["cinder", -1, -5.5], ["cinder", 1, -5.5], ["needler", 3.5, -6], ["clerk", -3.5, -6]], {"hpk": 0.62, "dmk": 0.64, "elite": true, "elite_note": "되갚음: 병사 둘 모두, 네 번 맞을 때마다 곧바로 넓게 되받아친다."})
	enc("a3_4", "손가락과 망치", [["hand", -3, -4.5], ["hand", 3, -4.5], ["hand", 0, -3.5], ["hammerer", 0, -5], ["maid", -4.5, -5], ["maid", 4.5, -5], ["needler", 2, -6], ["clerk", -2, -6]], {"hpk": 0.88, "dmk": 0.8})
	enc("a3_boss", "계약의 주인", [["contract", 0, -4.0]], {"boss": true, "hp_mul": 1.6, "dmg_mul": 1.15})
	print("DATA OK")
	quit()