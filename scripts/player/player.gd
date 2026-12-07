extends CharacterBody2D
class_name Player
## 玩家（FR-01）：慢走 / 走 / 停 / 冲刺四档，速度全部来自 GameConfig，无体力（决策 C）。
## 慢走（P18）是为了让暗区里存在「与魂同速」的一档——只有走与冲时，玩家做不出「陪魂走」。
## 摇铃只发信号，扣油与归位由 Level 协调——避免 Player 同时持有魂魄与灯的引用。
##
## 视觉（2026-11-29，D06 v0.4.1）：改用 player_walk 8 帧贴图。96×96 A px 画布、脚底锚点 (48,79)、
## 按 1 A px = 4 W px 接入（Visual.scale = 4，可见高 61 A px → 244 W px）。
## 肢体摆动由贴图承担，脚本只负责：步幅对齐的播放速率、躯干起伏、被追前倾、镜像与腰间铃抖。

signal bell_used          ## 短按铃：瞬移召魂（Level 扣 OIL_BELL）
signal bell_hold_started  ## 按住铃转为「收铃」：魂被拽向灯，持续耗油
signal interact_pressed   ## 交互键（E）：上供 / 遣魂 / 点烛台 / 点篝火
signal lamp_pressed       ## 放灯 / 提灯（F）：由 Level 判定当前是放还是提
signal landed             ## 跳跃落地：Level 据此判定「出声」（碎瓦 / 槐树禁忌 / 软落点）

## ---- 贴图接入参数（D06 v0.4.1 §4.2 / §11.1）----
const STRIDE_W := 66.0          ## 一个行走循环的世界步程（W px）
const WALK_FRAMES := 8          ## 行走循环帧数
const ANIM_BASE_FPS := 13.3333  ## SpriteFrames 中 walk 的基准帧率（对应 110 W px/s）
const ANIM_WALK := &"walk"
const ANIM_IDLE := &"idle"

const BELL_REST := Vector2(-30, -96)  ## 腰间铃铛静止位置（贴图接入后重新对腰）
## 提灯相对脚底锚点的静止位置（清单 §4.1 试挂点 (55,51) → 相对 (48,79) 为 (7,28) A px）
const LAMP_REST := Vector2(28, -86)
## 灯体放大倍数：贴图接入后人物 61 A px（244 W px），原灯体按 165 W px 身高制作，
## 按 244/165 补回「灯 / 人」的原有视觉比例。只放大视觉分件 Body，光照与锥体不缩放。
const LAMP_SCALE := 1.45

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
## 是否在溪水中（由 Level 每帧写入，§9.49）：涉水强制降到 V_SLOW，冲刺失效
var in_water := false
## 是否被拦路鬼逼近（由 Level 每帧写入）：真时身体前倾，表现"被追"
var threat := false

const BREATH_BOB := 3.0   ## 停步呼吸的上下幅度（px，随贴图放大）
const BREATH_HZ := 1.4    ## 呼吸频率（Hz）
const LEAN_RAD := 0.10    ## 被追时的前倾角度（rad）

## 三档步态 [躯干起伏px, 前倾rad]。肢体摆动已由 8 帧贴图承担，此处只管躯干
const GAIT_SLOW := [1.6, 0.01]
const GAIT_WALK := [3.6, 0.03]
const GAIT_SPRINT := [6.4, 0.12]

var _breath := 0.0
var _gait_blend := 0.0   ## 0=停 / 1=全速，平滑过渡避免起步跳帧

@onready var _visual: AnimatedSprite2D = $Visual

@onready var lamp: Lamp = $Lamp
@onready var _bell: Polygon2D = $Bell
@onready var _clapper: Polygon2D = $BellClapper

var _bell_phase := 0.0
var holding_bell := false   ## 是否正在「收铃」（按住铃超过 BELL_HOLD_TIME）
var _bell_down := false
var _bell_held_time := 0.0

