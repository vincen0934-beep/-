extends Node
## 화면 전환 담당 (오토로드: Router)
## 사용법: Router.go("battle")

const SCENES := {
	"title": "res://scenes/title/title.tscn",
	"element_select": "res://scenes/title/element_select.tscn",
	"main": "res://scenes/main/main.tscn",
	"battle": "res://scenes/battle/battle.tscn",
	"catch": "res://scenes/catch/catch.tscn",
	"shop": "res://scenes/shop/shop.tscn",
	"upgrade": "res://scenes/upgrade/upgrade.tscn",
}


func go(scene_name: String) -> void:
	Engine.time_scale = 1.0
	if not SCENES.has(scene_name):
		push_error("알 수 없는 화면: " + scene_name)
		return
	GameData.save_game()
	get_tree().change_scene_to_file(SCENES[scene_name])
