extends CharacterBody2D
class_name Player
## 玩家（FR-01）：走 / 停 / 冲刺三档，速度全部来自 GameConfig，无体力（决策 C）。
## 摇铃只发信号，扣油与归位由 Level 协调——避免 Player 同时持有魂魄与灯的引用。

signal bell_used

const BELL_REST := Vector2(-16, -80)  ## 腰间铃铛静止位置
const BELL_SHAKE := 3.0               ## 抖动幅度（px）

var facing_dir := 1.0

@onready var lamp: Lamp = $Lamp
@onready var _bell: Polygon2D = $Bell
@onready var _clapper: Polygon2D = $BellClapper

var _bell_phase := 0.0


func _physics_process(delta: float) -> void:
	var dir := Input.get_axis("move_left", "move_right")
	var sprinting := Input.is_action_pressed("sprint")
	var speed := GameConfig.V_FAST if sprinting else GameConfig.V_WALK
	velocity.x = dir * speed
	move_and_slide()

	if not is_zero_approx(dir):
		facing_dir = signf(dir)
		lamp.set_facing(facing_dir)

	_shake_bell(dir, sprinting, delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("bell"):
		bell_used.emit()


## 腰间铃铛随步伐抖动（设定：铃随步伐轻响）；停下即静止，冲刺抖得更快
func _shake_bell(dir: float, sprinting: bool, delta: float) -> void:
	if is_zero_approx(dir):
		_bell_phase = 0.0
		_bell.position = BELL_REST
		_bell.rotation = 0.0
		_clapper.position = BELL_REST + Vector2(0, 4)
		_clapper.rotation = 0.0
		return

	_bell_phase += delta * (26.0 if sprinting else 16.0)
	var sway := sin(_bell_phase)
	_bell.position = BELL_REST + Vector2(sway * BELL_SHAKE, absf(sway) * BELL_SHAKE * 0.6)
	_bell.rotation = sway * 0.3
	_clapper.position = _bell.position + Vector2(sway * 1.5, 4)
	_clapper.rotation = sway * 0.6
