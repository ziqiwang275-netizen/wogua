extends Node2D
## D06-A02 · G1。同一段短摇输入，只有 1-3 调用 Soul.recall。
## 只负责横卷试装，不接管 Demo 的地图、结算与时钟。

enum Beat { WAITING, APPROACHING, BESIDE, FOLLOWING }

const ROAD := "res://scenes/level/g1/ch01_sc03_mountain_road.tscn"
const CLIFF := "res://scenes/level/g1/ch01_sc04_cliff_night.tscn"
const ART_TO_WORLD := 2.0
const RETURN_SECONDS := 0.98
const AT_LAMP := 47.0 * ART_TO_WORLD
const STRIKE_SECONDS := 0.25
# C 批原图里的脚线。经过折点时只修正脚底高度，行走和冲刺仍由 Player 驱动。
const PATH_A := [
	Vector2(258,450), Vector2(308,443), Vector2(355,418), Vector2(392,407),
	Vector2(450,401), Vector2(498,395), Vector2(526,388), Vector2(550,370), Vector2(556,366),
	Vector2(597,356), Vector2(637,346), Vector2(681,334), Vector2(714,318),
]

@export var cliff := false
@onready var player: Player = $Player
@onready var sister: Soul = $Sister
@onready var lens: Camera2D = $Player/Camera
@onready var body: AnimatedSprite2D = $Player/Visual
@onready var cord: Sprite2D = $BellCord
@onready var spirit: Node2D = $Sister/Visual
@onready var core: Sprite2D = $Sister/Visual/Core
@onready var veil: ShaderMaterial = $Pass.material
@onready var mark := (Vector2(520,420) if cliff else Vector2(597,356)) * ART_TO_WORLD
@onready var waiting := (Vector2(315,397) if cliff else Vector2(392,390)) * ART_TO_WORLD

var beat := Beat.WAITING
var moving_from := Vector2.ZERO
var arrival := Vector2.ZERO
var last_foot := 0.0
var elapsed := 0.0
var flash := 0.0
var flash_point := Vector2.ZERO
var strike_dir := 1.0
var flight_dir := 1.0


func _ready() -> void:
	# 先让共用角色完成物理步和换格，再读这一帧的握点、地线及显示姿势。
	process_priority = 20
	process_physics_priority = 10
	player.position = mark
	player.facing_dir = -1.0
	player.lamp.set_facing(-1.0)
	player.lamp.position.x = -absf(player.lamp.position.x)
	body.flip_h = true
	player.bell_used.connect(_on_bell_used)
	sister.setup(player.lamp)
	# 这一拍等玩家输入，不能让 Demo 的 3 秒离散提前结束试装。
	sister.set_physics_process(false)
	sister.set_process(false)
	sister.position = waiting
	$Sister/Visual/Halo.scale = Vector2(1.15,1.0)
	$Sister/Visual/Halo.color = Color(0.733,0.843,0.8,0.13)
	spirit.position = Vector2.ZERO
	$Bounds/Left.position = Vector2((190.0 if cliff else PATH_A.front().x) * 2 - 42,540)
	$Bounds/Right.position = Vector2((820.0 if cliff else PATH_A.back().x) * 2 + 42,540)
	# 留足身后空隙，两关击铃时主角投影相同。沿用 G0 的 1.25× 镜头。
	lens.limit_right = 1920
	lens.position = Vector2(-160,-258)
	lens.position_smoothing_enabled = false
	lens.reset_smoothing()
	lens.force_update_scroll()
	veil.set_shader_parameter("cliff",cliff)
	$Verge/Left.position = Vector2(280,1000 if cliff else 1018)
	$Verge/Right.position = Vector2(1650,1018 if cliff else 880)


func _physics_process(_delta: float) -> void:
	player.position.y = _road_y(player.position.x)


func _road_y(x: float) -> float:
	if cliff:
		return mark.y
	var u := x / ART_TO_WORLD
	for i in range(1, PATH_A.size()):
		var a: Vector2 = PATH_A[i - 1]
		var b: Vector2 = PATH_A[i]
		if u <= b.x:
			return ART_TO_WORLD * lerpf(a.y,b.y,clampf(inverse_lerp(a.x,b.x,u),0.0,1.0))
	return PATH_A.back().y * ART_TO_WORLD


