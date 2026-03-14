extends Node2D

@export var speed: float = 60.0
@export var eat_distance: float = 14.0

@export var wander_margin: float = 60.0
@export var wander_change_interval: float = 2.8

@export var current_bias: float = 0.55
@export var exit_start_ratio: float = 0.86

@export var pellet_attract_radius: float = 220.0
@export var steering_smooth: float = 0.10

# overlap fixes
@export var separation_radius: float = 46.0
@export var separation_strength: float = 0.75
@export var separation_cap: float = 1.0

var pond: Node = null
var velocity: Vector2 = Vector2.ZERO
var screen_size: Vector2

var wander_target: Vector2 = Vector2.ZERO
var change_wander_timer: float = 0.0
var exiting: bool = false

@onready var sprite: Sprite2D = $koiSprite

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

	if not exiting and position.x >= screen_size.x * exit_start_ratio:
		exiting = true

	if exiting:
		var exit_point := Vector2(screen_size.x + 260.0, position.y)
		move_to_target(exit_point, delta)
		face_direction()
		if position.x > screen_size.x + 160.0:
			queue_free()
		return

	var pellets: Array = pond.get_pellets()
	var nearest: Node2D = get_nearest_pellet_in_radius(pellets, pellet_attract_radius)

	if nearest != null:
		move_to_target(nearest.position, delta)
		if position.distance_to(nearest.position) < eat_distance:
			nearest.queue_free()
	else:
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

		# gentle rightward drift so they still progress
		var biased := (dir + Vector2.RIGHT * current_bias).normalized()

		# separation to avoid overlaps (soft, capped)
		var sep := get_separation_vector()
		if sep.length() > 0.001:
			sep = sep.normalized() * minf(sep.length(), separation_cap)
			biased = (biased + sep * separation_strength).normalized()

		var target_velocity: Vector2 = biased * speed
		velocity = velocity.lerp(target_velocity, steering_smooth)
		position += velocity * delta

		clamp_y_only()

func get_separation_vector() -> Vector2:
	var parent := get_parent()
	if parent == null:
		return Vector2.ZERO

	var sep := Vector2.ZERO
	var r2 := separation_radius * separation_radius

	for c in parent.get_children():
		if c == self:
			continue
		var nn := c as Node2D
		if nn == null:
			continue
		# Only avoid other koi (and not pads/pellets)
		if nn.get_script() != get_script():
			continue

		var diff := position - nn.position
		var d2 := diff.length_squared()
		if d2 > 0.0001 and d2 < r2:
			var d := sqrt(d2)
			var strength := (separation_radius - d) / separation_radius
			sep += (diff / d) * strength

	return sep

func update_wander(delta: float) -> void:
	change_wander_timer += delta
	move_to_target(wander_target, delta)

	if position.distance_to(wander_target) < wander_margin \
	or change_wander_timer > wander_change_interval:
		pick_new_wander_target()

func pick_new_wander_target() -> void:
	change_wander_timer = 0.0
	var min_x := maxf(position.x + 60.0, 0.0)
	var max_x := minf(position.x + 320.0, screen_size.x * 0.95)

	wander_target = Vector2(
		randf_range(min_x, max_x),
		randf() * screen_size.y
	)

func clamp_y_only() -> void:
	position.y = clampf(position.y, 0.0, screen_size.y)

func face_direction() -> void:
	if velocity.length() > 0.1:
		rotation = velocity.angle() + PI / 2.0
