extends Node2D
## 拦路鬼：从后方尾随玩家，被灯光照到会被灼退；抓到魂就把魂往后拖。
##
## 玩家应对只有两条：转身（让灯朝后）照它，或冲刺甩开。
## 两条都有代价——转身等于后退，冲刺会拉开魂与灯的距离。

signal caught
signal lamp_knocked        ## 把放在地上的灯撞翻（Level 据此提示并让魂失去牵引）

const CHASE_SPEED := 150.0    ## 追击速度（快于走速 110、慢于冲刺 200）
const RETREAT_SPEED := 90.0   ## 被灼退时后退速度
const RETREAT_TIME := 3.0     ## 灼退/拖拽后停顿时间（s）
const CATCH_DIST := 50.0      ## 与魂的距离进入此值即抓住
const CATCH_DRAG := 120.0     ## 抓住时把魂往后拖的距离（px）
const LOSE_DIST := 800.0      ## 与灯拉开到此距离即停止追击

var _lamp: Lamp = null
var _player: Player = null
var _soul: Soul = null
var _retreat_timer := 0.0
## 暗区内没有光（2026-11-21）：由 Level 每帧按自身位置写入，写入后灯照不到它
var in_dark := false
## 是否涉水（2026-11-21，§9.49）：由 Level 每帧写入。水中追击打折 150 → 60
var water := false

@onready var _body: Polygon2D = $Body
@onready var _eye: Polygon2D = $Eye
@onready var _eye_left: Polygon2D = $EyeLeft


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
			_set_visual(false)
		return

	# 灯放在地上：鬼不会绕开光域，而是直接把灯撞翻（D08 §2.3）。
	# 放灯因此是「一次性路障」——挡住一次，自己也要跑回去扶灯。
	if _lamp.placed and not _lamp.knocked \
			and absf(global_position.x - _lamp.global_position.x) <= GameConfig.LAMP_KNOCK_R:
		_lamp.knock()
		_retreat_timer = RETREAT_TIME
		_set_visual(true)
		lamp_knocked.emit()
		return

	# 被灯照到 → 灼退（FR-04：只在灯照到的方向有效；放灯后是圆形光域，见 Lamp.covers）
	if _is_lit():
		_retreat_timer = RETREAT_TIME
		_set_visual(true)
		return

	# 与灯拉开太远就不再追（避免全场堆积）
	if absf(global_position.x - _lamp.global_position.x) > LOSE_DIST:
		return

	# 追玩家：150 > 走速 110，正常走会被追上；冲刺 200 能甩开。
	# 水里打折到 60（< 涉水 70）：过溪时距离反而拉开，这是溪流给的呼吸窗口
	var d_player := absf(global_position.x - _player.global_position.x)
	if d_player > 24.0:
		var chase := CHASE_SPEED * (GameConfig.WATER_GHOST_SCALE if water else 1.0)
		global_position.x += signf(_player.global_position.x - global_position.x) * chase * delta

	# 魂就在玩家身后，鬼会先碰到它——抓的是魂，不是玩家
	if _soul_distance() <= CATCH_DIST:
		_catch()


func _soul_distance() -> float:
	if _soul == null:
		return 99999.0
	return absf(global_position.x - _soul.global_position.x)


func _is_lit() -> bool:
	if in_dark:
		return false  # 暗区里没有光，照不到（灯光照不进暗区）
	if _lamp.placed:
		return false  # 放灯后不灼退：鬼会直接来撞翻它（见 _physics_process）
	return _lamp.covers(global_position.x, global_position.y)


## 抓住魂：把魂往后拖，自己退开冷静一会儿
func _catch() -> void:
	if _soul.captured:
		return
	_soul.global_position.x -= CATCH_DRAG
	_retreat_timer = RETREAT_TIME
	_set_visual(true)
	caught.emit()


func _set_visual(angry: bool) -> void:
	_body.color = Color(0.20, 0.13, 0.15, 0.92) if angry else Color(0.10, 0.11, 0.16, 0.9)
	_eye.color = Color(1.0, 0.34, 0.20, 1) if angry else Color(0.78, 0.16, 0.12, 1)
	_eye_left.color = _eye.color  # 新左眼随右眼同步，灼退/抓魂时一起变亮