func _on_bell_used() -> void:
	# 两镜都先响铃并扣 P07。崖下不发召回，也不做假追赶或油尽反馈。
	if not player.lamp.consume(GameConfig.OIL_BELL):
		return
	strike_dir = player.facing_dir
	flash_point = body.to_global(Vector2(21 * strike_dir,-29))
	flash = STRIKE_SECONDS
	if cliff:
		return
	moving_from = spirit.global_position
	flight_dir = signf(player.position.x - moving_from.x)
	if is_zero_approx(flight_dir):
		flight_dir = 1.0
	# 逻辑根在松键帧立即按 D02 归位。下方的追随只驱动 Visual。
	sister.recall(player.facing_dir)
	sister.set_physics_process(true)
	sister.set_process(true)
	elapsed = 0.0
	beat = Beat.APPROACHING


func _process(delta: float) -> void:
	var short_pose: bool = body.animation == &"bell_short" and not $Player/Visual/HoldUpper.visible
	$Player/Bell.visible = not short_pose
	cord.visible = short_pose
	if short_pose:
		cord.global_transform = body.global_transform
		cord.flip_h = body.flip_h
		cord.frame = body.frame
	if flash > 0.0:
		flash = maxf(0.0,flash-delta)
		queue_redraw()
	_update_sister(delta)
	var scroll := lens.get_screen_center_position().x - (mark.x + lens.position.x)
	veil.set_shader_parameter("drift",scroll * 0.29)
	$Verge.position.x = roundf(-scroll * 0.24)
	# 右端接近画幅边沿时收掉偏移，防止石檐被底图切出竖缝。
	var margin := 1920.0 - (lens.get_screen_center_position().x + 768.0)
	$Ledge.position.x = 656.0 - minf(roundf(scroll * 0.04),floorf(maxf(0.0,margin)))


func _update_sister(delta: float) -> void:
	if beat == Beat.WAITING:
		return
	if beat == Beat.APPROACHING:
		elapsed = minf(elapsed + delta, RETURN_SECONDS)
		var t := elapsed / RETURN_SECONDS
		var target_x := player.position.x - flight_dir * AT_LAMP
		var destination := Vector2(target_x, _road_y(target_x)-32.0)
		var travel := moving_from.lerp(destination,t * (2.0-t))
		travel.y -= 9.0 * sin(PI*t)
		spirit.global_position = travel
		spirit.rotation = -0.12 * flight_dir * sin(PI*t)
		core.flip_h = flight_dir < 0.0
		if elapsed >= RETURN_SECONDS:
			arrival = destination
			last_foot = player.position.x
			beat = Beat.BESIDE
	elif beat == Beat.BESIDE:
		spirit.global_position = arrival
		if not is_equal_approx(last_foot,player.position.x):
			beat = Beat.FOLLOWING
	elif beat == Beat.FOLLOWING:
		# 人再次行走，跟回的魂继续追灯。离灯超距后仍由 Soul 决定掉队。
		var next := spirit.global_position
		next.y = _road_y(sister.position.x) + spirit.position.y
		arrival = arrival.move_toward(next,GameConfig.V_SOUL * delta)
		spirit.global_position = arrival


func _draw() -> void:
	# 同色的两道短铜光只交代击铃瞬间，不用成败文字或不同颜色暗示结果。
	if flash <= 0.0:
		return
	var t := 1.0 - flash / STRIKE_SECONDS
	for gap in [0, 10]:
		var radius := float(gap) + 10.0 + 23.0 * t
		var side := 0.0 if strike_dir > 0.0 else PI
		draw_arc(flash_point,radius,side-0.67,side+0.67,6,Color(0.894,0.714,0.467,flash/STRIKE_SECONDS),2.2,false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1 or event.keycode == KEY_2:
			get_tree().change_scene_to_file(ROAD if event.keycode == KEY_1 else CLIFF)
