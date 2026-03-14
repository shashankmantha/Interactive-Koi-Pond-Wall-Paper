extends Node2D

@export var life_time: float = 6.0
@export var drift_strength: float = 18.0
@export var drift_speed: float = 1.6
@export var shrink_time: float = 1.5

var t: float = 0.0
var age: float = 0.0
var start_scale: Vector2

func _ready() -> void:
	start_scale = scale
	t = randf() * TAU

func _process(delta: float) -> void:
	age += delta
	t += delta

	# gentle drift
	position.x += sin(t * drift_speed) * drift_strength * delta
	position.y += cos(t * drift_speed * 0.9) * (drift_strength * 0.35) * delta

	# shrink near end
	var time_left := life_time - age
	if time_left <= shrink_time:
		var k := clampf(time_left / shrink_time, 0.0, 1.0)
		scale = start_scale * k

	if age >= life_time:
		queue_free()
