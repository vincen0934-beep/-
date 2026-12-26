class_name Stage
extends Node3D
## 방 두 개, 문, 탁자, 악마, 의자, 내 몸, 촛불(가호), 장비 홈, 조각 병. 규칙은 모르고 보여 주기만 한다.
## 방은 game_room_two.blend, 악마는 Vespers_Hands.blend 에서 왔다. 좌표: 플레이어 +Z, 악마 -Z.

const FLOOR := 1.1005                      # 싸움판 높이
const U := 0.06                            # 판정 1 m = 탁자 위 6 cm
const CZ := -0.12                          # 싸움판 가운데
const SEAT_EYE := Vector3(0, 1.72, 1.50)
const CHAIR_IN := Vector3(0, 0, 1.53)
# 처음 의자: 탁자와의 사이에 의자 하나가 들어갈 만큼 떨어져, 북서쪽보다 조금 더 서쪽을 본다 (북 = 악마 쪽)
const CHAIR_OUT := Vector3(0.38, 0, 2.53)
const CHAIR_OUT_ROT := 1.01                # 58도. 북서가 45도, 서가 90도
const CHAIR_SLIDE := 0.45                  # 앉을 때 보던 방향 그대로 미끄러져 오는 거리
const SLOT_Z := 0.66
const BOON_Z := 0.44


class DevilMind:                           # devil.gd 가 읽는 감정
	var mode := "play"
	var emo_kind := "joy"
	var emo_step := 0
	var devil_talk_t := 0.0
	var devil_talk := ""
	var has_run := true
	var sfx


var mind := DevilMind.new()
var devil: Devil
var devil_look := Vector3(0, 1.6, 1.4)
const NO_LAMP := 8                         # 등불이 비추지 않는 층 (방의 벽과 바닥)
var near_side: Array = []                  # 괴물의 방에 있는 것
var far_rooms: Array = []                  # 처음 눈뜨는 방
var room_seen: Array = []
var devil_alive := true                    # 매 프레임 움직일지
var t := 0.0
var rng := RandomNumberGenerator.new()
var env: Environment
var cam: Camera3D
var door: Node3D
var chair: Node3D
var me: Player                             # 내 몸
var lamp: SpotLight3D
var room_lights: Array = []                # [빛, 기본 세기, 방]
var figure_lights: Array = []              # 말에게만 닿는 빛
var corner: Array = []                     # 판 네 귀퉁이의 초
var boon_nodes: Array = []
var slot_items: Array = []
var item_src := {}
var shard_nodes: Array = []
var slot_shown: Array = []
var boon_shown: Array = []
var board_mat: ShaderMaterial
var arena: Node3D                          # 보스전에만 보이는 무대 장식
var arena_act := 0
var arena_t := 0.0
var back_light: OmniLight3D                # 악마 뒤의 붉은 빛
var env_base := {}
var glass: Array = []                      # 등불의 빛나는 유리
var dread := 0.0                           # 잡아먹히는 장면: 방의 불이 꺼진 정도 0~1

# 보스전 무대: 막마다 보스에 맞춘 빛, 안개, 판의 색, 장식
const ARENAS := {
	1: {"fog": Color(0.10, 0.03, 0.012), "fog_d": 0.09, "amb": Color(0.55, 0.25, 0.14), "amb_e": 0.16, "room": 0.18,
		"candle": Color(1.0, 0.36, 0.1), "tint": Color(0.5, 0.16, 0.07), "tint_a": 0.45, "back": Color(1.0, 0.22, 0.04), "back_e": 3.6, "sat": 0.8},
	2: {"fog": Color(0.022, 0.03, 0.045), "fog_d": 0.11, "amb": Color(0.42, 0.52, 0.75), "amb_e": 0.22, "room": 0.12,
		"candle": Color(0.55, 0.75, 1.0), "tint": Color(0.36, 0.38, 0.45), "tint_a": 0.4, "back": Color(0.35, 0.5, 1.0), "back_e": 2.4, "sat": 0.55},
	3: {"fog": Color(0.07, 0.0, 0.012), "fog_d": 0.13, "amb": Color(0.6, 0.08, 0.1), "amb_e": 0.18, "room": 0.08,
		"candle": Color(0.95, 0.08, 0.12), "tint": Color(0.3, 0.03, 0.03), "tint_a": 0.55, "back": Color(1.0, 0.02, 0.05), "back_e": 5.0, "sat": 0.9},
}


