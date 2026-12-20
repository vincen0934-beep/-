extends Control
## 타이틀 화면: 게임 시작 → (속성을 안 골랐으면) 속성 선택 → 메인

const DEMO_INSECTS := ["beetle", "dragonfly", "diving_beetle", "stag", "ladybug", "water_strider", "butterfly"]

@onready var terrarium: Terrarium = %Terrarium
@onready var title_label: Label = %TitleLabel


func _ready() -> void:
	%StartButton.pressed.connect(_on_start)
	%NewGameButton.pressed.connect(%ConfirmNew.popup_centered)
	%ConfirmNew.confirmed.connect(_on_new_game)
	%QuitButton.pressed.connect(get_tree().quit)
	%NewGameButton.visible = GameData.has_started()
	%StartButton.text = "이어하기" if GameData.has_started() else "게임 시작"
	await get_tree().process_frame
	terrarium.spawn_list(DEMO_INSECTS)
	title_label.pivot_offset = title_label.size / 2.0
	var tw := create_tween().set_loops()
	tw.tween_property(title_label, "scale", Vector2(1.04, 1.04), 1.2).set_trans(Tween.TRANS_SINE)
	tw.tween_property(title_label, "scale", Vector2.ONE, 1.2).set_trans(Tween.TRANS_SINE)


func _on_start() -> void:
	if GameData.has_started():
		Router.go("main")
	else:
		Router.go("element_select")


func _on_new_game() -> void:
	GameData.reset_save()
	Router.go("element_select")
