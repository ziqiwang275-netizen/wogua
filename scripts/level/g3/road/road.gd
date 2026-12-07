extends Node2D
## 官道的两路同机位试装。1 保持双灯，2 年轻人熄灯，R 复位。
const CLOSE_PX := 200.0
const INTRO := 4.0
const HOLD := 3.0
const DARK := 3.0
@onready var lens: Camera2D = $Lens
@onready var elder := $Art/Elder
@onready var young := $Art/Young
@onready var keeper := $Art/Keeper
var route := ""
var tick := 0
var age := 0.0
var mixed_at := -1
var out_at := -1
var gap := 0.0
var pull := 0.0
var drift := 0.0
var swap := 0.0

func _ready() -> void:
	compose()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
	elif route.is_empty():
		if event.is_action_pressed("interact"):
			route = "blackout"
		elif event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_1:
				route = "crossed"
			elif event.keycode == KEY_2:
				route = "blackout"

func _physics_process(_dt: float) -> void:
	if route.is_empty() or age >= 14:
		return
	tick += 1
	age = tick / float(Engine.physics_ticks_per_second)
	compose()

func compose() -> void:
	var intro := age < INTRO
	$Art/Village.visible = intro
	keeper.visible = intro
	elder.visible = not intro
	young.visible = not intro
	var left := age * 84.0 if intro else 0.0
	lens.position = Vector2((left + 384) * 2, 620)
	lens.force_update_scroll()
	$Art/MoonRoad.position.x = left
	$Art.modulate = Color.WHITE.lerp(Color("1e2e43"), 1.0 - smoothstep(0, 0.32, absf(age - INTRO)))
	if intro:
		keeper.step(208 + age * 94, age, true)
		return
	var hz := Engine.physics_ticks_per_second
	var t := age - INTRO
	var walk_in := minf(t / 2.0, 1)
	if t >= HOLD and mixed_at >= 0 and route == "blackout" and out_at < 0:
		out_at = tick
	var off := out_at >= 0 and tick - out_at < roundi(DARK * hz)
	var pass_time := maxf(0, t - HOLD)
	var depart := maxf(0, pass_time - DARK)
	elder.step(227 + 95 * walk_in + minf(pass_time * 96, 295), age, true)
	var departure := depart if out_at >= 0 else pass_time
	young.step(542 - 94 * walk_in - minf(departure * 84, 261), age, not off)
	# 200 px 沿用 D 批 960×540 的两手挂点口径，和窗口缩放无关。
	gap = elder.lamp.global_position.distance_to(young.lamp.global_position) * lens.zoom.x / 2.0
	if mixed_at < 0 and gap < CLOSE_PX and young.lit and elder.lit:
		mixed_at = tick
	if mixed_at >= 0:
		pull = smoothstep(0, 1.42, (tick - mixed_at) / float(hz))
		if out_at >= 0:
			pull *= 1.0 - smoothstep(0, 1.1, pass_time)
			drift = smoothstep(0, 2.85, pass_time) * (1.0 - smoothstep(0.3, 2.45, depart))
		else:
			swap = smoothstep(0.1, 2.1, pass_time)
	elder.follow(young, age, pull, 0, swap)
	young.follow(elder, age, pull, drift, swap)
