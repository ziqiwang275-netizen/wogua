extends Node2D
## 一盏灯、一列魂。推进只看当前停点和队列发出的放行信号。
const DOOR := 1376.0
const MIDDLE := 1155.0
const BACK := 937.0
const CLEAR := 1461.0
const STEPS := [37, 65, 93, 122, 150, 178]
const SHORT := [39, 70, 99, 128, 159]
@export var identity := ""
@onready var souls := $Followers.get_children()
@onready var tail: Sprite2D = $Followers/Tail
@onready var lamp: Sprite2D = $Lamp
var phase := "approach"
var rank := -1
var stopped := 0.0
var walk := false
var stride := 0.0
var drift := 0.0
var entering := false
var cleared := false
var docked := false
var behind := 0
var hand := Vector2.ZERO
var waiting_ticks := 0
var released := 0.0
var initial_drift := 0.0

func rear() -> float:
	return position.x + tail.position.x

func anchor(body: Sprite2D, key: String) -> Vector2:
	var pt: Array = body.get_meta(key)[body.frame]
	var p := Vector2(pt[0], pt[1])
	if body.flip_h:
		p.x = 88 - p.x
	return (p + body.offset) * body.scale

func draw_team(age: float) -> void:
	var body: Sprite2D = $Walk if walk else $Stand
	$Stand.visible = not walk
	$Walk.visible = walk
	body.frame = int(stride / (8.6 if identity == "keeper" else 13.3)) % body.hframes if walk else 0
	hand = anchor(body, "grips")
	lamp.position = hand
	lamp.frame = int(age / (0.28 if identity == "elder" else 0.205)) % 2
	if identity == "elder":
		$Bell.position = anchor(body, "bells")
		$Bell.frame = int(walk and body.frame in [1, 2])
	$Halo.position = hand + Vector2(0, 9 if identity == "keeper" else 13)
	$Halo.modulate.a = 0.93 + 0.06 * sin(age * 4.6)
	$Pool.position = Vector2(hand.x, -1)
	behind = 0
	for i in souls.size():
		var s: Sprite2D = souls[i]
		var distance: float = SHORT[i] if souls.size() == 5 else STEPS[i]
		var level := -4.0 - (i % 2) * 4.0
		if s != tail:
			level += 1.7 * sin(age * 2.5 + 1.8 * i)
		# 76 个样板像素等于 60.8 A。前排魂只略过握灯手，留出相邻队伍间隔。
		s.position = Vector2(-distance + drift * (0.72 + 0.28 * i / (souls.size() - 1.0)), level - drift * (0.55 + 0.12 * (i%2) + (0.66 if i < 2 else 0.0)))
		s.frame = int((age + i * 0.17) / 0.345) % 2
		if position.x + s.position.x >= CLEAR:
			behind += 1
		s.visible = position.x + s.position.x < CLEAR
	if entering and rear() >= CLEAR:
		phase = "clear"
		cleared = true
		hide()

func advance(dt: float, age: float, lead_clear: float, front_moved: bool) -> void:
	if cleared:
		return
	var target := DOOR
	var speed := 84.0
	if phase == "approach":
		target = DOOR if rank == 0 else (MIDDLE if rank == 1 else BACK)
		speed = 76 if rank == 0 else (70 if rank == 1 else 65.75)
	elif phase == "hold_back":
		target = BACK
		if waiting_ticks >= 8 * Engine.physics_ticks_per_second and front_moved:
			phase = "advance"
			target = MIDDLE
	elif phase == "advance":
		target = MIDDLE
		speed = 85
	elif phase == "hold_mid":
		target = MIDDLE
		if lead_clear >= 0.4 and stopped >= 0.75:
			phase = "next"
			target = DOOR
	elif phase == "door" and stopped >= (1.5 if rank == 0 else 0.95):
		phase = "enter"
		entering = true
	if entering:
		target = CLEAR + 200
	var old := position.x
	position.x = move_toward(position.x, target, speed * dt)
	walk = position.x > old
	if walk:
		stride += position.x - old
		stopped = 0.0
		released += position.x - old
		drift = initial_drift * (1 - smoothstep(0, 140, released))
	else:
		stride = 0
		stopped += dt
	if position.x == target and not walk:
		if target == DOOR:
			phase = "door"
			docked = true
		elif target == BACK or target == MIDDLE:
			phase = "hold_back" if target == BACK else "hold_mid"
			if target == BACK:
				waiting_ticks += 1
			if stopped <= dt:
				released = 0.0
			drift = minf(60.8, stopped * 7.6)
			initial_drift = drift
	draw_team(age)
