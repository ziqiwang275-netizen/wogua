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

## 亮灯的屋子（用户指令）：门缝的光会把魂吸住。
## lure_x < 0 表示无吸引点；摇铃召回后自动清空，一间屋子只吸一次。
var lure_x := -1.0
var lure_radius := 0.0
## 被屋子收走：离场（不可见）、原地不动，摇铃才回来；掉队计时照走
var captured := false
## 被纸人抱住：不移动，但距离判定照走（2 秒内不解开就危险）
var held := false
## 收铃：玩家按住铃时由 Level 每帧写入。真时魂以 BELL_PULL_SPEED 被拽向灯
var pulling := false
## 遣魂（断桥机括）：target_x >= 0 表示魂正被遣往该点，途中不听牵引、走到即停。
## 摇铃召回会清空它（铃＝叫它回来），因此「遣到一半摇铃」是合法的取消。
var send_x := -1.0

const FLOAT_BASE_Y := -36.0  ## 悬浮基准高度（相对魂的落点，即地面）
const FLOAT_BOB := 4.0       ## 上下浮动幅度（px）
const FLOAT_HZ := 1.1        ## 浮动频率（Hz）
const FLOAT_SWAY := 1.8      ## 左右摆幅（px）
const LEAN_MAX := 0.20       ## 被拖行时魂火后倾的最大角（rad）
const FLOAT_BACK := 40.0     ## 往「远离灯的一侧」再推开的距离（px）：避免被玩家本体挡住

var _lamp: Lamp = null
var _phase := 0.0
var _rise := 0.0      ## 离散时上飘的累计位移
var _last_x := 0.0

@onready var _visual: Node2D = $Visual
@onready var _halo: Polygon2D = $Visual/Halo
const DRAG_SKIN := preload("res://assets/art/cemetery/soul_drag_contact.png")
const FLOAT_SKIN := preload("res://assets/art/common/soul_float.png")
const STRAGGLE_SKIN := preload("res://assets/art/common/soul_straggle_sheet.png")
const RECALL_SKIN := preload("res://assets/art/common/soul_recall_sheet.png")
const STRAGGLE_FRAME_TIME := 0.18
const RECALL_FRAME_TIME := 0.125
var _recall_visual_left := 0.0
var _recall_facing := 1.0
var _grip_socket: Marker2D
var _grip_offset := Vector2.ZERO
var _grip_start := Vector2.ZERO
var _grip_in := 0.0
var _grip_out := 0.0
var _drag_pose_left := 0.0
@onready var _core: Sprite2D = $Visual/Core


func _ready() -> void:
	_last_x = global_position.x


func setup(lamp: Lamp) -> void:
	_lamp = lamp


## 被纸人抱住 / 松手，由 PaperMan 写入
func set_held(value: bool) -> void:
	held = value


## 遣魂：把魂送到 target_x 去够机括；传 < 0 表示取消（= 它回来了）
func send_to(target_x: float) -> void:
	send_x = target_x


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
		# 掉队后原地不动（C01）。两个例外：玩家「收铃」时被硬拽回来、被「遣」去够机括；
		# 两者都只是允许移动，掉队计时照走——3 秒到点一样会散
		if not pulling and send_x < 0.0:
			return
	else:
		# 回到牵引范围内：清零计时，并向灯靠拢
		t_lost = 0.0
		if state == State.STRAGGLE or state == State.RECALL:
			_set_state(State.FOLLOW)

	# 被收进屋子：原地不动，等摇铃（位置留在门内，距离判定照走）
	if captured:
		return

	# 被纸人抱住：不跟灯，摇铃才能挣脱（距离判定照走，2 秒内不解开就开始掉队）
	if held:
		return

	# 收铃（按住铃）：绳子收紧，把魂硬拽向灯。压过光吸，但压不过被抱住/被收进屋
	if pulling:
		var to_lamp := _lamp.global_position.x - global_position.x
		if absf(to_lamp) > GameConfig.FOLLOW_STOP:
			global_position.x += signf(to_lamp) * GameConfig.BELL_PULL_SPEED * delta
		return

	# 遣魂：以 SOUL_SEND_SPEED 直线飘向机括，走到即停（停下等玩家摇铃或等它自己散）
	if send_x >= 0.0:
		var to_send := send_x - global_position.x
		if absf(to_send) > 4.0:
			global_position.x += signf(to_send) * GameConfig.SOUL_SEND_SPEED * delta
		return

	# 门缝的光：魂朝门移动并停在门口，不肯跟灯
	if lure_x >= 0.0 and absf(global_position.x - lure_x) <= lure_radius:
		var to_lure := lure_x - global_position.x
		if absf(to_lure) > 6.0:
			var lure_speed := GameConfig.DARK_SOUL_SPEED if in_dark else GameConfig.V_SOUL
			global_position.x += signf(to_lure) * lure_speed * delta
		return

	if d > GameConfig.FOLLOW_STOP:
		var speed := GameConfig.DARK_SOUL_SPEED if in_dark else GameConfig.V_SOUL
		var dir := signf(_lamp.global_position.x - global_position.x)
		global_position.x += dir * speed * delta


