extends Node2D
## G3 · 3-3 独立动作试装。到桥头按 D 抢行或 E 让行，R 重来。
## 世界 W = 2 × 原画 A。桥面从 x=280 到 620，桥前沿压在脚点以下两像素。
const WAIT_SECONDS := 8
const START := Vector2(250, 333)
const OPPOSITE := Vector2(650, 338)
const DISTANCE := 544.0
const YOUNG_SPEED := 102.0
const ELDER_SPEED := 84.0
@onready var young := $Art/Young
@onready var elder := $Art/Elder
@onready var lens: Camera2D = $Lens
var age := 0.0
var ticks := 0
var beat := "approach"
var choice := ""
var first := ""
var young_distance := 0.0
var elder_distance := 0.0
var entry_ticks := [-1, -1]
var second_start := -1

func _ready() -> void:
	lens.make_current()
	approach(0.0)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
	elif beat == "ready":
		if event.is_action_pressed("move_right"):
			choice = "rush"
			beat = "rush"
		elif event.is_action_pressed("interact"):
			choice = "yield"
			beat = "wait"

func approach(t: float) -> void:
	var k := smoothstep(0, 1, t)
	young.place(Vector2(174, 339).lerp(START, k), t < 1, age, 0.0, 0.0, 0.0)
	elder.place(Vector2(726, 341).lerp(OPPOSITE, k), t < 1, age, 0.0, 0.0, 0.0)
	lens.position = Vector2(768 + 132 * k, 538)
	lens.force_update_scroll()

func on_road(distance: float, waiting: Vector2, direction: float) -> Vector2:
	var x := waiting.x + direction * distance
	var y := lerpf(waiting.y, 340, smoothstep(0, 30, distance))
	y += 21 * smoothstep(370, 421, distance)
	return Vector2(x, y)

func spacing(distance: float) -> float:
	return smoothstep(0, 110, distance) * (1 - smoothstep(432, DISTANCE, distance))

func _physics_process(dt: float) -> void:
	age += dt
	if choice.is_empty():
		approach(minf(1, age / 1.55))
		if age >= 1.55:
			beat = "ready"
		return
	ticks += 1
	var wait_end := Engine.physics_ticks_per_second * WAIT_SECONDS
	var rush := choice == "rush"
	# 另一队的最后一名离开桥面后才可起步。让行还须满足完整八秒。
	if second_start < 0:
		if rush and young.position.x > 620 and not young.occupied():
			second_start = ticks
		elif not rush and ticks > wait_end and elder.position.x < 280 and not elder.occupied():
			second_start = ticks
	var walk_y := (rush or second_start >= 0) and young_distance < DISTANCE
	var walk_e := (not rush or second_start >= 0) and elder_distance < DISTANCE
	if walk_y:
		young_distance = minf(DISTANCE, young_distance + dt * YOUNG_SPEED)
	if walk_e:
		elder_distance = minf(DISTANCE, elder_distance + dt * ELDER_SPEED)
	var drift := 0.0
	var lift := 0.0
	if not rush:
		drift = minf(1.0, float(ticks) / wait_end) * (1 - smoothstep(0, 210, young_distance))
	else:
		lift = smoothstep(0, 190, young_distance) * (1 - smoothstep(0, 120, elder_distance))
	young.place(on_road(young_distance, START, 1), walk_y, age, spacing(young_distance), drift, 0)
	elder.place(on_road(elder_distance, OPPOSITE, -1), walk_e, age, spacing(elder_distance), 0, lift)
	young.z_index = 1 if rush else 0
	elder.z_index = 0 if rush else 1
	if rush:
		young.scatter(dt)
	if entry_ticks[0] < 0 and young.on_span(young.position.x):
		entry_ticks[0] = ticks
		if first.is_empty():
			first = "young"
	if entry_ticks[1] < 0 and elder.on_span(elder.position.x):
		entry_ticks[1] = ticks
		if first.is_empty():
			first = "elder"
	if second_start >= 0 and not walk_e and not walk_y:
		beat = "done"
	elif second_start >= 0:
		beat = "second"
	elif rush and young.stage >= 0:
		beat = "lost" if young.stage == 4 else "scatter"
	elif not rush and elder_distance == DISTANCE:
		beat = "hold"
