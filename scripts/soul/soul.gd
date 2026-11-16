extends Node2D
class_name Soul
## 魂魄四态（D02 §2.3）：FOLLOW / STRAGGLE / DISPERSE / RECALL。
##
## 唯一判定量是"与灯的距离"，速度只决定跟随动作，不参与生死判定（C01 裁决）。
## 掉队后原地不动——这是"只能在掉队前减速、或掉队后摇铃"的机制来源，不是遗漏。

signal state_changed(from_state: int, to_state: int)
signal dispersed

enum State { FOLLOW, STRAGGLE, DISPERSE, RECALL }

var state: State = State.FOLLOW
var t_lost := 0.0
var lead_scale := 1.0  ## 暗区压缩系数，由 Level 每帧写入（C07）
var in_dark := false   ## 暗区内基础速度降到 DARK_SOUL_SPEED，由 Level 每帧写入

var _lamp: Lamp = null


func setup(lamp: Lamp) -> void:
	_lamp = lamp


func distance_to_lamp() -> float:
	if _lamp == null:
		return 0.0
	return absf(global_position.x - _lamp.global_position.x)


func current_lead() -> float:
	if _lamp == null:
		return 0.0
	return GameConfig.lead_radius(_lamp.oil) * lead_scale


func _physics_process(delta: float) -> void:
	if _lamp == null or state == State.DISPERSE:
		return

	var lead := current_lead()
	var d := distance_to_lamp()

	# 距离超过牵引半径即掉队；暗区不改判定量，只让魂走得更慢（见下方速度选择）
	if d > lead:
		t_lost += delta
		if state != State.STRAGGLE:
			_set_state(State.STRAGGLE)
		if t_lost >= GameConfig.T_LOST:
			_set_state(State.DISPERSE)
			dispersed.emit()
		return

	# 回到牵引范围内：清零计时，并向灯靠拢
	t_lost = 0.0
	if state == State.STRAGGLE or state == State.RECALL:
		_set_state(State.FOLLOW)

	if d > GameConfig.FOLLOW_STOP:
		var speed := GameConfig.DARK_SOUL_SPEED if in_dark else GameConfig.V_SOUL
		var dir := signf(_lamp.global_position.x - global_position.x)
		global_position.x += dir * speed * delta


## 摇铃归位：落到灯身后 D_RECALL 处，清零计时，进入一帧过渡态
func recall(facing: float) -> void:
	if _lamp == null:
		return
	global_position.x = _lamp.global_position.x - facing * GameConfig.D_RECALL
	t_lost = 0.0
	_set_state(State.RECALL)


func _set_state(next: State) -> void:
	if next == state:
		return
	var prev := state
	state = next
	state_changed.emit(prev, next)
