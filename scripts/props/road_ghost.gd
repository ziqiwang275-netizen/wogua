extends Node2D
## 拦路鬼：从后方尾随玩家，被灯光照到会被灼退；抓到魂就把魂往后拖。
##
## 玩家应对只有两条：转身（让灯朝后）照它，或冲刺甩开。
## 两条都有代价——转身等于后退，冲刺会拉开魂与灯的距离。

signal caught

const CHASE_SPEED := 150.0    ## 追击速度（快于走速 110、慢于冲刺 200）
const RETREAT_SPEED := 90.0   ## 被灼退时后退速度
const RETREAT_TIME := 3.0     ## 灼退/拖拽后停顿时间（s）
const CATCH_DIST := 50.0      ## 与魂的距离进入此值即抓住
const CATCH_DRAG := 120.0     ## 抓住时把魂往后拖的距离（px）
const LOSE_DIST := 800.0      ## 与灯拉开到此距离即停止追击

var _lamp: Lamp = null
var _player: Player = null
var _soul: Soul = null
const DRAG_HANDS := [
	preload("res://assets/art/cemetery/ghost_grip_forearm_00.png"),
	preload("res://assets/art/cemetery/ghost_grip_forearm_01.png"),
	preload("res://assets/art/cemetery/ghost_grip_forearm_02.png"),
]
## 各帧接触点相对足锚的世界坐标，随 Facing 镜像。
const DRAG_POINTS := [Vector2(54, -112), Vector2(46, -94), Vector2(-8, -84)]
var _stance_tween: Tween
var _retreat_timer := 0.0
## 暗区内没有光（2026-11-21）：由 Level 每帧按自身位置写入，写入后灯照不到它
var in_dark := false
## 是否涉水（2026-11-21，§9.49）：由 Level 每帧写入。水中追击打折 150 → 60
var water := false

@onready var _body: AnimatedSprite2D = $Facing/Body


func _ready() -> void:
	add_to_group("hazards")  # 结算时统一定格，配合失败观察窗口


func setup(lamp: Lamp, player: Player, soul: Soul) -> void:
	_lamp = lamp
	_player = player
	_soul = soul


func _physics_process(delta: float) -> void:
	if _lamp == null or _player == null or _soul == null:
		return

	# 灼退中：只管后退，不追
	if _retreat_timer > 0.0:
		_retreat_timer -= delta
		global_position.x -= RETREAT_SPEED * delta
		if _retreat_timer <= 0.0:
			_body.play(&"ghost_drift")
		return

	var direction := signf(_player.global_position.x - global_position.x)
	if direction != 0.0:
		$Facing.transform = Transform2D(Vector2(direction, 0), Vector2.DOWN, $Facing.position)

	# 被灯照到 → 灼退（FR-04：只在灯照到的方向有效）
	if _is_lit():
		_shift_stance(0.0, 0.18)
		_retreat_timer = RETREAT_TIME
		_body.play(&"ghost_recoil")
		return

	# 与灯拉开太远就不再追（避免全场堆积）
	if absf(global_position.x - _lamp.global_position.x) > LOSE_DIST:
		_body.play(&"still")
		$Facing.position.x = 0.0
		return
	_body.play(&"ghost_drift")

	# 追玩家：150 > 走速 110，正常走会被追上；冲刺 200 能甩开。
	# 水里打折到 60（< 涉水 70）：过溪时距离反而拉开，这是溪流给的呼吸窗口
	var d_player := absf(global_position.x - _player.global_position.x)
	if d_player > 24.0:
		var chase := CHASE_SPEED * (GameConfig.WATER_GHOST_SCALE if water else 1.0)
		global_position.x += signf(_player.global_position.x - global_position.x) * chase * delta

	# 魂就在玩家身后，鬼会先碰到它——抓的是魂，不是玩家
	var soul_distance := _soul_distance()
	var approach := 1.0 - smoothstep(CATCH_DIST, CATCH_DIST + 144.0, soul_distance)
	var facing: float = $Facing.transform.x.x
	$Facing.position.x = _grip_stance(facing) * approach
	if soul_distance <= CATCH_DIST:
		_catch()


## 接近时逐渐让出魂衣的位置，使抓到的第一帧能延续上一帧的身位。
func _grip_stance(direction: float) -> float:
	var clearance := (_player.global_position.x - global_position.x) * direction - DRAG_POINTS[0].x
	return -direction * clampf(92.0 - clearance, 0.0, 116.0)


func _soul_distance() -> float:
	if _soul == null:
		return 99999.0
	return absf(global_position.x - _soul.global_position.x)


func _is_lit() -> bool:
	if in_dark:
		return false  # 暗区里没有光，照不到（灯光照不进暗区）
	var d := absf(global_position.x - _lamp.global_position.x)
	if d > _lamp.effective_reach():  # 暗区压光按比例收窄实际照射距离
		return false
	return signf(global_position.x - _lamp.global_position.x) == signf(_player.facing_dir)


## 抓住魂：把魂往后拖，自己退开冷静一会儿
func _catch() -> void:
	if _soul.captured:
		return
	_retreat_timer = RETREAT_TIME
	_body.play(&"ghost_drag")
	_sync_drag_frame()
	var direction: float = $Facing.transform.x.x
	_soul.global_position.x -= CATCH_DRAG
	_soul.show_drag_contact(direction, $Facing/Grip)
	caught.emit()


func _on_pose_finished() -> void:
	if _body.animation == &"ghost_drag" and _retreat_timer > 0.0:
		_soul.end_grip($Facing/Grip)
		_shift_stance(0.0, 0.20)
		_body.animation = &"ghost_recoil"
		_body.set_frame_and_progress(2, 0.0)
		_body.pause()

func _sync_drag_frame() -> void:
	var body := $Facing/Body as AnimatedSprite2D
	var arm := $Facing/Forearm as Sprite2D
	arm.visible = body.animation == &"ghost_drag"
	body.z_index = -1 if arm.visible else 0
	if arm.visible:
		arm.texture = DRAG_HANDS[body.frame]
		$Facing/Grip.position = DRAG_POINTS[body.frame]


## 交手时错开提灯人和魂影，只移动绘制节点。
func _shift_stance(x_offset: float, seconds: float) -> void:
	if _stance_tween:
		_stance_tween.kill()
	_stance_tween = create_tween()
	_stance_tween.tween_property($Facing, "position:x", x_offset, seconds).set_trans(Tween.TRANS_SINE)
