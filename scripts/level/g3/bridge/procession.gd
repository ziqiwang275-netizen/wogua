extends Node2D
## 队伍的根是提灯人的脚。每名魂的脚点由本队路程与队距算出，过桥也不换灯。
const YOUNG_REST := [45, 73, 101, 130, 160]
const YOUNG_WALK := [52, 90, 126, 164, 205]
const ELDER_REST := [38, 63, 88, 113, 137, 160]
const ELDER_WALK := [48, 80, 113, 145, 179, 214]
const DRIFT := [70, 72, 74, 75, 76]
const LIFT := [87, 104, 76, 83, 67]
const OFFSETS := [-4, -10, -2, -8, 0, -5]
# 下列手点均为原格坐标。场景中的两人相对官道原稿都做了水平镜像。
const YOUNG_GRIP := [Vector2(22,48), Vector2(24,48), Vector2(24,50), Vector2(24,48)]
const ELDER_GRIP := [Vector2(73,46), Vector2(72,45), Vector2(75,46), Vector2(73,44)]
const BELL_GRIP := [Vector2(34,80), Vector2(40,80), Vector2(39,80), Vector2(37,79)]
@export var young := false
@onready var followers := $Followers.get_children()
@onready var lamp: Sprite2D = $Lamp
@onready var tail: Sprite2D = followers.back()
var travel := 0.0
var moving := false
var grip := Vector2.ZERO
var bell_point := Vector2.ZERO
var scatter_age := -1.0
var scatter_origin := Vector2.ZERO
var stage := -1
var drift := 0.0

func on_span(x: float) -> bool:
	return x >= 280 and x <= 620

func occupied() -> bool:
	if on_span(position.x):
		return true
	for soul in followers:
		if soul.visible and on_span(position.x + soul.position.x):
			return true
	return false

func living() -> int:
	return followers.size() - int(not tail.visible)

func foot_of(soul: Sprite2D) -> Vector2:
	return position + soul.position

func transfer(hand: Vector2, sprite: Sprite2D) -> Vector2:
	return (Vector2(88.0 - hand.x, hand.y) + sprite.offset) * sprite.scale

func pose(time: float) -> void:
	var sprite: Sprite2D = $Walk if moving else $Stand
	$Stand.visible = not moving
	$Walk.visible = moving
	var frame := 0
	if moving:
		# 以脚下路程换步，停候只留一副站姿。
		frame = int(travel / (15.0 if young else 13.65)) % 4
		sprite.frame = frame
	var hand := Vector2(24,48) if young else Vector2(73,44)
	if moving:
		hand = YOUNG_GRIP[frame] if young else ELDER_GRIP[frame]
	grip = transfer(hand, sprite)
	lamp.position = grip
	lamp.frame = int(time / (0.19 if young else 0.28)) % 2  # 第三格为熄灯壳，过桥时保持点亮。
	if not young:
		bell_point = transfer(BELL_GRIP[frame] if moving else Vector2(37,79), sprite)
		$Bell.position = bell_point
		$Bell.frame = int(moving and frame in [1,2])
	var center := grip + Vector2(0, 15 if young else 12)
	$Halo.position = center
	$Halo.modulate.a = 0.91 + sin(time * (5.2 if young else 4.1)) * 0.08
	$Pool.position = Vector2(center.x, -1)
	var light_x := position.x + center.x
	$Reflection.visible = light_x > 300 and light_x < 600
	$Reflection.position = Vector2(center.x + sin(time * 3.7) * 2.0, 391 - position.y + sin(time * 2.5) * 2.0)
	$Reflection.modulate.a = 0.42 + sin(time * 4.3) * 0.08

func place(foot: Vector2, walk: bool, time: float, stretch: float, float_ahead: float, wait_lift: float) -> void:
	if moving and walk:
		travel += absf(foot.x - position.x)
	elif not walk:
		travel = 0.0
	position = foot
	moving = walk
	drift = float_ahead
	pose(time)
	var compact := YOUNG_REST if young else ELDER_REST
	var extended := YOUNG_WALK if young else ELDER_WALK
	for i in followers.size():
		var soul: Sprite2D = followers[i]
		if young and soul == tail and stage >= 0:
			continue
		var dx := lerpf(compact[i], extended[i], stretch) * (-1 if young else 1)
		var x := foot.x + dx
		var elevation := smoothstep(0.0, 45.0, maxf(280 - x, x - 620))
		var y: float = lerpf(335, foot.y - 3, elevation) + OFFSETS[i]
		# 上岸后接入前方路面，为仍在后方等候的人留出完整的手灯轮廓。
		if foot.y > 340:
			var bank := smoothstep(0, 15, x - 620 if young else 280 - x)
			y = lerpf(y, foot.y - 2 + OFFSETS[i], bank)
		if young:
			x += DRIFT[i] * drift
			y -= LIFT[i] * drift
		else:
			y -= wait_lift * (34 + i % 2 * 9)
		if soul != tail:
			y += sin(time * 2.3 + i * 1.7) * 1.8
		soul.position = Vector2(x, y) - foot
		soul.frame = int((time + i * 0.18) / 0.345) % 2
		soul.modulate.a = 1.0 if soul == tail else 0.88 - 0.05 * (i % 2)

func scatter(dt: float) -> void:
	# 同一双髻幼魂退回左岸。前 3 段使用自身两格和消散材质，末段只取 D 批余絮。
	if stage < 0:
		if foot_of(tail).x < 250.0:
			return
		scatter_origin = foot_of(tail)
		scatter_age = 0.0
	else:
		scatter_age += dt
	var t := scatter_age
	stage = 0 if t < 0.16 else 1 if t < 0.4 else 2 if t < 0.64 else 3 if t < 0.96 else 4
	tail.position = scatter_origin + Vector2(-56 * smoothstep(0, 0.96, t), -72 * smoothstep(0, 0.82, t)) - position
	tail.flip_h = false
	tail.frame = 1 if stage == 0 else 0
	tail.visible = stage < 4
	(tail.material as ShaderMaterial).set_shader_parameter("fade", smoothstep(0.20, 0.79, t))
	$Wisps.visible = stage == 2 or stage == 3
	$Wisps.position = tail.position + Vector2(-2, 8)
	$Wisps.modulate.a = smoothstep(0.39, 0.59, t) * (1 - smoothstep(0.70, 0.96, t))