static func at(p: Vector2, h := 0.0) -> Vector3:
	return Vector3(p.x * U, FLOOR + h * U, CZ + p.y * U)


func setup(sfx) -> void:
	rng.seed = 11
	mind.sfx = sfx
	_env()
	_room()
	_lights()
	_board()
	devil = Devil.new()
	add_child(devil)
	devil.setup(mind)
	devil.slammed.connect(func(s): sfx.play("slam", -8.0 + 6.0 * s))
	cam = Camera3D.new()
	cam.fov = 60.0
	cam.near = 0.03
	cam.far = 40.0
	add_child(cam)
	cam.make_current()
	me = Player.new()
	add_child(me)
	me.setup(cam)
	for c in get_children():                   # 옆방에서 문이 닫혀 있으면 안 보이는 것들
		if c is GeometryInstance3D and c.visible or c == devil:
			near_side.append(c)
	near_side.append(lamp)


## 가볍게 줄인 모델이 있으면 그것을, 없으면 원래 것을 쓴다 (tools/make_light_models.gd)
static func light_mesh(k: String, full: Mesh) -> Mesh:
	var p := "res://models/light/%s.res" % k
	return load(p) if ResourceLoader.exists(p) else full


# 문이 닫혀 있으면 벽 너머의 방은 그리지 않는다
func _hide_other_room() -> void:
	var open := absf(door.rotation.y) > 0.002
	var far_side := cam.global_position.z > door.global_position.z
	if [open, far_side] == room_seen:
		return
	room_seen = [open, far_side]
	for n in near_side:
		n.visible = open or not far_side
	for n in far_rooms:
		n.visible = open or far_side


func _env() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.008, 0.007, 0.008)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.30, 0.31, 0.38)
	env.ambient_light_energy = 0.2
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.85
	env.adjustment_contrast = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.012, 0.011, 0.014)
	env.fog_density = 0.055
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.03
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _room() -> void:
	var room: Node3D = load("res://models/room2.glb").instantiate()
	add_child(room)
	var data: Dictionary = load("res://models/room2_materials.json").data
	var cache := {}
	for mi in room.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		var moving: bool = m.name in ["Door", "ChairP"]
		for s in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(s)
			if src == null or not data.has(src.resource_name):
				continue
			var key := src.resource_name + ("*" if moving else "")
			if not cache.has(key):
				cache[key] = _material(data[src.resource_name], not moving, src.resource_name.begins_with("Walnut") or src.resource_name.begins_with("Oxblood"))
			m.set_surface_override_material(s, cache[key])
	for m in room.find_children("Room*", "MeshInstance3D", true, false):
		m.layers = NO_LAMP
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if m.name in ["RoomA_mid", "RoomA_north"]:      # 문틀이 붙은 두 덩어리(RoomA_south, RoomB_near)는 늘 그린다
			near_side.append(m)
		elif m.name == "RoomB_far":
			far_rooms.append(m)
	for n in ["Table", "ChairP", "ChairD"]:
		near_side.append(room.find_child(n, true, false))
	door = room.find_child("Door", true, false)
	chair = room.find_child("ChairP", true, false)
	chair_out(true)


# 블렌더의 "노이즈 -> 색 경사 -> 바탕색 + 범프" 재질을 Godot 재질로 다시 만든다
func _material(d: Dictionary, world: bool, tabletop := false) -> Material:
	var m := StandardMaterial3D.new()
	m.roughness = d.get("rough", 0.8)
	m.metallic = float(d.get("metal", 0.0)) * 0.5
	if d.has("emission"):
		var e: Array = d["emission"]
		m.albedo_color = Color(e[0], e[1], e[2]).linear_to_srgb()
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 2.6
		glass.append(m)
		return m
	if not d.has("ramp"):
		var b: Array = d.get("base", [0.5, 0.5, 0.5])
		m.albedo_color = Color(b[0], b[1], b[2]).linear_to_srgb()
		return m
	var grad := Gradient.new()
	var ramp: Array = d["ramp"]
	# NoiseTexture2D 는 값을 0~1로 펴서 돌려준다. 블렌더의 좁은 분포와 비슷해지도록 경사를 넓힌다
	grad.offsets = PackedFloat32Array([maxf(0.0, ramp[0][0] - 0.2), minf(1.0, ramp[1][0] + 0.2)])
	grad.colors = PackedColorArray([Color(ramp[0][1][0], ramp[0][1][1], ramp[0][1][2]).linear_to_srgb(), Color(ramp[1][1][0], ramp[1][1][1], ramp[1][1][2]).linear_to_srgb()])
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_PERLIN
	n.frequency = 4.0 / 256.0
	n.fractal_octaves = 5
	n.seed = rng.randi()
	var tex := NoiseTexture2D.new()
	tex.seamless = true
	tex.width = 256
	tex.height = 256
	tex.generate_mipmaps = true
	tex.noise = n
	tex.color_ramp = grad
	m.albedo_texture = tex
	if tabletop:                               # 등불 바로 아래라 과하게 밝아지지 않게
		m.albedo_color = Color(0.42, 0.36, 0.33)
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.noise = n
	nt.as_normal_map = true
	nt.bump_strength = 6.0
	m.normal_enabled = true
	m.normal_texture = nt
	m.normal_scale = d.get("bump", 0.5)
	var sc: float = d.get("scale", 4.0) / 4.0
	var st: Array = d.get("stretch", [1, 1, 1])
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world
	m.uv1_scale = Vector3(st[0], st[2], st[1]) * sc
	return m


