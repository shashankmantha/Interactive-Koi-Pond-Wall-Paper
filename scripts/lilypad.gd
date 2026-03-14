extends Node2D

@export var float_speed: float = 10.0          # pixels/sec
@export var drift_y_amplitude: float = 6.0      # bobbing amount
@export var drift_y_speed: float = 0.8         # bobbing speed
@export var despawn_margin: float = 120.0

var pond: Node = null
var screen_size: Vector2
var t: float = 0.0
var base_y: float = 0.0

@onready var sprite: Sprite2D = $padSprite

func _ready() -> void:
	# Prefer pond passed via set("pond", self)
	var p = get("pond")
	if p != null:
		pond = p
	elif has_node("/root/Pond"):
		pond = get_tree().get_root().get_node("Pond")

	screen_size = pond.get_screen_size() if pond != null and pond.has_method("get_screen_size") else get_viewport_rect().size

	t = randf() * TAU
	base_y = position.y

	# ensure pads render above fish
	sprite.z_index = 50

func _process(delta: float) -> void:
	t += delta

	# float LEFT
	position.x -= float_speed * delta

	# gentle bob
	position.y = base_y + sin(t * drift_y_speed) * drift_y_amplitude

	# despawn once off left edge
	if position.x < -despawn_margin:
		queue_free()
