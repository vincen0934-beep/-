class_name DB
extends RefCounted
## data/ 의 정의를 한 번만 읽어 둔다.

static var items := {}
static var enemies := {}
static var boons := {}
static var encounters := {}


static func boot() -> void:
	if not items.is_empty():
		return
	_read("items", items)
	_read("enemies", enemies)
	_read("boons", boons)
	_read("encounters", encounters)


static func _read(dir: String, to: Dictionary) -> void:
	var names := []
	for f in ResourceLoader.list_directory("res://data/" + dir):
		if f.ends_with(".tres"):
			names.append(f)
	names.sort()
	for f in names:
		var r = load("res://data/%s/%s" % [dir, f])
		to[r.id] = r


static func item(id: String) -> ItemDef:
	return items[id]


static func enemy(id: String) -> EnemyDef:
	return enemies[id]