## 漂浮表现 + 离散后的观察窗口。
## 所有形变只写在 Visual 子节点上，判定用的 global_position 一律不动。
## 夹持只驱动 Visual。魂的根节点继续负责拖距、离灯和掉队判定。
func _begin_grip(socket: Marker2D, offset: Vector2) -> void:
	_recall_visual_left = 0.0
	_grip_socket = socket
	_grip_offset = offset
	_grip_start = _visual.global_position
	_grip_in = 0.0
	_grip_out = 0.0


func show_paper_contact(socket: Marker2D) -> void:
	_cancel_contact()
	_begin_grip(socket, Vector2(0, 20))


func show_kappa_contact(palm: Marker2D) -> void:
	_cancel_contact()
	_begin_grip(palm, Vector2.ZERO)


func end_grip(socket: Marker2D) -> void:
	if socket != _grip_socket:
		return
	_grip_start = _visual.global_position
	_grip_socket = null
	_grip_out = 1.0


func show_drag_contact(direction: float, socket: Marker2D = null) -> void:
	_drag_pose_left = 0.36
	_recall_visual_left = 0.0
	_core.hframes = 1
	_core.texture = DRAG_SKIN
	_core.offset = Vector2(-32, -56)
	_core.scale = Vector2(1.6, 1.6)
	_core.flip_h = direction < 0.0
	if socket != null:
		_begin_grip(socket, Vector2(27, 24))
		# 拖距在这一物理帧一次结算，受牵衣角也在这一帧扣住鬼手。
		_grip_in = 1.0
		_visual.global_position = socket.to_global(_grip_offset)


func _restore_float_skin() -> void:
	_core.hframes = 1
	_core.texture = FLOAT_SKIN
	_core.offset = Vector2(-16, -28)
	_core.scale = Vector2(3.2, 3.2)
	_core.flip_h = false


func _process(delta: float) -> void:
	if _drag_pose_left > 0.0:
		_drag_pose_left -= delta
		if _drag_pose_left <= 0.0:
			_restore_float_skin()
	_update_feedback_skin(delta)
	_animate(delta)
	if state == State.DISPERSE:
		modulate.a = maxf(0.0, modulate.a - delta * 0.9)
		_rise += 26.0 * delta


## 上下浮动 + 轻微左右摆 + 拖行时魂火后倾 + 光晕呼吸；掉队时加速、转暖、微涨
func _update_feedback_skin(delta: float) -> void:
	if state == State.DISPERSE or _drag_pose_left > 0.0:
		return
	if held or captured or is_instance_valid(_grip_socket):
		_recall_visual_left = 0.0
		if _core.texture != FLOAT_SKIN:
			_restore_float_skin()
	elif state == State.STRAGGLE:
		_recall_visual_left = 0.0
		_core.texture = STRAGGLE_SKIN
		_core.hframes = 2
		_core.frame = int(t_lost / STRAGGLE_FRAME_TIME) % 2
		_core.flip_h = _lamp != null and _lamp.global_position.x < global_position.x
	elif _recall_visual_left > 0.0:
		# 归位判定只占一物理帧，衣摆的收势单独计时。
		_core.texture = RECALL_SKIN
		_core.hframes = 2
		_core.frame = 0 if _recall_visual_left > RECALL_FRAME_TIME else 1
		_core.flip_h = _recall_facing < 0.0
		_recall_visual_left = maxf(0.0, _recall_visual_left - delta)
	elif _core.texture != FLOAT_SKIN:
		_restore_float_skin()


