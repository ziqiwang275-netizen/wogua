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
var lead_bonus := 0.0  ## 魂变轻后的牵引加成（交付遗物 / 满足执念），由 Level 累加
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

const FLOAT_BASE_Y := -72.0  ## 悬浮基准高度（相对魂的落点，即地面）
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
@onready var _core: Polygon2D = $Visual/Core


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


## 灯是否还在地面高度。魂不会跳：人提灯上了高处（灯离地）时牵引失效，
## 魂冻结在原地、掉队计时照走 —— 这就是「高处只有 3 秒」的来源。
func lamp_grounded() -> bool:
	if _lamp == null:
		return true
	return absf(_lamp.base_y - global_position.y) <= GameConfig.LEAD_GROUND_TOL


func current_lead() -> float:
	if _lamp == null:
		return 0.0
	return GameConfig.lead_radius(_lamp.oil) * lead_scale + lead_bonus


func _physics_process(delta: float) -> void:
	if _lamp == null or state == State.DISPERSE:
		return

	var lead := current_lead()
	var d := distance_to_lamp()
	## 出圈有两个来源：水平距离超了牵引半径；或灯离地（人在高处 / 灯被放在平台上）。
	## 两者后果相同 —— 魂冻结、掉队计时照走，3 秒到点一样散。
	var out := d > lead or not lamp_grounded()

	# 距离超过牵引半径即掉队；暗区不改判定量，只让魂走得更慢（见下方速度选择）
	if out:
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
func _process(delta: float) -> void:
	_animate(delta)
	if state == State.DISPERSE:
		modulate.a = maxf(0.0, modulate.a - delta * 0.9)
		_rise += 26.0 * delta


## 上下浮动 + 轻微左右摆 + 拖行时魂火后倾 + 光晕呼吸；掉队时加速、转暖、微涨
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
## anchor_x >= 0 时以它为基准（灯被放在地上时，铃在人身上：魂被拽回人身边，而不是拽回灯边）
func recall(facing: float, anchor_x: float = -1.0) -> void:
	if _lamp == null:
		return
	if lure_x >= 0.0 and absf(global_position.x - lure_x) <= lure_radius:
		lure_x = -1.0
	send_x = -1.0
	# 落点必须在牵引半径「里面」：低油时 lead 可能小于 D_RECALL(48)，
	# 那样摇铃反而把魂放到圈外、当场判掉队（实测油 < 26 时铃彻底失效）。留 12 px 余量。
	var back := minf(GameConfig.D_RECALL, maxf(12.0, current_lead() - 12.0))
	var base_x := _lamp.global_position.x if anchor_x < 0.0 else anchor_x
	global_position.x = base_x - facing * back
	t_lost = 0.0
	held = false
	_set_state(State.RECALL)


## 敲门：魂穿门消失（离场、不可见），位置落在门内，等待摇铃
func capture_into_house(house_x: float) -> void:
	captured = true
	visible = false
	global_position.x = house_x
	t_lost = 0.0
	lure_x = -1.0


## 摇铃召回：从屋里出来（重新可见），由 Level 随即调 recall() 归位并扣油
func release_from_house() -> void:
	captured = false
	visible = true


## 复活：魂散后回到篝火时调用。状态、计时、淡出与上飘全部复位。
func revive() -> void:
	state = State.FOLLOW
	t_lost = 0.0
	held = false
	captured = false
	visible = true
	send_x = -1.0
	lure_x = -1.0
	pulling = false
	_rise = 0.0
	modulate.a = 1.0
	_set_state(State.FOLLOW)


func _set_state(next: State) -> void:
	if next == state:
		return
	var prev := state
	state = next
	state_changed.emit(prev, next)
