extends Node2D

@export var speed: float = 75.0

@export var steering_smooth: float = 0.06
@export var max_steer: float = 0.7
@export var group_pull: float = 0.75

@export var neighbor_radius: float = 80.0
@export var separation_strength: float = 2.6
@export var separation_cap: float = 0.45
@export var separation_exit_mult: float = 0.30

@export var wiggle_amplitude: float = 14.0
@export var wiggle_speed: float = 1.2
@export var wiggle_freq_min: float = 0.8
@export var wiggle_freq_max: float = 1.6

@export var pellet_attract_radius: float = 170.0
@export var eat_distance: float = 8.0

# exit behavior
@export var exit_start_ratio: float = 0.55
@export var min_time_before_exit: float = 2.5
@export var force_exit_time: float = 7.0          # ✅ NEW: always exit after this many seconds
@export var exit_slot_factor: float = 0.10

# movement guarantees
@export var current_bias: float = 0.22
@export var exit_bias_boost: float = 0.18         # ✅ NEW: extra right push while exiting
@export var min_cruise_speed: float = 26.0
@export var min_forward_x: float = 12.0
@export var exit_min_forward_x: float = 26.0      # ✅ NEW: stronger right drift while exiting
@export var stall_kick_speed: float = 28.0
@export var rotate_min_speed: float = 12.0
@export var rotation_smooth: float = 0.12

var pond: Node = null
var velocity: Vector2 = Vector2.ZERO

var school_target: Vector2 = Vector2.ZERO
var exit_target: Vector2 = Vector2.ZERO
var slot_offset: Vector2 = Vector2.ZERO
var exiting: bool = false

var speed_variation: float = 1.0
var t: float = 0.0
var phase: float = 0.0
var freq: float = 1.0
var amp: float = 10.0
var alive_time: float = 0.0
var facing_angle: float = 0.0

func _ready() -> void:
	var p = get("pond")
	if p != null:
		pond = p
	elif has_node("/root/Pond"):
		pond = get_tree().get_root().get_node("Pond")

	var st = get("school_target")
	if typeof(st) == TYPE_VECTOR2:
		school_target = st
	var et = get("exit_target")
	if typeof(et) == TYPE_VECTOR2:
		exit_target = et
	var so = get("slot_offset")
	if typeof(so) == TYPE_VECTOR2:
		slot_offset = so

	speed_variation = randf_range(0.9, 1.1)
	phase = randf() * TAU
	freq = randf_range(wiggle_freq_min, wiggle_freq_max)
	amp = randf_range(wiggle_amplitude * 0.7, wiggle_amplitude)

	velocity = Vector2(randf_range(0.5, 1.0), randf_range(-0.25, 0.25)).normalized() * speed * 0.55
	facing_angle = velocity.angle()

func _process(delta: float) -> void:
	if pond == null:
		return

	alive_time += delta
	t += delta

	var sz: Vector2 = pond.get_screen_size()

	# pellets
	var pellets: Array = pond.get_pellets()
	var pellet: Node2D = get_nearest_pellet_in_radius(pellets, pellet_attract_radius)
	if pellet != null:
		seek(pellet.position)
		_apply_motion(delta)
		if position.distance_to(pellet.position) < eat_distance:
			pellet.queue_free()
		return

	# ✅ exit latch: either progress-based OR time-based forced exit
	if not exiting:
		if (alive_time >= min_time_before_exit and position.x >= sz.x * exit_start_ratio) or alive_time >= force_exit_time:
			exiting = true

	# target
	var personal_target: Vector2
	if exiting and exit_target != Vector2.ZERO:
		personal_target = exit_target + slot_offset * exit_slot_factor
	else:
		personal_target = school_target + slot_offset

	# wiggle (reduced while exiting)
	var wiggle_scale := 0.35 if exiting else 1.0
	var wiggle := Vector2(
		sin(t * wiggle_speed * freq + phase),
		cos(t * wiggle_speed * (freq * 0.9) + phase * 1.7)
	) * (amp * wiggle_scale)
	personal_target += wiggle

	# steering
	var desired := Vector2.ZERO

	var to_target := personal_target - position
	if to_target.length() > 0.01:
		desired += to_target.normalized() * group_pull

	# ✅ stronger right current during exit so they actually finish
	var bias := current_bias + (exit_bias_boost if exiting else 0.0)
	desired += Vector2.RIGHT * bias

	# separation
	var sep := get_separation_vector()
	if sep.length() > 0.001:
		sep = sep.normalized() * minf(sep.length(), separation_cap)
		if exiting:
			sep *= separation_exit_mult
		desired += sep

	if desired.length() > max_steer:
		desired = desired.normalized() * max_steer

	if desired.length() > 0.01:
		var dir := desired.normalized()
		var target_vel := dir * speed * speed_variation
		velocity = velocity.lerp(target_vel, steering_smooth)

	# enforce rightward drift
	var min_fx := exit_min_forward_x if exiting else min_forward_x
	if velocity.x < min_fx:
		velocity.x = min_fx

	# enforce minimum overall speed, with a stable kick if nearly stopped
	var vlen := velocity.length()
	if vlen < min_cruise_speed:
		if vlen < 2.0:
			velocity = Vector2(min_fx, 0.0).normalized() * stall_kick_speed
		else:
			velocity = velocity.normalized() * min_cruise_speed

	_apply_motion(delta)

func get_separation_vector() -> Vector2:
	var parent := get_parent()
	if parent == null:
		return Vector2.ZERO

	var sep := Vector2.ZERO
	var r2: float = neighbor_radius * neighbor_radius

	for c in parent.get_children():
		if c == self:
			continue
		var nn := c as Node2D
		if nn == null:
			continue

		var diff: Vector2 = position - nn.position
		var d2: float = diff.length_squared()
		if d2 > 0.0001 and d2 < r2:
			var d: float = sqrt(d2)
			var strength: float = (neighbor_radius - d) / neighbor_radius
			sep += (diff / d) * (separation_strength * strength)

	if sep.length() > 1.2:
		sep = sep.normalized() * 1.2

	return sep

func _apply_motion(delta: float) -> void:
	position += velocity * delta

	var sz: Vector2 = pond.get_screen_size()
	position.y = clampf(position.y, 0.0, sz.y)

	if position.x > sz.x + 280.0:
		queue_free()
		return

	if velocity.length() > rotate_min_speed:
		var target_angle := velocity.angle()
		facing_angle = lerp_angle(facing_angle, target_angle, rotation_smooth)
		rotation = facing_angle + PI / 2.0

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

func seek(target_pos: Vector2) -> void:
	var dir := target_pos - position
	if dir.length() > 0.01:
		dir = dir.normalized()
		var target_vel: Vector2 = dir * speed * 1.15 * speed_variation
		velocity = velocity.lerp(target_vel, 0.18)
