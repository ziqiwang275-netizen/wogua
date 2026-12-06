extends Node2D
class_name PaperMan
## 纸人：被灯光连续照到 1.5 秒就会「活过来」并追赶魂。
##
## 「照到」按 FR-04 判定：距离在照明半径内 **且** 在灯的朝向一侧（灯只照前路）。
## 因此走速通过会被照 2 s（触发），冲刺通过只被照 1.1 s（躲过）——这是可学习的规则。
##
## 追上魂后「抱住」2 秒：魂停止跟随，摇铃才能立刻挣脱（2026-11-17 按用户指令新增）。

signal awakened
signal soul_grabbed

const AWAKEN_TIME := 1.5      ## 连续被照时长上限（s）。2026-11-17 实测：2.0 时走速通过只有 1.93 s，永不活化
const CHASE_SPEED := 130.0    ## 追赶速度（px/s），快于走速、慢于冲刺
const HOLD_DIST := 52.0       ## 追到与魂相距此值即抱住
const HOLD_TIME := 2.0        ## 抱住时长（s），到点自动松手
const HOLD_BREAK_DIST := 300.0## 魂被拉开到此距离外自动松手（摇铃即触发）
const REST_TIME := 2.0        ## 松手后的停顿（s），给玩家喘口气
const GIVE_UP_DIST := 600.0   ## 与灯拉开到此距离外即停止追赶
const WAKE_DELAY := 1.0       ## 活化后起身的停顿（s），否则玩家就在跟前会被立刻抱住

var _lamp: Lamp = null
var _player: Player = null
var _soul: Soul = null
var _stance_tween: Tween
var _lit_time := 0.0
var _awake := false
var _holding := false
var _hold_timer := 0.0
var _rest_timer := 0.0
## 暗区内没有光（2026-11-21）：由 Level 每帧按自身位置写入，写入后灯照不活它
var in_dark := false

@onready var _body: AnimatedSprite2D = $Facing/Body
@onready var _scraps: AnimatedSprite2D = $Facing/Scraps


func _ready() -> void:
	add_to_group("hazards")  # 结算时统一定格，配合失败观察窗口


func setup(lamp: Lamp, player: Player, soul: Soul) -> void:
	_lamp = lamp
	_player = player
	_soul = soul


func _physics_process(delta: float) -> void:
	if _lamp == null or _player == null:
		return

	# 抱住中：双方都不动，魂的距离判定照走
	if _holding:
		if _soul != null and not _soul.held:
			$Facing/Forearm.hide()
		_hold_timer -= delta
		if _hold_timer <= 0.0 or _soul == null or _soul.captured or _soul_distance() > HOLD_BREAK_DIST:
			_release()
		return

	if _rest_timer > 0.0:
		_rest_timer -= delta
		return

	var d := absf(global_position.x - _lamp.global_position.x)

	if not _awake:
		var in_front := signf(global_position.x - _lamp.global_position.x) == signf(_player.facing_dir)
		# 暗区里没有光：既照不到（in_dark），实际照射距离也随压光收窄
		var lit := not in_dark and d <= _lamp.effective_reach() and in_front
		_lit_time = _lit_time + delta if lit else 0.0
		if _lit_time >= AWAKEN_TIME:
			_awake = true
			_rest_timer = WAKE_DELAY  # 起身顿一下，给玩家 1 秒逃跑窗口
			_face_player()
			_body.play(&"paper_doll_awaken")
			_scraps.show()
			_scraps.play(&"fx_paper_wake")
			awakened.emit()
		return

	if d > GIVE_UP_DIST:
		_body.pause()
		return

	# 追玩家（魂始终在玩家身后 24 px，追上玩家就等于摸到魂）；
	# 不能追魂——魂速 170 高于纸人 130，会变成永远追不上
	var d_target := absf(global_position.x - _player.global_position.x)
	_face_player()
	if d_target > HOLD_DIST:
		_body.play(&"paper_doll_chase")
		global_position.x += signf(_player.global_position.x - global_position.x) * CHASE_SPEED * delta
	elif _soul != null and not _soul.captured:
		_grab()


func _soul_distance() -> float:
	if _soul == null:
		return 99999.0
	return absf(global_position.x - _soul.global_position.x)


func _grab() -> void:
	_holding = true
	_hold_timer = HOLD_TIME
	_body.play(&"held")
	if _soul != null:
		_soul.set_held(true)
		var direction: float = $Facing.transform.x.x
		var clearance := (_player.global_position.x - ($Facing/Grip as Marker2D).global_position.x) * direction
		_shift_stance(-direction * clampf(62.0 - clearance, 0.0, 98.0), 0.12)
		$Facing/Forearm.show()
		_soul.show_paper_contact($Facing/Grip)
	soul_grabbed.emit()


func _release() -> void:
	_holding = false
	_hold_timer = 0.0
	_rest_timer = REST_TIME
	$Facing/Forearm.hide()
	_shift_stance(0.0, 0.18)
	_body.play(&"paper_doll_awaken")
	_body.set_frame_and_progress(2, 0.0)
	_body.pause()
	if _soul != null:
		_soul.end_grip($Facing/Grip)
		_soul.set_held(false)


func _face_player() -> void:
	var direction := signf(_player.global_position.x - global_position.x)
	if direction != 0.0:
		$Facing.transform = Transform2D(Vector2(direction, 0), Vector2.DOWN, Vector2.ZERO)


## 交手时错开提灯人和魂影，只移动绘制节点。
func _shift_stance(x_offset: float, seconds: float) -> void:
	if _stance_tween:
		_stance_tween.kill()
	_stance_tween = create_tween()
	_stance_tween.tween_property($Facing, "position:x", x_offset, seconds).set_trans(Tween.TRANS_SINE)
