extends Node
## 효과음 / 배경음 재생. 소리는 모두 sounds/ 에 있고 tools/make_audio.py 가 만든다.
## 같은 이름의 .ogg / .wav / .mp3 로 바꿔 넣으면 그 소리가 나온다.

# 이름: 기본 크기(dB). 이름_2, 이름_3 ... 파일이 있으면 번갈아 쓴다
const SOUNDS := {
	"lock": -5.0, "shake": -3.0, "step": -11.0, "fall": -5.0, "splash": -6.0, "magic": -5.0, "slam": 0.0, "claw": -10.0, "creak": -15.0,
	"ui": -9.0, "bell": -5.0, "blood": -5.0, "candle": -4.0, "heart": 0.0,
	"win": -5.0, "lose": 0.0, "gong": 0.0,
	"laugh": 0.0, "chuckle": -5.0, "growl": -3.0, "breath": -7.0,
	"swing": -14.0, "slash": -7.0, "clang": -7.0, "parry": -3.0, "tick_step": -20.0, "flesh": -7.0, "roll": -10.0, "holy": -3.0, "toll": -2.0, "boom": -3.0,
	"spike": -6.0, "shoot": -8.0, "thread": -8.0, "snip": -5.0, "shard": -10.0, "equip": -8.0, "mend": -9.0, "visor": -3.0, "door": -4.0, "chair": -5.0,
	"tumble": -6.0, "crawl": -7.0, "dust": -9.0, "call": -5.0,
	"shriek": 0.0, "crunch": -2.0, "gulp": -1.0,
	"glint": -4.0, "glint_red": -3.0,
	"bgm_title": -6.0, "bgm_normal": -5.0, "bgm_boss": -8.0, "bgm_gameover": -6.0,
}
# 계속 깔리는 소리와 가장 클 때의 크기(dB)
const AMBIENT := {"amb_room": -3.0, "amb_candle": 2.0, "amb_drone": -6.0, "amb_breath": -7.0, "amb_tick": -7.0}

var streams := {}
var variants := {}                         # 이름 -> 같은 소리의 여러 벌
var last_pick := {}
var players: Array = []
var bgm: AudioStreamPlayer
var bgm_name := ""
var bgm_tw: Tween
var voice: AudioStreamPlayer               # 괴물 목소리 (한 번에 하나만)
var amb := {}                              # 계속 깔리는 소리: 이름 -> {p, want, now}
var muted := false
var last_at := {}                          # 같은 소리가 한꺼번에 몰리지 않게 마지막으로 낸 때


func _ready() -> void:
	for b in ["SFX", "Music"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	for i in 20:
		players.append(_player())
	bgm = _player()
	bgm.bus = "Music"
	voice = _player()
	for k in SOUNDS:
		variants[k] = []
		for i in range(1, 6):
			var n: String = k if i == 1 else "%s_%d" % [k, i]
			var s := _file(n)
			if s == null:
				break
			streams[n] = s
			variants[k].append(n)
	for k in AMBIENT:
		var s := _file(k)
		if s:
			var p := _player()
			p.stream = s
			amb[k] = {"p": p, "want": 0.0, "now": 0.0}


func _player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	add_child(p)
	p.bus = "SFX"
	return p


func _file(n: String) -> AudioStream:
	for ext in [".ogg", ".wav", ".mp3"]:
		var path: String = "res://sounds/" + n + ext
		if ResourceLoader.exists(path):
			var s = load(path)
			if s is AudioStream:
				if n.begins_with("bgm_") or n.begins_with("amb_"):
					if "loop" in s:
						s.loop = true
					elif s is AudioStreamWAV:
						s.loop_mode = AudioStreamWAV.LOOP_FORWARD
						s.loop_end = int(s.get_length() * s.mix_rate)
				return s
	return null


# 같은 소리가 연달아 나오지 않게 고른다. 없으면 ""
func _pick(n: String) -> String:
	var v: Array = variants.get(n, [])
	if v.is_empty():
		return ""
	var i := randi() % v.size()
	if v[i] == last_pick.get(n, ""):
		i = (i + 1) % v.size()
	last_pick[n] = v[i]
	return v[i]


func play(n: String, vol_db := 0.0, pitch := 1.0) -> void:
	var now := Time.get_ticks_msec()
	if muted or now - int(last_at.get(n, -999)) < 45:
		return
	var k := _pick(n)
	if k == "":
		return
	last_at[n] = now
	var p: AudioStreamPlayer = players[0]
	for q in players:
		if not q.playing:
			p = q
			break
	p.stream = streams[k]
	p.volume_db = SOUNDS[n] + vol_db
	p.pitch_scale = pitch
	p.play()


func play_later(n: String, delay: float, vol_db := 0.0, pitch := 1.0) -> void:
	get_tree().create_timer(delay).timeout.connect(play.bind(n, vol_db, pitch))


# 괴물 목소리: 이미 소리 내는 중이면 넘어가고, force 면 끊고 바로 낸다
func say(n: String, vol_db := 0.0, pitch := 1.0, force := false) -> void:
	if muted or (voice.playing and not force):
		return
	var k := _pick(n)
	if k == "":
		return
	voice.stream = streams[k]
	voice.volume_db = SOUNDS[n] + vol_db
	voice.pitch_scale = pitch
	voice.play()


# ---------------------------------------------------------------- 계속 깔리는 소리
# 0 = 끔, 1 = 가장 크게. 실제 크기는 서서히 따라간다
func ambient(k: String, amount: float) -> void:
	if amb.has(k):
		amb[k]["want"] = clampf(amount, 0.0, 1.0)


func _process(delta: float) -> void:
	for k in amb:
		var a: Dictionary = amb[k]
		var p: AudioStreamPlayer = a["p"]
		a["now"] = move_toward(a["now"], 0.0 if muted else a["want"], delta * (3.0 if muted else 0.7))
		if a["now"] > 0.001:
			p.volume_db = AMBIENT[k] + linear_to_db(a["now"])
			if not p.playing:
				p.play()
		elif p.playing:
			p.stop()


# ---------------------------------------------------------------- 배경음
# 뚝 끊지 않고 줄였다가 다음 곡으로 넘어간다
func play_bgm(n: String, fade := 0.9) -> void:
	if bgm_name == n:
		return
	bgm_name = n
	if bgm_tw:
		bgm_tw.kill()
	bgm_tw = create_tween()
	if bgm.playing:
		bgm_tw.tween_property(bgm, "volume_db", -50.0, fade)
	bgm_tw.tween_callback(_swap_bgm)


func _swap_bgm() -> void:
	bgm.stop()
	if not streams.has(bgm_name):
		return
	bgm.stream = streams[bgm_name]
	bgm.volume_db = SOUNDS[bgm_name]
	if not muted:
		bgm.play()


func set_muted(m: bool) -> void:
	muted = m
	if m:
		for p in players + [bgm, voice]:
			p.stop()
	elif bgm_name != "":
		bgm.play()
