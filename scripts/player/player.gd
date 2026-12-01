extends CharacterBody2D
class_name Player
## 玩家（FR-01）：慢走 / 走 / 停 / 冲刺四档，速度全部来自 GameConfig，无体力（决策 C）。
## 慢走（P18）是为了让暗区里存在「与魂同速」的一档——只有走与冲时，玩家做不出「陪魂走」。
## 摇铃只发信号，扣油与归位由 Level 协调——避免 Player 同时持有魂魄与灯的引用。
##
## 角色采用 96×96 源帧、脚底锚点 (48,79)，按 3 倍显示。

signal bell_used          ## 短按铃：瞬移召魂（Level 扣 OIL_BELL）
signal bell_hold_started  ## 按住铃转为「收铃」：魂被拽向灯，持续耗油
signal interact_pressed   ## 交互键（E）：目前只用于「同意提交供品」

## ---- 贴图接入参数（D06 §4.2 / §11.1）----
const STRIDE_W := 66.0          ## 一个行走循环的世界步程（W px）
const WALK_FRAMES := 8          ## 行走循环帧数
const ANIM_BASE_FPS := 13.3333  ## SpriteFrames 中 walk 的基准帧率（对应 110 W px/s）
const ANIM_WALK := &"walk"
const ANIM_IDLE := &"idle"
const ANIM_BELL_SHORT := &"bell_short"

const BELL_REST := Vector2(-22.5, -72)
const LAMP_REST := Vector2(28, -86)  ## 玩法沿用此灯位，灯的画面跟随手部。
const LAMP_BODY_SCALE := 1.0875
const HANDLE_GRIP_Y := -30.0  ## 灯体局部坐标，握柄上端。
## 各帧握柄位置采用未裁切的 96×96 画布坐标。
const WALK_GRIPS := [Vector2(55,50), Vector2(54,54), Vector2(55,53), Vector2(53,53),
		Vector2(55,50), Vector2(56,46), Vector2(56,44), Vector2(55,48)]
const IDLE_GRIPS := [Vector2(53,52), Vector2(53,52), Vector2(53,51), Vector2(53,52)]

## 短摇时低手持灯，高举的手持铃；位置取自优化双帧原稿。
const SHORT_LAMP_GRIP := Vector2(53, 57)
const SHORT_BELL_GRIPS := [Vector2(58, 43), Vector2(62, 45)]
const SHORT_BELL_ANGLES := [-0.28, -0.72]

## 平时：随步伐的轻微晃动。幅度小、频率低，只传达「铃在随人动」，不抢注意力
const BELL_SHAKE_IDLE := 0.75
const BELL_HZ_IDLE_WALK := 5.0
const BELL_HZ_IDLE_SPRINT := 8.0

## 暗区：剧烈抖动。幅度大、频率高、双频叠加，作为「此处不祥」的视觉警报
const BELL_SHAKE_DARK := 3.75
const BELL_HZ_DARK := 28.0

var facing_dir := 1.0
## 是否处于暗区。由 Level 每帧写入（与 Soul.in_dark 同源，避免重复判定）
var in_dark := false
## 是否在溪水中（由 Level 每帧写入，§9.49）：涉水强制降到 V_SLOW，冲刺失效
var in_water := false
## 是否被拦路鬼逼近（由 Level 每帧写入）：真时身体前倾，表现"被追"
var threat := false

const LEAN_RAD := 0.10    ## 被追时的前倾角度（rad）

## 三档步态 [躯干起伏px, 前倾rad]。肢体摆动已由 8 帧贴图承担，此处只管躯干
const GAIT_SLOW := [1.6, 0.01]
const GAIT_WALK := [3.6, 0.03]
const GAIT_SPRINT := [6.4, 0.12]

var _gait_blend := 0.0   ## 0=停 / 1=全速，平滑过渡避免起步跳帧

@onready var _visual: AnimatedSprite2D = $Visual

@onready var lamp: Lamp = $Lamp
@onready var _bell: Polygon2D = $Bell
@onready var _clapper: Polygon2D = $BellClapper

var _bell_phase := 0.0
var holding_bell := false   ## 是否正在「收铃」（按住铃超过 BELL_HOLD_TIME）
var _bell_down := false
var _bell_held_time := 0.0