func _omni(p: Vector3, c: Color, e: float, r: float, room := 0) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.position = p
	o.light_color = c
	o.light_energy = e
	o.omni_range = r
	add_child(o)
	room_lights.append([o, e, room])
	return o


func _lights() -> void:
	for z in [4.23, 1.425, -1.425, -4.23]:
		_omni(Vector3(0, 3.05, z), Color(1, 0.68, 0.42), 0.55, 5.5, 1)
	for z in [10.05, 12.86, 15.7]:
		_omni(Vector3(0, 3.05, z), Color(0.75, 0.72, 0.8), 0.5 if z < 13.0 else 0.25, 6.0, 2)
	_omni(Vector3(0, 1.2, 7.9), Color(1, 0.55, 0.3), 0.35, 2.6, 2)              # 문틈의 빛
	for sx in [-1.0, 1.0]:
		_omni(Vector3(sx * 3.0, 2.0, 0.6), Color(0.95, 0.5, 0.28) if sx < 0.0 else Color(0.45, 0.55, 0.85), 0.7, 4.2, 1)
	back_light = _omni(Vector3(0, 2.6, -2.7), Color(0.85, 0.12, 0.07), 2.2, 3.6, 1)          # 악마 뒤의 붉은 빛
	lamp = SpotLight3D.new()
	lamp.position = Vector3(0.12, 3.0, 0.15)
	lamp.rotation = Vector3(-PI / 2, 0, 0)
	lamp.spot_angle = 31.0
	lamp.spot_range = 4.2
	lamp.light_energy = 3.0
	lamp.light_color = Color(1, 0.82, 0.6)
	lamp.shadow_enabled = true
	lamp.light_cull_mask = 0xFFFFF & ~(NO_LAMP | 2)      # 그림자 빛은 닿는 것마다 한 번 더 그리므로, 탁자 둘레에만 비춘다
	lamp.shadow_bias = 0.01
	lamp.shadow_normal_bias = 0.5
	add_child(lamp)
	# 말에게만 닿는 빛 (3번 층): 어두운 판 위에서도 투구, 무기, 방패가 읽히게
	for q in [[Vector3(-0.35, 1.75, 0.65), Color(1, 0.8, 0.6), 1.5], [Vector3(0.3, 1.55, -0.75), Color(0.6, 0.7, 1.0), 1.1]]:
		var o := OmniLight3D.new()
		o.position = q[0]
		o.light_color = q[1]
		o.light_energy = q[2]
		o.omni_range = 1.5
		o.light_cull_mask = 4
		add_child(o)
		figure_lights.append([o, q[2]])


