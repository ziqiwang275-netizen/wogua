extends CharacterBody2D
class_name Player
## 玩家（FR-01）：慢走 / 走 / 停 / 冲刺四档，速度全部来自 GameConfig，无体力（决策 C）。
## 慢走（P18）是为了让暗区里存在「与魂同速」的一档——只有走与冲时，玩家做不出「陪魂走」。
## 摇铃只发信号，扣油与归位由 Level 协调——避免 Player 同时持有魂魄与灯的引用。

signal bell_used        ## 短按铃：瞬移召魂（Level 扣 OIL_BELL）
signal bell_hold_started ## 按住铃转为「收铃」：魂被拽向灯，持续耗油
signal interact_pressed  ## 交互键（E）：目前只用于「同意提交供品」

const BELL_REST := Vector2(-16, -80)  ## 腰间铃铛静止位置

## 平时：随步伐的轻微晃动。幅度小、频率低，只传达「铃在随人动」，不抢注意力
const BELL_SHAKE_IDLE := 1.0
const BELL_HZ_IDLE_WALK := 5.0
const BELL_HZ_IDLE_SPRINT := 8.0

## 暗区：剧烈抖动。幅度大、频率高、双频叠加，作为「此处不祥」的视觉警报
const BELL_SHAKE_DARK := 5.0
const BELL_HZ_DARK := 28.0

var facing_dir := 1.0
## 是否处于暗区。由 Level 每帧写入（与 Soul.in_dark 同源，避免重复判定）
var in_dark := false
## 是否被拦路鬼逼近（由 Level 每帧写入）：真时身体前倾，表现"被追"
var threat := false

const BREATH_BOB := 2.0   ## 停步呼吸的上下幅度（px）
const BREATH_HZ := 1.4    ## 呼吸频率（Hz）
const LEAN_RAD := 0.10    ## 被追时的前倾角度（rad）

var _breath := 0.0

@onready var _body: Polygon2D = $Body
@onready var _head: Polygon2D = $Head

@onready var lamp: Lamp = $Lamp
@onready var _bell: Polygon2D = $Bell
@onready var _clapper: Polygon2D = $BellClapper

var _bell_phase := 0.0
var holding_bell := false   ## 是否正在「收铃」（按住铃超过 BELL_HOLD_TIME）
var _bell_down := false
var _bell_held_time := 0.0


func _physics_process(delta: float) -> void:
	var dir := Input.get_axis("move_left", "move_right")
	var slow := Input.is_action_pressed("slow_walk")
	var sprinting := Input.is_action_pressed("sprint") and not slow  ## 同时按住时慢走优先
	var speed := GameConfig.V_WALK
	if slow:
		speed = GameConfig.V_SLOW
	elif sprinting:
		speed = GameConfig.V_FAST
	velocity.x = dir * speed
	move_and_slide()

	if not is_zero_approx(dir):
		facing_dir = signf(dir)
		lamp.set_facing(facing_dir)

	_shake_bell(dir, sprinting, delta)
	_animate_body(dir, delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("bell"):
		_bell_down = true
		_bell_held_time = 0.0
	elif event.is_action_released("bell"):
		# 短按才是摇铃；长按已转成「收铃」，松手不再补一次急召
		if _bell_down and not holding_bell:
			bell_used.emit()
		_bell_down = false
		holding_bell = false
	elif event.is_action_pressed("interact"):
		interact_pressed.emit()


## 按住判定：超过 BELL_HOLD_TIME 由「准备摇铃」转为「收铃」
func _process(delta: float) -> void:
	if not _bell_down or holding_bell:
		return
	_bell_held_time += delta
	if _bell_held_time >= GameConfig.BELL_HOLD_TIME:
		holding_bell = true
		bell_hold_started.emit()


## 身体表现（2026-11-17）：停步时呼吸下沉，被鬼逼近时前倾
func _animate_body(dir: float, delta: float) -> void:
	var idle := is_zero_approx(dir)
	if idle:
		_breath += delta * TAU * BREATH_HZ
	else:
		_breath = 0.0
	var bob := sin(_breath) * BREATH_BOB if idle else 0.0
	_body.position.y = bob
	_head.position.y = bob
	var tilt := facing_dir * LEAN_RAD if threat else 0.0
	_body.rotation = tilt
	_head.rotation = tilt


## 腰间铃铛抖动：平时随步伐轻微晃动，进入暗区转为剧烈抖动
func _shake_bell(dir: float, sprinting: bool, delta: float) -> void:
	if in_dark:
		_shake_bell_dark(delta)
		return

	if is_zero_approx(dir):
		_bell_phase = 0.0
		_reset_bell()
		return

	_bell_phase += delta * (BELL_HZ_IDLE_SPRINT if sprinting else BELL_HZ_IDLE_WALK)
	var sway := sin(_bell_phase)
	_bell.position = BELL_REST + Vector2(sway * BELL_SHAKE_IDLE, absf(sway) * BELL_SHAKE_IDLE * 0.6)
	_bell.rotation = sway * 0.10
	_clapper.position = _bell.position + Vector2(sway * 0.5, 4)
	_clapper.rotation = sway * 0.25


## 暗区剧烈抖动：双频叠加制造不规则颤动，铃舌与铃身反相甩动。
## 与移动状态无关——站着不动也抖，表示威胁来自环境而非步伐。
func _shake_bell_dark(delta: float) -> void:
	_bell_phase += delta * BELL_HZ_DARK
	var swing := sin(_bell_phase) * 0.72 + sin(_bell_phase * 1.9) * 0.28
	_bell.position = BELL_REST + Vector2(swing * BELL_SHAKE_DARK, absf(swing) * BELL_SHAKE_DARK * 0.9)
	_bell.rotation = swing * 0.9
	_clapper.position = _bell.position + Vector2(-swing * BELL_SHAKE_DARK * 0.9, 5)
	_clapper.rotation = -swing * 1.5


func _reset_bell() -> void:
	_bell.position = BELL_REST
	_bell.rotation = 0.0
	_clapper.position = BELL_REST + Vector2(0, 4)
	_clapper.rotation = 0.0
