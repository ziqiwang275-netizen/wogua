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
## 幻境（怨念满时显现的「来时路」）：魂被往身后引，走到该点即停，摇铃才唤得回
var illusion_x := -1.0
## 收铃：玩家按住铃时由 Level 每帧写入。真时魂以 BELL_PULL_SPEED 被拽向灯
var pulling := false

var _lamp: Lamp = null


func setup(lamp: Lamp) -> void:
	_lamp = lamp


## 被纸人抱住 / 松手，由 PaperMan 写入
func set_held(value: bool) -> void:
	held = value


## 幻境：把魂引向 target_x；传 < 0 表示幻境散去
func set_illusion(target_x: float) -> void:
	illusion_x = target_x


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
		# 掉队后原地不动（C01）；唯一例外是玩家「收铃」时被硬拽回来，且计时照走
		if not pulling:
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

	# 收铃（按住铃）：绳子收紧，把魂硬拽向灯。压过光吸与幻境，但压不过被抱住/被收进屋
	if pulling:
		var to_lamp := _lamp.global_position.x - global_position.x
		if absf(to_lamp) > GameConfig.FOLLOW_STOP:
			global_position.x += signf(to_lamp) * GameConfig.BELL_PULL_SPEED * delta
		return

	# 门缝的光：魂朝门移动并停在门口，不肯跟灯
	if lure_x >= 0.0 and absf(global_position.x - lure_x) <= lure_radius:
		var to_lure := lure_x - global_position.x
		if absf(to_lure) > 6.0:
			var lure_speed := GameConfig.DARK_SOUL_SPEED if in_dark else GameConfig.V_SOUL
			global_position.x += signf(to_lure) * lure_speed * delta
		return

	# 幻境·来时路：魂被已走过的路引向身后，走到该点即停（不是无限回溯）
	if illusion_x >= 0.0:
		var to_illusion := illusion_x - global_position.x
		if absf(to_illusion) > 6.0:
			var pull_speed := GameConfig.DARK_SOUL_SPEED if in_dark else GameConfig.V_SOUL
			global_position.x += signf(to_illusion) * pull_speed * delta
		return

	if d > GameConfig.FOLLOW_STOP:
		var speed := GameConfig.DARK_SOUL_SPEED if in_dark else GameConfig.V_SOUL
		var dir := signf(_lamp.global_position.x - global_position.x)
		global_position.x += dir * speed * delta


## 离散后的观察窗口：魂淡出并上飘，让玩家看见「它是怎么没的」
func _process(delta: float) -> void:
	if state != State.DISPERSE:
		return
	modulate.a = maxf(0.0, modulate.a - delta * 0.9)
	position.y -= 26.0 * delta


## 摇铃归位：落到灯身后 D_RECALL 处，清零计时，进入一帧过渡态
## 只有「魂正被这束光吸住」时，铃响才驱散它——暗区等别处的摇铃不该关掉屋子的光
## 幻境不同：铃就是「唤回」本身，魂一旦被叫回，来时路对它的牵引即断（无需判位置）
func recall(facing: float) -> void:
	if _lamp == null:
		return
	if lure_x >= 0.0 and absf(global_position.x - lure_x) <= lure_radius:
		lure_x = -1.0
	illusion_x = -1.0
	global_position.x = _lamp.global_position.x - facing * GameConfig.D_RECALL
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


func _set_state(next: State) -> void:
	if next == state:
		return
	var prev := state
	state = next
	state_changed.emit(prev, next)