func _animate(delta: float) -> void:
	var straggling := state == State.STRAGGLE
	var rate := 1.7 if straggling else 1.0
	_phase += delta * TAU * FLOAT_HZ * rate
	var bob := sin(_phase) * FLOAT_BOB
	var sway := sin(_phase * 0.62 + 0.7) * FLOAT_SWAY
	# 始终往「离灯更远的一侧」让开，否则贴身跟随时会被玩家本体完全遮住
	var side := 0.0
	if _lamp != null:
		side = signf(global_position.x - _lamp.global_position.x)
	if is_zero_approx(side):
		side = -1.0
	_visual.position = Vector2(side * FLOAT_BACK + sway, FLOAT_BASE_Y + bob - _rise)
	if is_instance_valid(_grip_socket):
		_grip_in = minf(_grip_in + delta / 0.10, 1.0)
		_visual.global_position = _grip_start.lerp(_grip_socket.to_global(_grip_offset), smoothstep(0.0, 1.0, _grip_in))
	elif _grip_out > 0.0:
		_grip_out = maxf(_grip_out - delta / 0.12, 0.0)
		_visual.global_position = _visual.global_position.lerp(_grip_start, smoothstep(0.0, 1.0, _grip_out))

	# 拖行后倾：向右移动时火焰尖向后倒，停下自然回正
	var dx := global_position.x - _last_x
	_last_x = global_position.x
	var vx := dx / maxf(delta, 0.0001)
	var lean := clampf(-vx * 0.0009, -LEAN_MAX, LEAN_MAX)
	_visual.rotation = lerpf(_visual.rotation, lean, 0.12)

	# 光晕呼吸：外扩光比本体慢半拍，读起来像有余温
	_halo.modulate.a = 0.72 + 0.28 * sin(_phase * 0.8 + 1.1)

	# 掉队：芯子转暖并轻微起伏（亮度是本作唯一的非文字掉队线索，D02 §4 M06）
	if straggling:
		_core.modulate = Color(1.0, 0.84, 0.76, 1.0)
		_visual.scale = Vector2.ONE * (1.0 + 0.06 * sin(_phase * 2.0))
	else:
		_core.modulate = Color.WHITE
		_visual.scale = Vector2.ONE


## 摇铃归位：落到灯身后 D_RECALL 处，清零计时，进入一帧过渡态
## 只有「魂正被这束光吸住」时，铃响才驱散它——暗区等别处的摇铃不该关掉屋子的光
func recall(facing: float) -> void:
	if _lamp == null:
		return
	if lure_x >= 0.0 and absf(global_position.x - lure_x) <= lure_radius:
		lure_x = -1.0
	_cancel_contact()
	send_x = -1.0
	# 落点必须在牵引半径「里面」：低油时 lead 可能小于 D_RECALL(48)，
	# 那样摇铃反而把魂放到圈外、当场判掉队（实测油 < 26 时铃彻底失效）。留 12 px 余量。
	var back := minf(GameConfig.D_RECALL, maxf(12.0, current_lead() - 12.0))
	global_position.x = _lamp.global_position.x - facing * back
	t_lost = 0.0
	held = false
	_recall_facing = facing
	_recall_visual_left = 2.0 * RECALL_FRAME_TIME
	_set_state(State.RECALL)


## 敲门：魂穿门消失（离场、不可见），位置落在门内，等待摇铃
func capture_into_house(house_x: float) -> void:
	_cancel_contact()
	captured = true
	visible = false
	global_position.x = house_x
	t_lost = 0.0
	lure_x = -1.0


## 摇铃召回：从屋里出来（重新可见），由 Level 随即调 recall() 归位并扣油
func release_from_house() -> void:
	captured = false
	visible = true


func _set_state(next: State) -> void:
	if next == state:
		return
	var prev := state
	state = next
	if next == State.DISPERSE:
		_core.hide()
		_halo.hide()
		var dissolve := $Visual/Dissolve as AnimatedSprite2D
		dissolve.show()
		dissolve.play(&"disperse")
	state_changed.emit(prev, next)

func _cancel_contact() -> void:
	_grip_socket = null
	_grip_out = 0.0
	if _drag_pose_left > 0.0:
		_drag_pose_left = 0.0
		_restore_float_skin()