## --- 跳跃（2026-12-07，D08 §2.4）---
var _coyote := 0.0          ## 离地后仍可起跳的剩余时间
var _jump_buffer := 0.0     ## 提前按跳的缓冲剩余时间
var _jumping := false       ## 上升中且未松手（可变跳高用）
var _land_stun := 0.0       ## 落地硬直剩余时间
var _was_on_floor := true
var airborne := false       ## 是否在空中（表现与灯离地判定用）
## 抓握中（按住 K / 鼠标右键抓住箱子）：移动降到 PUSH_SPEED，由 Level 同步推拉箱子
var grabbing := false


func _ready() -> void:
	# 贴图接入后人物变高：灯体按同一比例放大，保持原有「灯 / 人」的视觉比例。
	# 只动 Body（壳、盖、流苏），Light 与 Cone 保持原尺寸——光照半径与锥体判定不受影响。
	var lamp_body := lamp.get_node_or_null("Body")
	if lamp_body:
		lamp_body.scale = Vector2(LAMP_SCALE, LAMP_SCALE)
	_apply_side(facing_dir)


## 灯与铃整体随朝向换边：朝右时灯在右手、铃在左腰后；朝左时全部镜像。
## 只改位置符号，不碰贴图 flip 与光锥方向（锥由 Lamp.set_facing 处理）。
## 灯被放在地上时（placed）不改位置：它已经脱离玩家，位置由 Lamp 自己持有。
func _apply_side(dir: float) -> void:
	if lamp.placed:
		return
	var f := -1.0 if dir < 0.0 else 1.0
	lamp.position = Vector2(LAMP_REST.x * f, LAMP_REST.y)


## 提灯后把灯复位到手上（Level 在 pickup / 复活 / 过门后调用）
func restore_lamp() -> void:
	_apply_side(facing_dir)
	lamp.set_facing(facing_dir)