static func mat(c: Color, rough := 0.8, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m


# 움직이지 않는 잔조각을 재질마다 한 덩어리로 합친다. 조각마다 따로 그리면 웹에서 특히 느리다
func _fuse(top: Node3D) -> void:
	var by := {}
	for mi in top.find_children("*", "MeshInstance3D", true, false):
		var xf: Transform3D = mi.transform
		var p: Node = mi.get_parent()
		while p != top:
			xf = p.transform * xf
			p = p.get_parent()
		var k: Material = mi.material_override
		if not by.has(k):
			by[k] = SurfaceTool.new()
			by[k].begin(Mesh.PRIMITIVE_TRIANGLES)
		by[k].append_from(mi.mesh, 0, xf)
	for c in top.get_children():
		c.free()
	for k in by:
		put(by[k].commit(), k, Vector3.ZERO, top)


func put(mesh: Mesh, m: Material, p: Vector3, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = p
	parent.add_child(mi)
	return mi


static func box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


static func cyl(r0: float, r1: float, h: float, n := 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r0
	c.bottom_radius = r1
	c.height = h
	c.radial_segments = n
	c.rings = 1
	return c


func _board() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.14, 1.89)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/board.gdshader")
	sm.set_shader_parameter("baked", load("res://images/board.png"))
	board_mat = sm
	put(pm, sm, Vector3(0, FLOOR, 0))
	var edge := Node3D.new()
	add_child(edge)
	# 장비 홈 8개: 플레이어 앞쪽에 한 줄
	var hole := mat(Color(0.015, 0.009, 0.007), 1.0)
	var brass := mat(Color(0.42, 0.28, 0.12), 0.45, 0.4)
	for i in 8:
		var c := slot_pos(i)
		put(box(Vector3(0.118, 0.0016, 0.118)), hole, c, edge)
		for s in [-1.0, 1.0]:
			put(box(Vector3(0.126, 0.005, 0.004)), brass, c + Vector3(0, 0.0015, s * 0.061), edge)
			put(box(Vector3(0.004, 0.005, 0.126)), brass, c + Vector3(s * 0.061, 0.0015, 0), edge)
		slot_items.append(null)
		slot_shown.append("")
	# 싸움판 둘레의 홈
	var h := Fight.HALF * U
	for s in [-1.0, 1.0]:
		put(box(Vector3(h.x * 2.0 + 0.012, 0.0012, 0.004)), hole, Vector3(0, FLOOR + 0.0006, CZ + s * (h.y + 0.004)), edge)
		put(box(Vector3(0.004, 0.0012, h.y * 2.0 + 0.012)), hole, Vector3(s * (h.x + 0.004), FLOOR + 0.0006, CZ), edge)
	_fuse(edge)
	# 네 귀퉁이의 초와 촛농
	var k := 0
	for q in [Vector3(-0.53, 0, -0.60), Vector3(0.53, 0, -0.60), Vector3(-0.53, 0, 0.35), Vector3(0.53, 0, 0.35)]:
		k += 1
		corner.append(_candle(Vector3(q.x, FLOOR, q.z), Color(1, 0.66, 0.32), 0.052 - 0.006 * k, true, k))
	# 가호의 초 셋: 고를 때마다 하나씩 켜진다
	for i in RunState.BOON_MAX:
		boon_nodes.append(_candle(Vector3(-0.3 + 0.1 * i, FLOOR, BOON_Z), Color.WHITE, 0.045, true, i + 3))
		_snuff(boon_nodes[i])
	# 조각 병: 오른쪽 앞 컵 구멍에
	var glass := mat(Color(0.6, 0.8, 0.85, 0.13), 0.05)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	put(cyl(0.045, 0.05, 0.15, 20), glass, Vector3(0.667, 1.178, 0.87))
	put(cyl(0.05, 0.05, 0.012, 20), mat(Color(0.2, 0.1, 0.05)), Vector3(0.667, 1.258, 0.87))
	var sm2 := mat(Color(0.3, 0.6, 0.75), 0.3, 0.0, 0.5)
	var pr := PrismMesh.new()
	pr.size = Vector3(0.014, 0.022, 0.009)
	for i in 40:
		var a := i * 2.4
		var r := 0.034 * sqrt(fmod(i * 0.37, 1.0))
		var s := put(pr, sm2, Vector3(0.667 + cos(a) * r, 1.112 + 0.0032 * i, 0.87 + sin(a) * r))
		s.rotation = Vector3(i * 1.3, i * 2.1, i * 0.7)
		s.visible = false
		shard_nodes.append(s)
	var items: Node3D = load("res://models/items.glb").instantiate()
	items.visible = false
	add_child(items)
	for n in items.get_children():
		item_src[str(n.name)] = n
	for f in ResourceLoader.list_directory("res://models/items"):     # 새 장비: 파일 하나에 하나. 무늬까지 들어 있어 낄 때 읽는다
		if f.ends_with(".glb"):
			item_src[f.get_basename()] = "res://models/items/" + f


func slot_pos(i: int) -> Vector3:
	return Vector3(-0.4725 + 0.135 * i, FLOOR + 0.0008, SLOT_Z)


func _candle(p: Vector3, c: Color, h: float, light: bool, sd := 1) -> Dictionary:
	var root := Node3D.new()
	root.position = p
	add_child(root)
	var wax := mat(Color(0.78, 0.7, 0.55), 0.5)
	wax.emission_enabled = true
	wax.emission = c * 0.5
	wax.emission_energy_multiplier = 0.08
	put(cyl(0.014, 0.016, h, 14), wax, Vector3(0, h / 2, 0), root)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 14
	ball.rings = 7
	for i in 7:                                # 흘러내린 촛농: 병사에게는 바위만 하다
		var a := i * 2.1 + sd
		var d := 0.014 + 0.017 * fmod(i * 0.61 + sd * 0.3, 1.0)
		var b := put(ball, wax, Vector3(cos(a) * d, 0.0, sin(a) * d), root)
		b.scale = Vector3(0.022, 0.008 + 0.006 * (i % 3), 0.018)
	_fuse(root)
	var fm := mat(Color(1, 0.75, 0.4).lerp(c, 0.5), 1.0, 0.0, 4.0)
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var f := put(ball, fm, Vector3(0, h + 0.012, 0), root)
	f.scale = Vector3(0.008, 0.024, 0.008)
	var o: OmniLight3D = null
	if light:
		o = OmniLight3D.new()
		o.position = Vector3(0, h + 0.035, 0)
		o.light_color = c
		o.light_energy = 0.55
		o.omni_range = 0.75
		root.add_child(o)
	return {"root": root, "wax": wax, "flame": f, "h": h, "light": o, "e": 0.55, "s": sd * 1.7}


func light_figures(k: float) -> void:
	for q in figure_lights:
		q[0].light_energy = q[1] * k


func chair_out(out: bool) -> void:
	chair.position = CHAIR_OUT if out else CHAIR_IN
	chair.rotation.y = CHAIR_OUT_ROT if out else 0.0


# ---------------------------------------------------------------- 탁자 위의 상태 (RunState 를 읽어 보여 준다)
func show_run(rs: RunState) -> void:
	for i in 8:
		var id: String = rs.equip[i]
		if slot_shown[i] == id:
			continue
		slot_shown[i] = id
		if slot_items[i]:
			slot_items[i].queue_free()
			slot_items[i] = null
		if id != "":
			var n := item_node(id)
			n.scale = Vector3.ONE * 0.075
			n.rotation = Vector3(-0.2, 0.35, 0)
			n.position = slot_pos(i) + Vector3(0, 0.028 if n is Sprite3D else _rest(id, n), 0)
			add_child(n)
			slot_items[i] = n
	for i in shard_nodes.size():
		shard_nodes[i].visible = i < rs.shards
	if boon_shown != rs.boons:
		var had := boon_shown
		boon_shown = rs.boons.duplicate()
		for i in boon_nodes.size():
			if i < rs.boons.size():
				_light_boon(boon_nodes[i], DB.boons[rs.boons[i]].color, i >= had.size())
			else:
				_snuff(boon_nodes[i])


# 가호의 초: 고르기 전에는 꺼져 있고, 고르면 그 가호와 같은 색으로 켜진다
func _light_boon(b: Dictionary, c: Color, fresh: bool) -> void:
	var hot := Color.from_hsv(c.h, minf(c.s * 1.25, 1.0), 1.0)      # 색조는 그대로 두고 불처럼 밝게
	b["flame"].visible = true
	b["flame"].material_override.albedo_color = hot
	b["flame"].material_override.emission = hot
	b["flame"].material_override.emission_energy_multiplier = 0.9          # 더 밝으면 하얗게 날아가 색을 알아볼 수 없다
	b["big"] = 1.7
	b["light"].visible = true
	b["light"].light_color = hot
	b["wax"].emission = hot
	b["wax"].emission_energy_multiplier = 0.3
	if fresh:
		b["e"] = 3.0                           # 켜지는 순간 크게 타오른다


func _snuff(b: Dictionary) -> void:
	b["flame"].visible = false
	b["light"].visible = false
	b["wax"].emission_energy_multiplier = 0.0


func item_node(id: String) -> Node3D:
	if not item_src.has(id):                   # 모형을 아직 받지 못한 장비: 그림을 세워 둔다 (모형은 깃허브로 오지 않는다)
		var sp := Sprite3D.new()
		sp.texture = load("res://images/items/%s.png" % id)
		sp.pixel_size = 1.2 / sp.texture.get_width()
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		return sp
	if item_src[id] is String:
		item_src[id] = load(item_src[id])
	var n: Node3D = item_src[id].instantiate() if item_src[id] is PackedScene else item_src[id].duplicate()
	for m in ([n] if n is MeshInstance3D else []) + n.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			m.set_surface_override_material(i, Figure.tuned(m.mesh.surface_get_material(i)))
	n.position = Vector3.ZERO
	n.visible = true
	return n


var item_low := {}                             # 장비 이름 -> 칸 바닥에 딱 닿는 높이


# 가장 낮은 점이 칸 바닥에 닿게 올릴 높이: 파묻히거나 떠 있지 않게
func _rest(id: String, n: Node3D) -> float:
	if not item_low.has(id):
		var low := 0.0
		for m in ([n] if n is MeshInstance3D else []) + n.find_children("*", "MeshInstance3D", true, false):
			var b: Basis = n.basis if m == n else n.basis * m.basis
			for v in m.mesh.get_faces():
				low = minf(low, (b * v).y)
		item_low[id] = -low + 0.001
	return item_low[id]


func boon_flare(id: String) -> void:           # 가호가 발동한 초가 크게 탄다
	var i := boon_shown.find(id)
	if i >= 0 and i < boon_nodes.size():
		boon_nodes[i]["e"] = 2.5


var door_tw: Tween


func shut_door() -> void:
	if door_tw:
		door_tw.kill()
	door.rotation.y = 0.0


func open_door(sec := 1.8) -> void:
	if door_tw:
		door_tw.kill()
	door_tw = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	door_tw.tween_property(door, "rotation:y", PI / 2, sec)


# 문이 점점 빨라지며 세게 닫히고, 문틀에 부딪혀 살짝 튕긴다
func slam_door(sec := 0.22) -> void:
	if door_tw:
		door_tw.kill()
	door_tw = create_tween()
	door_tw.tween_property(door, "rotation:y", 0.0, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	door_tw.tween_property(door, "rotation:y", 0.035, 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	door_tw.tween_property(door, "rotation:y", 0.0, 0.12).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func feel(kind: String, step: int) -> void:
	mind.emo_kind = kind
	mind.emo_step = step


# 방의 불을 꺼뜨리고, 남은 빛 하나가 밑에서 악마의 얼굴만 비춘다. 0 이면 원래대로
func set_dread(x: float, eye := Vector3(0, 1.45, 0.3)) -> void:
	dread = x
	for q in room_lights:
		q[0].light_energy = q[1] * (1.0 - 0.95 * x)
	env.ambient_light_energy = lerpf(0.2, 0.05, x)
	var k := devil.key
	k.position = Vector3(-0.5, 1.95, -0.35).lerp(eye + Vector3(0.10, -0.24, -0.10), x)
	k.light_color = Color(1, 0.84, 0.7).lerp(Color(0.80, 0.88, 0.95), x)
	k.light_energy = lerpf(0.55, 0.8, x)
	for m in glass:
		m.emission_energy_multiplier = lerpf(2.6, 0.02, x)


func _process(delta: float) -> void:
	t += delta
	mind.devil_talk_t = maxf(0.0, mind.devil_talk_t - delta)
	_hide_other_room()
	if devil_alive and devil.visible:
		devil.update(minf(delta, 0.05), devil_look)
	var dip := 1.0
	if fmod(t, 13.0) > 12.5:
		dip = 0.6 + 0.35 * absf(sin(t * 21.0) * sin(t * 13.0))
	lamp.light_energy = 3.0 * dip * (0.98 + 0.02 * sin(t * 7.0))
	if arena_act > 0:
		arena_t += delta
		lamp.light_energy *= 0.55
		var a: Dictionary = ARENAS[arena_act]
		back_light.light_energy = a["back_e"] * (0.8 + 0.2 * sin(arena_t * 1.7) * sin(arena_t * 0.6))
		board_mat.set_shader_parameter("sigil", 1.0 if arena_act == 3 else 0.0)
	lamp.light_energy *= 1.0 - 0.97 * dread
	for c in corner + boon_nodes:
		var fl: float = 0.85 + 0.12 * sin(t * 13.0 + c["s"]) + 0.07 * sin(t * 29.0 + c["s"] * 2.0)
		var big: float = c.get("big", 1.0)
		big *= 1.0 - 0.999 * dread
		c["flame"].scale = Vector3(0.008, 0.024 * fl * (1.0 + 0.5 * (c["e"] - 0.55)), 0.008) * big
		c["flame"].position.y = c["h"] + 0.012 * big
		c["e"] = move_toward(c["e"], 0.55, delta * 2.0)
		if c["light"]:
			c["light"].light_energy = c["e"] * fl * (1.0 - dread)


# ================================================================ 보스전 무대
# 투구에 들어갈 때(암전 중) 바꾸고, 투구에서 나올 때 되돌린다. 판정에는 아무 영향이 없다
func boss_arena(act: int) -> void:
	normal_arena()
	if not ARENAS.has(act):
		return
	var a: Dictionary = ARENAS[act]
	env_base = {"fog": env.fog_light_color, "fog_d": env.fog_density, "amb": env.ambient_light_color, "amb_e": env.ambient_light_energy, "sat": env.adjustment_saturation}
	env.fog_light_color = a["fog"]
	env.fog_density = a["fog_d"]
	env.ambient_light_color = a["amb"]
	env.ambient_light_energy = a["amb_e"]
	env.adjustment_saturation = a["sat"]
	for q in room_lights:
		if q[0] != back_light:
			q[0].light_energy = q[1] * a["room"]
	back_light.light_color = a["back"]
	for c in corner:
		c["light"].light_color = a["candle"]
		c["flame"].material_override.albedo_color = Color(1, 1, 1).lerp(a["candle"], 0.7)
		c["flame"].material_override.emission = Color(1, 1, 1).lerp(a["candle"], 0.7)
	board_mat.set_shader_parameter("tint", a["tint"])
	board_mat.set_shader_parameter("tint_a", a["tint_a"])
	arena = Node3D.new()
	add_child(arena)
	match act:
		1: _arena_nails()
		2: _arena_threads()
		3: _arena_seals()
	_fuse(arena)
	arena_act = act
	arena_t = 0.0


func normal_arena() -> void:
	if arena_act == 0:
		return
	arena_act = 0
	if arena:
		arena.queue_free()
		arena = null
	env.fog_light_color = env_base["fog"]
	env.fog_density = env_base["fog_d"]
	env.ambient_light_color = env_base["amb"]
	env.ambient_light_energy = env_base["amb_e"]
	env.adjustment_saturation = env_base["sat"]
	for q in room_lights:
		q[0].light_energy = q[1]
	back_light.light_color = Color(0.85, 0.12, 0.07)
	for c in corner:
		c["light"].light_color = Color(1, 0.66, 0.32)
		c["flame"].material_override.albedo_color = Color(1, 0.75, 0.4).lerp(Color(1, 0.66, 0.32), 0.5)
		c["flame"].material_override.emission = Color(1, 0.75, 0.4).lerp(Color(1, 0.66, 0.32), 0.5)
	board_mat.set_shader_parameter("tint_a", 0.0)
	board_mat.set_shader_parameter("sigil", 0.0)


# 싸움판 둘레(판정 밖)를 따라 n 개의 자리. 안쪽 여백 m (탁자 m 단위)
func _rim(n: int, m := 0.03) -> Array:
	var h := Fight.HALF * U + Vector2(m, m)
	var out := []
	var per := 4.0 * (h.x + h.y)
	for i in n:
		var d := per * (float(i) + rng.randf_range(-0.3, 0.3)) / n
		var p: Vector2
		if d < 2.0 * h.x: p = Vector2(-h.x + d, -h.y)
		elif d < 2.0 * h.x + 2.0 * h.y: p = Vector2(h.x, -h.y + d - 2.0 * h.x)
		elif d < 4.0 * h.x + 2.0 * h.y: p = Vector2(h.x - (d - 2.0 * h.x - 2.0 * h.y), h.y)
		else: p = Vector2(-h.x, h.y - (d - 4.0 * h.x - 2.0 * h.y))
		out.append(Vector3(p.x, FLOOR, CZ + p.y))
	return out


# 1막 못 박는 자: 둘레에 박힌 녹슨 대못, 바닥의 핏자국, 매달린 사슬
func _arena_nails() -> void:
	var rust := mat(Color(0.23, 0.11, 0.06), 0.85, 0.55)
	var head := mat(Color(0.16, 0.09, 0.06), 0.7, 0.7)
	for p in _rim(34, 0.012):
		var hgt := rng.randf_range(0.025, 0.07)
		var n := Node3D.new()
		n.position = p
		n.rotation = Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, rng.randf_range(-0.35, 0.35))
		arena.add_child(n)
		put(cyl(0.0022, 0.0006, hgt, 6), rust, Vector3(0, hgt * 0.5, 0), n)
		put(cyl(0.0055, 0.0055, 0.0018, 10), head, Vector3(0, hgt, 0), n)
	var blood := mat(Color(0.09, 0.005, 0.003), 0.25, 0.0)
	for i in 9:
		var b := put(cyl(1, 1, 0.0004, 18), blood, Vector3(rng.randf_range(-0.42, 0.42), FLOOR + 0.0003, CZ + rng.randf_range(-0.34, 0.34)), arena)
		b.scale = Vector3(rng.randf_range(0.012, 0.045), 1, rng.randf_range(0.01, 0.03))
		b.rotation.y = rng.randf() * TAU
	var chain := mat(Color(0.12, 0.1, 0.09), 0.5, 0.8)
	var ring := TorusMesh.new()
	ring.rings = 16
	ring.ring_segments = 8
	for x in [-0.36, -0.12, 0.14, 0.38]:
		var top := 1.75 + rng.randf_range(0.0, 0.25)
		var ln := rng.randf_range(0.35, 0.55)
		for k in int(ln / 0.02):
			var l := put(ring, chain, Vector3(x, top - k * 0.02, CZ - 0.5), arena)
			l.scale = Vector3.ONE * 0.012
			l.rotation = Vector3(PI / 2, (k % 2) * PI / 2, 0)


# 2막 실을 꿰는 과부: 판 위를 덮은 거미줄 같은 실, 둘레의 바늘
func _arena_threads() -> void:
	var thread := mat(Color(0.75, 0.72, 0.7), 0.4, 0.0, 0.15)
	var red := mat(Color(0.5, 0.03, 0.03), 0.4, 0.0, 0.2)
	var pins := _rim(14, 0.02)
	var needle := mat(Color(0.7, 0.72, 0.78), 0.2, 0.9)
	var tops := []
	for p in pins:
		var hgt := rng.randf_range(0.12, 0.22)
		put(cyl(0.0012, 0.0012, hgt, 6), needle, p + Vector3(0, hgt * 0.5, 0), arena)
		tops.append(p + Vector3(0, hgt, 0))
	# 바늘 끝끼리, 그리고 한가운데 높은 곳으로 실을 건다 (병사 머리보다 훨씬 위)
	var hub := Vector3(0, FLOOR + 0.26, CZ)
	for i in tops.size():
		_strand(tops[i], hub, thread if i % 4 else red)
		_strand(tops[i], tops[(i + 1) % tops.size()], thread)
		_strand(tops[i], tops[(i + 5) % tops.size()], thread if i % 3 else red)
	for r in [0.35, 0.6]:                       # 둥글게 감긴 거미줄
		for i in tops.size():
			_strand(tops[i].lerp(hub, r), tops[(i + 1) % tops.size()].lerp(hub, r), thread)


func _strand(a: Vector3, b: Vector3, m: Material) -> void:
	var d := b - a
	var c := put(cyl(0.0005, 0.0005, d.length(), 4), m, (a + b) * 0.5, arena)
	c.look_at_from_position((a + b) * 0.5, b, Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.RIGHT)
	c.rotate_object_local(Vector3.RIGHT, PI / 2)


# 3막 계약의 주인: 판에 새겨진 붉은 계약 문양(셰이더), 둘레의 촛불과 봉인 밀랍
func _arena_seals() -> void:
	for p in _rim(12, 0.03):
		_candle_in_arena(p)
	var wax := mat(Color(0.35, 0.01, 0.02), 0.35, 0.0, 0.3)
	for p in _rim(8, 0.055):
		var w := put(cyl(0.012, 0.014, 0.004, 14), wax, p + Vector3(0, 0.002, 0), arena)
		w.rotation.y = rng.randf() * TAU


func _candle_in_arena(p: Vector3) -> void:
	var wax := mat(Color(0.12, 0.05, 0.05), 0.5)
	var hgt := rng.randf_range(0.03, 0.06)
	put(cyl(0.006, 0.007, hgt, 10), wax, p + Vector3(0, hgt * 0.5, 0), arena)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	var fm := mat(Color(1, 0.15, 0.1), 1.0, 0.0, 5.0)
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var f := put(ball, fm, p + Vector3(0, hgt + 0.007, 0), arena)
	f.scale = Vector3(0.005, 0.014, 0.005)
