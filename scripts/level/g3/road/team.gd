extends Node2D
## 位置按美术像素 A。每个魂一直挂在原队，根据所跟的灯更新落点。
const SIX := [41, 75, 109, 143, 177, 211]
const FIVE := [42, 78, 114, 150, 186]
@export var identity := ""
@onready var souls := $Followers.get_children()
@onready var lamp: Sprite2D = $Lamp
var walk := false
var stride := 0.0
var lit := true
var torn := false
var tail_gap := 0.0
var target_lamp := ""

func grip(body: Sprite2D, key: String) -> Vector2:
	var p: Array = body.get_meta(key)[body.frame]
	return (Vector2(p[0], p[1]) + body.offset) * body.scale

func step(x: float, age: float, light: bool) -> void:
	var change := absf(x - position.x)
	walk = change > 0.001
	stride = stride + change if walk else 0.0
	position.x = x
	$Walk.visible = walk
	$Stand.visible = not walk
	var body: Sprite2D = $Walk if walk else $Stand
	body.frame = int(stride / (8.6 if identity == "keeper" else 13.3)) % body.hframes
	lit = light
	lamp.position = grip(body, "grips")
	lamp.frame = int(age / (0.28 if identity == "elder" else 0.205)) % 2 if lit else 2
	if identity == "elder":
		$Bell.position = grip(body, "bells")
		$Bell.frame = int(walk and body.frame in [1,2])
	$Halo.visible = lit
	$Pool.visible = lit
	$Halo.position = lamp.position + Vector2(0, 9 if identity == "keeper" else 13)
	$Halo.modulate.a = 0.93 + 0.06 * sin(age * 4.6)
	$Pool.position = Vector2(lamp.position.x, -1)

func follow(other: Node2D, age: float, pull: float, drift: float, swap: float) -> void:
	var elder := identity == "elder"
	var dir := 1.0 if elder else -1.0
	var gaps: Array = SIX if elder else FIVE
	target_lamp = other.identity if pull > 0.0 else identity
	for i in souls.size():
		var s: Sprite2D = souls[i]
		var home := Vector2(-dir * gaps[i], -5 - (i % 2) * 4)
		var dest := home
		if i == 0:
			# 先向两灯之间掠起。分开后仍跟错的首魂，落到另一列的第一位。
			var to_lamp: Vector2 = other.position - position + other.lamp.position
			var middle := Vector2(to_lamp.x - dir * 24, -12 if elder else -36)
			var foreign: Vector2 = other.position - position + Vector2(dir * (42 if elder else 41), -7)
			dest = home.lerp(middle.lerp(foreign, swap), pull)
			dest.y -= sin(PI * pull) * 62 + sin(PI * swap) * (56 if elder else 29)
			s.flip_h = swap > 0.35
		elif i < 3:
			dest += Vector2(dir * (31 if i == 1 else 18), -10) * pull
		if not elder:
			# 幼魂先落低，再同前一魂拉开。前四魂只轻微散开。
			dest += Vector2([0,3,5,10,84][i], [0,0,0,2,14][i]) * drift
		if i > 0 and swap > 0:
			dest = dest.lerp(home, swap)
		s.position = dest + Vector2(0, 1.55 * sin(age * 2.6 + 1.8 * i))
		s.frame = int((age + i * 0.17) / 0.345) % 2
	tail_gap = absf(souls[-1].position.x - souls[-2].position.x)
	torn = tail_gap > 72.0