## 灯的「落脚高度」：在手时就是脚底 y。魂用它判断灯是否还在地面高度
func _update_lamp_base() -> void:
	if not lamp.placed:
		lamp.base_y = global_position.y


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
	if grabbing:
		speed = GameConfig.PUSH_SPEED  # 抓着箱子：推拉同速，不吃冲刺也不吃慢走

	# --- 跳跃（2026-12-07）：重力始终施加，靠 move_and_slide 落地 ---
	var on_floor := is_on_floor()
	airborne = not on_floor
	if not on_floor:
		speed *= GameConfig.AIR_SPEED_SCALE   # 空中不能加速到冲刺
	if _land_stun > 0.0:
		_land_stun -= delta
		speed *= 0.35                        # 落地硬直：几乎走不动
	velocity.x = dir * speed
	velocity.y += GameConfig.GRAVITY * delta

	if on_floor:
		_coyote = GameConfig.COYOTE
	else:
		_coyote = maxf(_coyote - delta, 0.0)

	if Input.is_action_just_pressed("jump"):
		_jump_buffer = GameConfig.JUMP_BUFFER
	else:
		_jump_buffer = maxf(_jump_buffer - delta, 0.0)

	if _jump_buffer > 0.0 and _coyote > 0.0 and _land_stun <= 0.0:
		velocity.y = GameConfig.JUMP_V
		_jump_buffer = 0.0
		_coyote = 0.0
		_jumping = true

	# 可变跳高：上升途中松手就把上升速度截断一次
	if _jumping and velocity.y < 0.0 and not Input.is_action_pressed("jump"):
		velocity.y *= GameConfig.JUMP_CUT
		_jumping = false
	if velocity.y >= 0.0:
		_jumping = false

	move_and_slide()

	# 落地：发信号（Level 判定出声），并进入硬直
	var now_floor := is_on_floor()
	if now_floor and not _was_on_floor:
		_land_stun = GameConfig.LAND_STUN_SPRINT if sprinting else GameConfig.LAND_STUN_WALK
		landed.emit()
	_was_on_floor = now_floor
	airborne = not now_floor

	# 灯的「落脚高度」：在手时就是脚底 y。魂用它判断灯是否还在地面高度
	_update_lamp_base()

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
	elif event.is_action_released("bell"):
		# 短按才是摇铃；长按已转成「收铃」，松手不再补一次急召
		if _bell_down and not holding_bell:
			bell_used.emit()
		_bell_down = false
		holding_bell = false
	elif event.is_action_pressed("interact"):
		interact_pressed.emit()
	elif event.is_action_pressed("lamp"):
		lamp_pressed.emit()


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

	# 播放：走用 8 帧循环，静止回 idle（单帧，待机帧未交付前复用 walk_00）
	if moving:
		if _visual.animation != ANIM_WALK:
			_visual.play(ANIM_WALK)
		var fps := absf(velocity.x) / STRIDE_W * float(WALK_FRAMES)
		_visual.speed_scale = fps / ANIM_BASE_FPS
	else:
		if _visual.animation != ANIM_IDLE:
			_visual.play(ANIM_IDLE)
		_visual.speed_scale = 1.0

	# 停步呼吸（走动时淡出）：躯干上下轻微起伏
	if not moving:
		_breath += delta * TAU * BREATH_HZ
	else:
		_breath = 0.0
	var breath_bob := sin(_breath) * BREATH_BOB * (1.0 - gait)

	# 走动起伏：相位直接取当前帧，起伏与脚步天然同步。双脚并拢（帧 0 / 4）时重心最高，
	# 跨步最大时最低——与原程序化步态的相位关系保持一致。
	var bob_phase := TAU * float(_visual.frame) / float(WALK_FRAMES)
	var walk_bob := (1.0 - absf(sin(bob_phase))) * bob_amp * gait
	var body_bob := breath_bob + walk_bob

	## 左右重心：走动随帧摆；停步时另起一条更慢的呼吸级微移，站着不会像钉在地上
	var idle_sway := sin(_breath * 0.37) * 1.2 * (1.0 - gait)
	var body_sway := sin(bob_phase) * 1.8 * gait + idle_sway

	var tilt := (LEAN_RAD if threat else 0.0) + lean_amp * gait
	var body_rot := tilt * facing_dir

	_visual.position = Vector2(body_sway, body_bob)
	_visual.rotation = body_rot
	_visual.flip_h = facing_dir < 0.0

	# 铃与铃舌是 Player 的直接子节点，不随 Visual 变换；这里把躯干位移与倾角映射过去，
	# 腰带才不会脱开。_shake_bell 每帧从 BELL_REST 重算基准位置。
	_bell.position = Vector2(body_sway, body_bob) + _bell.position.rotated(body_rot)
	_bell.rotation += body_rot
	_clapper.position = Vector2(body_sway, body_bob) + _clapper.position.rotated(body_rot)
	_clapper.rotation += body_rot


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
	_clapper.position = _bell.position + Vector2(sway * 0.5, 4)
	_clapper.rotation = sway * 0.25


## 暗区剧烈抖动：双频叠加制造不规则颤动，铃舌与铃身反相甩动。
## 与移动状态无关——站着不动也抖，表示威胁来自环境而非步伐。
func _shake_bell_dark(delta: float) -> void:
	_bell_phase += delta * BELL_HZ_DARK
	var swing := sin(_bell_phase) * 0.72 + sin(_bell_phase * 1.9) * 0.28
	_bell.position = _bell_rest() + Vector2(swing * BELL_SHAKE_DARK, absf(swing) * BELL_SHAKE_DARK * 0.9)
	_bell.rotation = swing * 0.9
	_clapper.position = _bell.position + Vector2(-swing * BELL_SHAKE_DARK * 0.9, 5)
	_clapper.rotation = -swing * 1.5


func _reset_bell() -> void:
	_bell.position = _bell_rest()
	_bell.rotation = 0.0
	_clapper.position = _bell_rest() + Vector2(0, 4)
	_clapper.rotation = 0.0
