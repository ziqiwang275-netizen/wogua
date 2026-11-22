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
## 是否在溪水中（由 Level 每帧写入，§9.49）：涉水强制降到 V_SLOW，冲刺失效
var in_water := false
## 是否被拦路鬼逼近（由 Level 每帧写入）：真时身体前倾，表现"被追"
var threat := false

const BREATH_BOB := 2.0   ## 停步呼吸的上下幅度（px）
const BREATH_HZ := 1.4    ## 呼吸频率（Hz）
const LEAN_RAD := 0.10    ## 被追时的前倾角度（rad）

## 三档步态 [步态Hz, 腿摆幅rad, 袖摆幅rad, 起伏px, 前倾rad]（2026-11-19：纯表现）
const GAIT_SLOW := [1.6, 0.20, 0.12, 1.5, 0.01]
const GAIT_WALK := [2.4, 0.35, 0.22, 3.0, 0.03]
const GAIT_SPRINT := [3.8, 0.55, 0.35, 5.0, 0.12]

## 四肢关节在 Body 局部坐标里的位置（部件 polygon 用绝对坐标、position=0）
const HIP_L := Vector2(-10.0, -48.0)
const HIP_R := Vector2(10.0, -48.0)
const SHOULDER_L := Vector2(-18.0, -112.0)
const SHOULDER_R := Vector2(18.0, -112.0)
const NECK := Vector2(0.0, -122.0)  ## 头部旋转枢轴，绕原点转会画出大弧
const TOPKNOT_ROOT := Vector2(0.0, -157.0)  ## 发髻根部枢轴
const EYE_CENTER_Y := -136.5        ## 眨眼缩放的补偿中心，避免眼睛被 scale 拉到胸口

var _breath := 0.0
var _gait_phase := 0.0
var _gait_blend := 0.0   ## 0=停 / 1=全速，平滑过渡避免起步跳帧
var _blink_t := 0.0
var _next_blink := 2.5

@onready var _body: Polygon2D = $Body
@onready var _head: Polygon2D = $Head
@onready var _sleeve_l: Polygon2D = $Body/SleeveL
@onready var _sleeve_r: Polygon2D = $Body/SleeveR
@onready var _leg_l: Polygon2D = $Body/LegL
@onready var _leg_r: Polygon2D = $Body/LegR
@onready var _shoe_l: Polygon2D = $Body/ShoeL
@onready var _shoe_r: Polygon2D = $Body/ShoeR
@onready var _eye_l: Polygon2D = $Head/EyeL
@onready var _eye_r: Polygon2D = $Head/EyeR
@onready var _topknot: Polygon2D = $Head/Topknot

@onready var lamp: Lamp = $Lamp
@onready var _bell: Polygon2D = $Bell
@onready var _clapper: Polygon2D = $BellClapper

var _bell_phase := 0.0
var holding_bell := false   ## 是否正在「收铃」（按住铃超过 BELL_HOLD_TIME）
var _bell_down := false
var _bell_held_time := 0.0
var _step_idx := 0          ## 已落脚的半周期序号：相位过 π 的整数倍即为一步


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
		facing_dir = signf(dir)
		lamp.set_facing(facing_dir)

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


## 按住判定：超过 BELL_HOLD_TIME 由「准备摇铃」转为「收铃」
func _process(delta: float) -> void:
	if not _bell_down or holding_bell:
		return
	_bell_held_time += delta
	if _bell_held_time >= GameConfig.BELL_HOLD_TIME:
		holding_bell = true
		bell_hold_started.emit()


