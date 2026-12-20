class_name CatchBug
extends Node2D
## 곤충 잡기에서 잠깐 나타났다가 도망가는 곤충

signal escaped(bug: CatchBug)

var species_id: String = "beetle"
var rarity: int = 0
var life: float = 2.0
var caught: bool = false
var _velocity: Vector2

@onready var view: InsectView = $View


func setup(id: String) -> void:
	species_id = id
	rarity = int(InsectDB.get_species(id)["rarity"])
	view.species_id = id
	view.body_scale = 1.3
	life = [2.4, 1.6, 1.1][rarity]
	var speed: float = [50.0, 90.0, 140.0][rarity]
	_velocity = Vector2.RIGHT.rotated(randf() * TAU) * speed
	view.rotation = _velocity.angle()
	scale = Vector2(0.1, 0.1)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.2)


func _process(delta: float) -> void:
	if caught:
		return
	life -= delta
	position += _velocity * delta
	view.walk(delta, 1.5)
	if life <= 0.0:
		caught = true
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.25)
		tw.tween_callback(queue_free)
		escaped.emit(self)


func hit_test(p: Vector2) -> bool:
	return not caught and position.distance_to(p) < 40.0


func play_caught() -> void:
	caught = true
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector2(1.6, 1.6), 0.25)
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(queue_free)
