extends Node2D

@export var speed: float = 35.0
@export var eat_distance: float = 18.0
@export var pellet_attract_radius: float = 240.0

@export var wander_margin: float = 70.0
@export var wander_change_interval: float = 7.0
@export var forward_bias: float = 0.9

var pond: Node = null
var velocity: Vector2 = Vector2.ZERO
var wander_target: Vector2
var screen_size: Vector2
var change_wander_timer: float = 0.0
var exiting: bool = false

@onready var sprite: Sprite2D = $redSprite

func _ready() -> void:
	var p = get("pond")
	if p != null:
		pond = p
	elif has_node("/root/Pond"):
		pond = get_tree().get_root().get_node("Pond")

	screen_size = pond.get_screen_size() if pond != null and pond.has_method("get_screen_size") else get_viewport_rect().size
	pick_new_wander_target()

func _process(delta: float) -> void:
	if pond == null:
		return

	# Commit to exiting once near right side
	if not exiting and position.x > screen_size.x * 0.85:
		exiting = true

	if exiting:
		var exit_point := Vector2(screen_size.x + 320.0, position.y)
		move_to_target(exit_point, delta)
		face_direction()
		if position.x > screen_size.x + 160.0:
			queue_free()
		return

	# OLD SYSTEM: all pellets are the same, so just read pond.get_pellets()
	var pellets: Array = pond.get_pellets()
	var nearest: Node2D = get_nearest_pellet_in_radius(pellets, pellet_attract_radius)

	if nearest != null:
		move_to_target(nearest.position, delta)
		if position.distance_to(nearest.position) < eat_distance:
			nearest.queue_free()
		face_direction()
		return

	update_wander(delta)
	face_direction()

func get_nearest_pellet_in_radius(pellets: Array, radius: float) -> Node2D:
	var best: Node2D = null
	var best_d2: float = radius * radius
	for p in pellets:
		var pp := p as Node2D
		if pp == null:
			continue
		var d2 := position.distance_squared_to(pp.position)
		if d2 < best_d2:
			best_d2 = d2
			best = pp
	return best

func move_to_target(target: Vector2, delta: float) -> void:
	var dir: Vector2 = target - position
	if dir.length() > 0.001:
		dir = dir.normalized()
		var target_velocity: Vector2 = dir * speed
		velocity = velocity.lerp(target_velocity, 0.04) # puttery
		position += velocity * delta
		clamp_to_screen()

func update_wander(delta: float) -> void:
	change_wander_timer += delta
	move_to_target(wander_target, delta)

	if position.distance_to(wander_target) < wander_margin \
	or change_wander_timer > wander_change_interval:
		pick_new_wander_target()

func pick_new_wander_target() -> void:
	change_wander_timer = 0.0
	var margin: float = 220.0

	# always choose forward x so it doesn't decide to turn back
	var forward_x := randf_range(position.x, screen_size.x + margin)
	var random_x := randf() * screen_size.x
	var target_x := lerpf(random_x, forward_x, forward_bias)

	var target_y := clampf(position.y + randf_range(-140.0, 140.0), 0.0, screen_size.y)
	wander_target = Vector2(target_x, target_y)

func clamp_to_screen() -> void:
	position.y = clampf(position.y, 0.0, screen_size.y)

func face_direction() -> void:
	if velocity.length() > 0.1:
		rotation = velocity.angle() + PI / 2.0