## 身体表现（2026-11-19 重做）：程序化步态 + 呼吸 + 眨眼 + 被追前倾，全部是 Polygon2D transform。
## 三档步态共用一套相位，靠频率/幅度区分；以实际速度（velocity）判定移动，撞墙不会原地踏步。
func _animate_body(slow: bool, sprinting: bool, moving: bool, delta: float) -> void:
	var tier: Array = GAIT_SPRINT if sprinting else (GAIT_SLOW if slow else GAIT_WALK)
	var hz: float = tier[0]
	var leg_amp: float = tier[1]
	var sleeve_amp: float = tier[2]
	var bob_amp: float = tier[3]
	var lean_amp: float = tier[4]

	# 步态相位与混合：停下时相位不前进，blend 平滑涨跌避免切换档位跳帧
	if moving:
		_gait_phase += delta * TAU * hz
	_gait_blend = lerpf(_gait_blend, 1.0 if moving else 0.0, clampf(delta * 9.0, 0.0, 1.0))

	# 脚步（2026-11-22）：每半个步态周期落一次脚。相位只在 moving 时前进，
	# 所以停下不会有残留空步；档位靠音量与音高区分，涉水换一条更湿的素材。
	# 落点在「跨步最大」处（相位 +π/2 后取整），与腿摆到最前的画面对齐。
	if moving:
		var step_idx := int((_gait_phase + PI * 0.5) / PI)
		if step_idx != _step_idx:
			_step_idx = step_idx
			_play_step(slow, sprinting)
	var gait := _gait_blend
	var phase := _gait_phase
	var stride := sin(phase)            ## 左腿相位
	var counter_stride := -stride       ## 右腿反相

	# 停步呼吸（走动时淡出）：躯干上下轻微起伏
	if not moving:
		_breath += delta * TAU * BREATH_HZ
	else:
		_breath = 0.0
	var breath_bob := sin(_breath) * BREATH_BOB * (1.0 - gait)

	# 躯干：走动时随步频上下颠簸。相位要反着来——腿并拢（sin=0）时重心最高，
	# 跨步最大（|sin|=1）时重心最低；原来写成正相，跨步时往上弹，像在飘。
	var walk_bob := (1.0 - absf(sin(phase))) * bob_amp * gait
	var body_bob := breath_bob + walk_bob
	## 左右重心：走动随步频摆；停步时另起一条更慢的呼吸级微移，站着不会像钉在地上
	var idle_sway := sin(_breath * 0.37) * 0.9 * (1.0 - gait)
	var body_sway := sin(phase) * 1.2 * gait + idle_sway
	var tilt := (LEAN_RAD if threat else 0.0) + lean_amp * gait
	var body_rot := tilt * facing_dir
	_body.position = Vector2(body_sway, body_bob)
	_body.rotation = body_rot

	# 四肢绕各自关节摆动：腿前后甩，袖子与对侧腿同相（走路时手臂与腿反向）
	var leg_l_angle := stride * leg_amp * gait
	var leg_r_angle := counter_stride * leg_amp * gait
	_pivot_rotate(_leg_l, HIP_L, leg_l_angle)
	_pivot_rotate(_leg_r, HIP_R, leg_r_angle)
	# 鞋与对应腿共用髋关节、同角度旋转——保证脚始终贴合腿末端，像素风下不会脱节
	_pivot_rotate(_shoe_l, HIP_L, leg_l_angle)
	_pivot_rotate(_shoe_r, HIP_R, leg_r_angle)
	# 袖子：与同侧腿反相（左袖配右腿），加一点点常态摆动即使停步也不是死物
	var sleeve_l_angle := counter_stride * sleeve_amp * gait + sin(_breath) * 0.02
	var sleeve_r_angle := stride * sleeve_amp * gait - sin(_breath) * 0.02
	_pivot_rotate(_sleeve_l, SHOULDER_L, sleeve_l_angle)
	_pivot_rotate(_sleeve_r, SHOULDER_R, sleeve_r_angle)

	# 头部：先完全跟随躯干的位移与倾斜（否则身体一倾，肩颈错开就是"头身分离"），
	# 再叠加绕颈的自身微摆（反向抵消一部分前倾，视线求稳）。
	# 变换链：p = Body.pos + R(body_rot)·(NECK + R(head_local)·(v−NECK))，展平到 Head 的 position/rotation。
	var head_local := -tilt * 0.35 * facing_dir + sin(_breath) * 0.015
	var head_rot := body_rot + head_local
	_head.rotation = head_rot
	_head.position = Vector2(body_sway, body_bob) + NECK.rotated(body_rot) - NECK.rotated(head_rot)

	# 发髻随步态轻微甩动（绕发髻根部，不去绕脚底原点）
	_pivot_rotate(_topknot, TOPKNOT_ROOT, sin(phase - 0.6) * 0.05 * gait + sin(_breath) * 0.02)

	# 眨眼：随机间隔闭眼，纵向压缩并补偿中心，避免眼睛被拉到胸口
	_blink_t += delta
	if _blink_t >= _next_blink:
		_blink_t = 0.0
		_next_blink = randf_range(2.2, 5.5)
	var blink := 0.0
	if _blink_t < 0.13:
		blink = 1.0 - absf((_blink_t - 0.065) / 0.065)
	var eye_sy := 1.0 - 0.85 * blink
	_eye_l.scale.y = eye_sy
	_eye_r.scale.y = eye_sy
	_eye_l.position.y = EYE_CENTER_Y * (1.0 - eye_sy)
	_eye_r.position.y = EYE_CENTER_Y * (1.0 - eye_sy)

	# 铃与铃舌也是 Player 的直接子节点，不会自动继承 Body 变换；_shake_bell 每帧从
	# BELL_REST 重算，所以这里把它算出的"Body 局部位置"映射到 Player 坐标，腰带才不会脱开。
	_bell.position = Vector2(body_sway, body_bob) + _bell.position.rotated(body_rot)
	_bell.rotation += body_rot
	_clapper.position = Vector2(body_sway, body_bob) + _clapper.position.rotated(body_rot)
	_clapper.rotation += body_rot


## 让部件绕自身某个关节旋转：把 polygon 顶点平移到关节在原点，再靠 position 放回关节处。
## 因 tscn 里部件 polygon 用 Body 绝对坐标、position=0，这里用 position 补偿出枢轴效果，不改任何顶点。
func _pivot_rotate(node: Node2D, joint: Vector2, angle: float) -> void:
	node.rotation = angle
	node.position = joint - joint.rotated(angle)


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


## 脚步音：慢走最轻、走居中、冲刺最重；涉水换成水花。
## 音高做 ±5% 随机，否则同一条素材连播像打字机。
## 声音是「重步/轻步」唯一能听出来的地方——碎瓦判定的听觉预演全在这里。
func _play_step(slow: bool, sprinting: bool) -> void:
	if in_water:
		Sfx.play("step_water", -9.0, randf_range(0.92, 1.06))
		return
	var db := -9.0
	if sprinting:
		db = -4.0
	elif slow:
		db = -14.0
	Sfx.play("step", db, randf_range(0.94, 1.05))
