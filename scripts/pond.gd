extends Node2D

# --- Scenes ---
const KOI_SCENE := preload("res://scenes/koi.tscn")
const SMALLFISH_SCENE := preload("res://scenes/smallfish.tscn")
const REDFISH_SCENE := preload("res://scenes/redfish.tscn")
const LILYPAD_SCENE := preload("res://scenes/lilypad.tscn")

# One pellet scene (press F)
const PELLET_SCENE := preload("res://scenes/pellet.tscn")

# --- Koi spawning ---
@export var num_koi: int = 6
@export var koi_spawn_interval: float = 5.0
@export var initial_spawn_stagger: float = 0.6

# --- Small fish school spawning ---
@export var school_spawn_interval: float = 8.0
@export var school_min_size: int = 6
@export var school_max_size: int = 12
@export var school_entry_margin: float = 60.0
@export var small_fish_scale: float = 0.8

# --- Big red fish spawning (rare) ---
@export var redfish_spawn_interval: float = 18.0
@export var redfish_initial_delay: float = 8.0

# --- Lily pads ---
@export var lily_spawn_interval: float = 6.0
@export var lily_spawn_jitter: float = 2.5
@export var max_lilypads: int = 8

# --- Nodes ---
@onready var background: Sprite2D = $background
@onready var lily_pad_container: Node2D = $lilypadCont
@onready var koi_container: Node2D = $koiCont
@onready var small_fish_container: Node2D = $smolfishCont
@onready var pellet_container: Node2D = $pelletCont

# --- Timers ---
var screen_size: Vector2
var koi_spawn_timer: float = 0.0
var school_spawn_timer: float = 0.0
var redfish_spawn_timer: float = 0.0
var lily_spawn_timer: float = 0.0
var next_lily_time: float = 0.0

func _ready() -> void:
	randomize()
	screen_size = get_viewport_rect().size

	background.position = screen_size / 2.0
	if background.texture:
		var tex_size: Vector2 = background.texture.get_size()
		background.scale = screen_size / tex_size

	spawn_initial_koi_staggered()
	redfish_spawn_timer = -redfish_initial_delay
	next_lily_time = lily_spawn_interval + randf_range(-lily_spawn_jitter, lily_spawn_jitter)

func _process(delta: float) -> void:
	# koi spawn
	koi_spawn_timer += delta
	if koi_spawn_timer >= koi_spawn_interval:
		koi_spawn_timer = 0.0
		spawn_single_koi()

	# small fish schools
	school_spawn_timer += delta
	if school_spawn_timer >= school_spawn_interval:
		school_spawn_timer = 0.0
		spawn_school()

	# red fish
	redfish_spawn_timer += delta
	if redfish_spawn_timer >= redfish_spawn_interval:
		redfish_spawn_timer = 0.0
		spawn_redfish()

	# lily pads
	lily_spawn_timer += delta
	if lily_spawn_timer >= next_lily_time:
		lily_spawn_timer = 0.0
		next_lily_time = lily_spawn_interval + randf_range(-lily_spawn_jitter, lily_spawn_jitter)
		if lily_pad_container.get_child_count() < max_lilypads:
			spawn_lilypad()

# -------------------------
# Input: press F to drop one pellet
# -------------------------
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F:
			var pos := get_viewport().get_mouse_position()
			spawn_pellet(pos)

func spawn_pellet(pos: Vector2) -> void:
	var pellet := PELLET_SCENE.instantiate()
	pellet.position = pos
	pellet_container.add_child(pellet)

# -------------------------
# Koi
# -------------------------
func spawn_initial_koi_staggered() -> void:
	_spawn_initial_koi_coroutine()

func _spawn_initial_koi_coroutine() -> void:
	for i in num_koi:
		spawn_single_koi()
		await get_tree().create_timer(initial_spawn_stagger).timeout

func spawn_single_koi() -> void:
	var koi := KOI_SCENE.instantiate()
	var start_x: float = -50.0 - randf() * 100.0
	var start_y: float = randf() * screen_size.y
	koi.position = Vector2(start_x, start_y)
	koi.set("pond", self)
	koi_container.add_child(koi)

# -------------------------
# Smallfish schools
# -------------------------
func spawn_school() -> void:
	var count: int = randi_range(school_min_size, school_max_size)

	var spawn_x: float = -school_entry_margin
	var center_y: float = randf() * screen_size.y

	# Target point inside pond, exit offscreen right
	var mid_target := Vector2(
		screen_size.x * randf_range(0.45, 0.65),
		screen_size.y * randf_range(0.20, 0.80)
	)
	var exit_target := Vector2(screen_size.x + 320.0, mid_target.y)

	# slot offsets arranged in a ring (so they don't spawn as a single clump)
	var ring_radius: float = 70.0
	var denom: float = float(count) if count > 0 else 1.0

	for i in count:
		var fish := SMALLFISH_SCENE.instantiate()

		# staggered line entry on the left
		var x := spawn_x - float(i) * 14.0 + randf_range(-6.0, 6.0)
		var y := clampf(center_y + randf_range(-90.0, 90.0), 0.0, screen_size.y)
		fish.position = Vector2(x, y)

		var ang: float = TAU * (float(i) / denom)
		var slot := Vector2(cos(ang), sin(ang)) * randf_range(ring_radius * 0.6, ring_radius)

		fish.set("pond", self)
		fish.set("school_target", mid_target)
		fish.set("exit_target", exit_target)
		fish.set("slot_offset", slot)
		fish.scale = Vector2.ONE * small_fish_scale

		small_fish_container.add_child(fish)

# -------------------------
# Red fish
# -------------------------
func spawn_redfish() -> void:
	var rf := REDFISH_SCENE.instantiate()
	var start_x: float = -140.0 - randf() * 120.0
	var start_y: float = randf() * screen_size.y
	rf.position = Vector2(start_x, start_y)
	rf.set("pond", self)
	koi_container.add_child(rf)

# -------------------------
# Lily pads
# -------------------------
func spawn_lilypad() -> void:
	var pad := LILYPAD_SCENE.instantiate()

	var start_x: float = screen_size.x + 120.0 + randf() * 120.0
	var start_y: float = randf() * screen_size.y

	pad.position = Vector2(start_x, start_y)
	pad.set("pond", self)
	pad.z_index = 50
	lily_pad_container.add_child(pad)

# -------------------------
# Helpers
# -------------------------
func get_screen_size() -> Vector2:
	return screen_size

func get_pellets() -> Array:
	return pellet_container.get_children()

func get_lily_pads() -> Array:
	return lily_pad_container.get_children()
