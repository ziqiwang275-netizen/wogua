extends CharacterBody2D
class_name Player
## 玩家（FR-01）：走 / 停 / 冲刺三档，速度全部来自 GameConfig，无体力（决策 C）。
## 摇铃只发信号，扣油与归位由 Level 协调——避免 Player 同时持有魂魄与灯的引用。

signal bell_used

var facing_dir := 1.0

@onready var lamp: Lamp = $Lamp


func _physics_process(_delta: float) -> void:
	var dir := Input.get_axis("move_left", "move_right")
	var speed := GameConfig.V_FAST if Input.is_action_pressed("sprint") else GameConfig.V_WALK
	velocity.x = dir * speed
	move_and_slide()

	if not is_zero_approx(dir):
		facing_dir = signf(dir)
		lamp.set_facing(facing_dir)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("bell"):
		bell_used.emit()
