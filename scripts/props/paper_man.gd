extends Node2D
class_name PaperMan
## 纸人：被灯光连续照到 2 秒以上就会「活过来」并追赶玩家。
##
## 「照到」按 FR-04 判定：距离在照明半径内 **且** 在灯的朝向一侧（灯只照前路）。
## 因此走速通过会被照 2.3 s（触发），冲刺通过只被照 1.3 s（躲过）——这是可学习的规则。

signal awakened

const AWAKEN_TIME := 2.0   ## 连续被照时长上限（s）
const CHASE_SPEED := 130.0 ## 追赶速度（px/s），快于走速、慢于冲刺
const STOP_DIST := 48.0    ## 追到跟前即停，不与玩家重叠
const GIVE_UP_DIST := 600.0 ## 玩家拉开到此距离外即停止追赶；回到范围内会重新追

var _lamp: Lamp = null
var _player: Player = null
var _lit_time := 0.0
var _awake := false

@onready var _body: Polygon2D = $Body
@onready var _head: Polygon2D = $Head


func setup(lamp: Lamp, player: Player) -> void:
	_lamp = lamp
	_player = player


func _physics_process(delta: float) -> void:
	if _lamp == null or _player == null:
		return

	var d := absf(global_position.x - _lamp.global_position.x)

	if not _awake:
		var in_front := signf(global_position.x - _lamp.global_position.x) == signf(_player.facing_dir)
		var lit := d <= GameConfig.light_radius(_lamp.oil) and in_front
		_lit_time = _lit_time + delta if lit else 0.0
		if _lit_time >= AWAKEN_TIME:
			_awake = true
			_set_awake_visual()
			awakened.emit()
		return

	# 已活化：朝玩家移动；拉开够远就停下，追到跟前也停下
	if d > GIVE_UP_DIST:
		return
	if d > STOP_DIST:
		var dir := signf(_lamp.global_position.x - global_position.x)
		global_position.x += dir * CHASE_SPEED * delta


func _set_awake_visual() -> void:
	_body.color = Color(0.72, 0.42, 0.38)
	_head.color = Color(0.66, 0.34, 0.32)