func _ready() -> void:
	$Lamp/Body.scale = Vector2.ONE * LAMP_BODY_SCALE
	_apply_side(facing_dir)
	_update_lamp_visual()


## 灯与铃整体随朝向换边：朝右时灯在右手、铃在左腰后；朝左时全部镜像。
## 只改位置符号，不碰贴图 flip 与光锥方向（锥由 Lamp.set_facing 处理）。
func _apply_side(dir: float) -> void:
	var f := -1.0 if dir < 0.0 else 1.0
	lamp.position = Vector2(LAMP_REST.x * f, LAMP_REST.y)


## 铃的静止基准位置（按当前朝向镜像），_shake_bell 每帧从这里起算
func _bell_rest() -> Vector2:
	var f := -1.0 if facing_dir < 0.0 else 1.0
	return Vector2(BELL_REST.x * f, BELL_REST.y)


func _physics_process(delta: float) -> void:
	var dir := Input.get_axis("move_left", "move_right")
	var slow := Input.is_action_pressed("slow_walk")
	var sprinting := Input.is_action_pressed("sprint") and not slow  ## 同时按住时慢走优先
	## 涉水：水没到脚踝，常速与冲刺都压到 V_SLOW（70）。这是溪流唯一的判定影响
	var wading := in_water
	var speed := GameConfig.V_WALK
	if slow or wading:
		speed = GameConfig.V_SLOW
	elif sprinting:
		speed = GameConfig.V_FAST
	velocity.x = dir * speed
	move_and_slide()

	if not is_zero_approx(dir):
		if signf(dir) != facing_dir:
			facing_dir = signf(dir)
			lamp.set_facing(facing_dir)
			_apply_side(facing_dir)

	# 铃与身体都用"实际位移"判定移动：撞墙时输入仍在，但人没动，铃也不该晃
	var moving := not is_zero_approx(velocity.x)
	_shake_bell(sprinting and not wading, moving, delta)
	_animate_body(slow or wading, sprinting and not wading, moving, delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("bell"):
		_bell_down = true
		_bell_held_time = 0.0
		_visual.animation = ANIM_BELL_SHORT
		_visual.pause()
		_visual.set_frame_and_progress(0, 0.0)
		_pose_short_bell()
	elif event.is_action_released("bell"):
		# 短按才是摇铃；长按已转成「收铃」，松手不再补一次急召
		if _bell_down and not holding_bell:
			_visual.speed_scale = 1.0
			_visual.play(ANIM_BELL_SHORT)
			_visual.set_frame_and_progress(1, 0.0)
			_pose_short_bell()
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


## 身体表现（2026-11-29 改为贴图驱动）：肢体在贴图里，脚本只做播放速率、躯干起伏、
## 被追前倾与镜像。播放速率按世界步程换算，速度变化时脚不打滑：
##   fps = 速度 ÷ 循环步程 × 循环帧数
## 110 → 13.33 fps（基准 1.0 倍速）／70 → 8.48／200 → 24.24。
func _animate_body(slow: bool, sprinting: bool, moving: bool, delta: float) -> void:
	var tier: Array = GAIT_SPRINT if sprinting else (GAIT_SLOW if slow else GAIT_WALK)
	var bob_amp: float = tier[0]
	var lean_amp: float = tier[1]

	# 混合权重：停下时不出戏地淡回站姿
	_gait_blend = lerpf(_gait_blend, 1.0 if moving else 0.0, clampf(delta * 9.0, 0.0, 1.0))
	var gait := _gait_blend

	if _visual.animation == ANIM_BELL_SHORT and ((_bell_down and not holding_bell) or _visual.is_playing()):
		_pose_short_bell()
		return

	# 播放：走用 8 帧循环，静止回四帧 idle
	if moving:
		if _visual.animation != ANIM_WALK:
			_visual.play(ANIM_WALK)
		var fps := absf(velocity.x) / STRIDE_W * float(WALK_FRAMES)
		_visual.speed_scale = fps / ANIM_BASE_FPS
	else:
		if _visual.animation != ANIM_IDLE:
			_visual.play(ANIM_IDLE)
		_visual.speed_scale = 1.0

	# 待机呼吸已画在四帧内，停步后脚底稳定在原点。
	var bob_phase := TAU * float(_visual.frame) / float(WALK_FRAMES)
	var body_bob := (1.0 - absf(sin(bob_phase))) * bob_amp * gait * 0.75
	var body_sway := sin(bob_phase) * 1.35 * gait

	var tilt := (LEAN_RAD if threat else 0.0) + lean_amp * gait
	var body_rot := tilt * facing_dir

	_visual.position = Vector2(body_sway, body_bob)
	_visual.rotation = body_rot
	_visual.flip_h = facing_dir < 0.0
	_update_lamp_visual()

	# 铃与铃舌是 Player 的直接子节点，不随 Visual 变换；这里把躯干位移与倾角映射过去，
	# 腰带才不会脱开。_shake_bell 每帧从 BELL_REST 重算基准位置。
	_bell.position = Vector2(body_sway, body_bob) + _bell.position.rotated(body_rot)
	_bell.rotation += body_rot
	_clapper.position = Vector2(body_sway, body_bob) + _clapper.position.rotated(body_rot)
	_clapper.rotation += body_rot


func _pose_short_bell() -> void:
	_visual.position = Vector2.ZERO
	_visual.rotation = 0.0
	_visual.flip_h = facing_dir < 0.0
	_update_lamp_visual()
	var grip: Vector2 = SHORT_BELL_GRIPS[_visual.frame] + _visual.offset
	grip.x *= facing_dir
	_bell.rotation = SHORT_BELL_ANGLES[_visual.frame] * facing_dir
	# 铃绳顶点在铃局部 y=-27，铃舌基点在 y=4。
	_bell.position = _visual.transform * grip - _bell.transform.basis_xform(Vector2(0, -27))
	_clapper.position = _bell.transform * Vector2(0, 4)
	_clapper.rotation = _bell.rotation


func _update_lamp_visual() -> void:
	var grip := SHORT_LAMP_GRIP
	if _visual.animation != ANIM_BELL_SHORT:
		var grips := WALK_GRIPS if _visual.animation == ANIM_WALK else IDLE_GRIPS
		grip = grips[_visual.frame]
	grip += _visual.offset
	grip.x *= facing_dir
	var hand := _visual.transform * grip
	var center := hand - Vector2(0, HANDLE_GRIP_Y * LAMP_BODY_SCALE)
	lamp.set_visual_offset(center - lamp.position)


## 腰间铃铛抖动：平时随步伐轻微晃动，进入暗区转为剧烈抖动
func _shake_bell(sprinting: bool, moving: bool, delta: float) -> void:
	if in_dark:
		_shake_bell_dark(delta)
		return

	if not moving:
		_bell_phase = 0.0
		_reset_bell()
		return

	_bell_phase += delta * (BELL_HZ_IDLE_SPRINT if sprinting else BELL_HZ_IDLE_WALK)
	var sway := sin(_bell_phase)
	_bell.position = _bell_rest() + Vector2(sway * BELL_SHAKE_IDLE, absf(sway) * BELL_SHAKE_IDLE * 0.6)
	_bell.rotation = sway * 0.10
	_clapper.position = _bell.position + Vector2(sway * 0.375, 3)
	_clapper.rotation = sway * 0.25


## 暗区剧烈抖动：双频叠加制造不规则颤动，铃舌与铃身反相甩动。
## 与移动状态无关——站着不动也抖，表示威胁来自环境而非步伐。
func _shake_bell_dark(delta: float) -> void:
	_bell_phase += delta * BELL_HZ_DARK
	var swing := sin(_bell_phase) * 0.72 + sin(_bell_phase * 1.9) * 0.28
	_bell.position = _bell_rest() + Vector2(swing * BELL_SHAKE_DARK, absf(swing) * BELL_SHAKE_DARK * 0.9)
	_bell.rotation = swing * 0.9
	_clapper.position = _bell.position + Vector2(-swing * BELL_SHAKE_DARK * 0.9, 3.75)
	_clapper.rotation = -swing * 1.5


func _reset_bell() -> void:
	_bell.position = _bell_rest()
	_bell.rotation = 0.0
	_clapper.position = _bell_rest() + Vector2(0, 3)
	_clapper.rotation = 0.0
