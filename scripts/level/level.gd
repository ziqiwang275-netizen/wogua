extends Node2D
## 关卡装载层（D02 §2.1）：按概念图摆放地标，串联 Player / Soul / Lamp / HUD，
## 并做三件事——暗区判定、摇铃协调、结算归因。地标只做参照，不含交互。

signal run_finished(result: String)

const OFFERING_SCENE := preload("res://scenes/props/offering.tscn")
const PAPER_MAN_SCENE := preload("res://scenes/props/paper_man.tscn")
const RED_CANDLE_SCENE := preload("res://scenes/props/red_candle.tscn")
const ROAD_GHOST_SCENE := preload("res://scenes/props/road_ghost.tscn")

const GROUND_Y := 940.0
const LEVEL_LENGTH := 5400.0
const GOAL_X := 5200.0
## 魂的抵达线：魂跟随时会停在玩家身后 FOLLOW_STOP(24) px，留 6 px 余量
const GOAL_SOUL_X := GOAL_X - 30.0

## 暗区：三处（2026-11-18 重排：A1 教学 / A2 变奏 / C2 门前）。判定区是唯一真源，遮罩由它派生
## y/高度取整屏：判定只关心 x（地面单位 y 固定），视觉上「这片天是黑的」才读得对
var _dark_zones := [
	Rect2(1400.0, 0.0, 500.0, 1080.0),
	Rect2(2950.0, 0.0, 300.0, 1080.0),
	Rect2(4400.0, 0.0, 220.0, 1080.0),
]

# --- 门禁（2026-11-18 重排为两处）：石敢当要 1 份、牌坊要 2 份 ---
## 触发线 = x + 10（撞墙停位约 x + 26），墙 = x + 60
const GATE_DEFS := [
	{"x": 2100.0, "need": 1, "name": "石敢当"},
	{"x": 4500.0, "need": 2, "name": "牌坊"},
]

# --- 祠堂上供：把身上红烛全部上供，按支补灯油 ---
const ANCESTRAL_X := 4000.0
const ANCESTRAL_HALF := 150.0

# --- 拦路鬼：越过触发点后从身后 240 px 出现（重排后只剩一只，第二次「被追」由暗区出口承担）---
const GHOST_TRIGGER_XS := [3300.0]
const GHOST_SPAWN_BACK := 240.0

# --- 槐树禁忌：槐下摇铃 → 闷响 / 转青 / 怨念 / 魂幡 ---
const BANNER_X := 1700.0           ## 魂幡位置（槐树 1650 右侧）

# --- 亮灯的屋子：2026-11-18 停用（与幻境重复）。代码保留，开关在 LIT_HOUSE_ENABLED ---
const LIT_HOUSE_ENABLED := false
const LIT_HOUSE_DOOR_X := 5560.0
const LURE_RADIUS := 180.0
const DOOR_INTERACT_RANGE := 90.0

# --- 牌坊烛台（2026-11-18）：红烛的第二个用途——插烛让这一处暗区不压牵引 ---
const ALTAR_X := 4350.0        ## 烛台位置（入暗之前：点烛再进暗，不嵌进牌坊体内）
const ALTAR_RANGE := 70.0      ## 可插烛的范围

# --- 断桥与机括（2026-11-18 按用户指令）：对岸的门环只有魂够得着 ---
## 玩家被断口挡住，只能「按 E 遣魂」；魂飘过去停留够 SOUL_SEND_DWELL 才认下门环。
## 代价不是油、不是供品，是**魂离灯的那两秒**——掉队计时照走（T_LOST = 3.0）。
const BRIDGE_GAP_FROM := 4720.0     ## 断口左沿（空气墙也在这里）
const BRIDGE_GAP_TO := 4840.0       ## 断口右沿
const BRIDGE_WALL_X := 4720.0       ## 空气墙中心：墙宽 24，玩家半宽 22 → 停在 4686 附近
const BRIDGE_SWITCH_X := 4855.0     ## 对岸门环（魂的目标点），落在右岸桥头上
const BRIDGE_HINT_RANGE := 70.0     ## 站在断口前多远内出「按 E 遣魂」

# --- 暗区碎瓦：挪进 A2，做第二次变奏的调料 ---
const SHARD_FROM := 3000.0
const SHARD_TO := 3140.0

# --- 民俗规则提示：两句口径，每个地标前约 300 px 起提示，离开即收起 ---
## 新增地标时先归到这两句里；归不进去，说明规则还没收敛。
var _rule_zones := [
	{"from": 1100.0, "to": 1900.0, "key": "dark", "text": "暗处　忌出声"},
	{"from": 1900.0, "to": 2230.0, "key": "stone", "text": "神位　宜献供"},
	{"from": 2650.0, "to": 3250.0, "key": "dark2", "text": "暗处　忌出声"},
	{"from": 3700.0, "to": 4320.0, "key": "ancestral", "text": "香火　宜献供"},
	{"from": 4380.0, "to": 4640.0, "key": "dark3", "text": "暗处　忌出声"},
	# 第三句：遣魂是全新的动词类（魂能替你在它够得着的地方办事），不是为了给某个地标开例外
	{"from": 4645.0, "to": 4770.0, "key": "bridge", "text": "断路　宜遣魂"},
]

@onready var player: Player = $Player
@onready var soul: Soul = $Soul
@onready var hud: HUD = $HUD
@onready var result_panel: ResultPanel = $ResultPanel
@onready var _landmarks: Node2D = $Landmarks

var _finished := false
var _sample_accum := 0.0
var _offerings := 0
var _candles := 0
var _hint_key := ""  ## 当前交互提示的种类："gate" / "candle" / "house" / ""（空 = 不显示）
var _rule_key := ""  ## 当前民俗规则提示的种类："dark" / "stone" / "ancestral" / "house" / ""
var _rule_done := {}  ## 已在该地标做过动作的 key：规则提示用一次就够，不再闪回
var _rule_from := 0.0 ## 当前规则提示带（迟滞用）
var _rule_to := 0.0
var _door_knocked := false
var _lure_noticed := false  ## 「魂被光吸住」只提示一次
var _gates: Array = []   ## 每个门禁：{"def": 定义, "wall": 墙节点, "opened": 是否已开}
var _ghost_triggers: Array = []
var _ghosts: Array = []
var _resentment := 0.0     ## 怨念：触犯禁忌 / 被鬼抓 / 被纸人抱住累加，满阈值显现幻境
var _illusion_seen := false ## 幻境每局只显现一次
var _illusion_timer := 0.0
var _illusion_root: Node2D = null
var _blue_timer := 0.0     ## 灯焰转青剩余时间
var _hold_taboo_cd := 0.0  ## 收铃犯忌的冷却（按「8 点油 = 一次声」换算）
var _shard_armed := true   ## 碎瓦是否还没被这一趟踩响（离开带子后重新武装）
var _shard_polys: Array = []
var _altar_lit := false        ## 牌坊前是否已插烛（插了就不再上供补油）
var _altar_flame: Polygon2D = null
var _bridge_wall: StaticBody2D = null
var _bridge_planks: Array = []
var _send_state := 0   ## 0 = 未遣 / 1 = 魂在途中或正在认门环 / 2 = 桥已落
var _send_dwell := 0.0
var _banner: Node2D = null
var _log: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_build_dark_shades()
	_build_landmarks()
	_spawn_offerings()
	_build_gates()
	_build_bridge()
	_ghost_triggers = GHOST_TRIGGER_XS.duplicate()

	soul.setup(player.lamp)
	if LIT_HOUSE_ENABLED:
		soul.lure_x = LIT_HOUSE_DOOR_X
		soul.lure_radius = LURE_RADIUS
	player.bell_used.connect(_on_bell_used)
	player.interact_pressed.connect(_on_player_interact)
	soul.dispersed.connect(_on_dispersed)
	soul.state_changed.connect(_on_soul_state_changed)
	player.lamp.oil_changed.connect(hud.set_oil)
	player.lamp.oil_depleted.connect(_on_oil_depleted)
	GameClock.time_changed.connect(hud.set_time)
	GameClock.time_up.connect(_on_time_up)

	GameClock.start(GameConfig.T_LIMIT)
	_log_event("start", "oil=%.1f lead=%.1f" % [player.lamp.oil, soul.current_lead()])


func _process(delta: float) -> void:
	if _finished:
		return

	# 暗区：光锥被遮挡（视觉）+ 魂魄基础速度降低（判定）+ 腰间铃铛剧烈抖动（表现）
	var in_dark := _in_dark(player.global_position)
	if not in_dark:
		soul.lead_scale = 1.0
	elif _altar_lit and _in_zone(2):
		soul.lead_scale = 1.0   # 牌坊前已插烛：这一处暗区不压光
	else:
		soul.lead_scale = GameConfig.dark_lead_scale(player.lamp.oil)
	soul.in_dark = in_dark
	player.in_dark = in_dark
	player.lamp.in_dark = in_dark

	# 收铃：按住铃把魂硬拽向灯，代价是持续耗油；油见底时铃哑，收铃立即失效
	var pulling: bool = player.holding_bell and player.lamp.oil > 0.0
	soul.pulling = pulling
	if _hold_taboo_cd > 0.0:
		_hold_taboo_cd -= delta
	if pulling:
		player.lamp.drain(GameConfig.BELL_HOLD_OIL * delta)
		# 收铃也是出声：暗处按住铃同样犯忌，但按油耗节流（8 油 = 一次声 = +20 怨念）
		if in_dark and _hold_taboo_cd <= 0.0:
			_hold_taboo_cd = GameConfig.RESENTMENT_HOLD_COOLDOWN
			_trigger_huai_taboo("huai_hold")

	# 碎瓦：暗处的一段瓦片。只有冲刺（200）会踩碎，走（110）/慢走（80）/站定都不响
	_check_shards()

	# 遣魂：魂到门环后停留够时长才落桥
	_update_send(delta)

	# 掉队警告：进入 STRAGGLE 即提示，t_lost 过 T_WARN 升级为紧急
	var straggling := soul.state == Soul.State.STRAGGLE
	hud.set_warning(straggling, straggling and soul.t_lost >= GameConfig.T_WARN)

	# 魂被门缝的光吸住：它停在门口不再跟随，HUD 不掉队、铃不抖，没有任何其它线索。
	# 实测（2026-11-17）停走型玩法会在门前静止 17.6 s 等一个不会回来的魂，故补一条文字。
	if not _lure_noticed and soul.lure_x >= 0.0 \
			and absf(soul.global_position.x - soul.lure_x) <= 6.0:
		_lure_noticed = true
		hud.flash_bell_notice("魂被光吸住")

	# 灯焰转青：计时结束自动恢复暖黄（只影响表现，不影响判定）
	if _blue_timer > 0.0:
		_blue_timer -= delta
		if _blue_timer <= 0.0:
			_close_blue_flame()

	# 幻境：到时或已被摇铃唤回（魂被拉回灯边）即散
	if _illusion_timer > 0.0:
		_illusion_timer -= delta
		if _illusion_timer <= 0.0 or soul.illusion_x < 0.0:
			_close_illusion()

	# 拦路鬼：越过触发点后从身后放出；逼近时玩家身体前倾
	_check_ghost_spawn()
	_update_threat()

	# 交互提示：石敢当交供品、祠堂上供红烛，都只提示，等玩家按 E 同意
	_update_interact_hint()
	# 民俗规则提示：地标前先给「忌/宜」，让玩家能用常识推断，而不是靠试错
	_update_rule_hint()

	# 胜利条件：魂抵达才算（人先到不算）。玩家到门口自动停住等魂，
	# 否则玩家跑过 5200 会把魂甩出牵引半径，反而掉队。
	if player.global_position.x > GOAL_X:
		player.global_position.x = GOAL_X
	if soul.global_position.x >= GOAL_SOUL_X:
		_finish("WIN")
		return

	_sample_accum += delta
	if _sample_accum >= 0.5:
		_sample_accum = 0.0
		_sample()


# --- 摇铃：扣油与归位由这里协调，Player 只负责发信号 ---

func _on_bell_used() -> void:
	if _finished:
		return
	var d_before := soul.distance_to_lamp()
	if player.lamp.oil <= 0.0:
		hud.flash_bell_empty()  # 油已见底：铃彻底哑了（C12）
		return
	if not player.lamp.consume(GameConfig.OIL_BELL):
		# 油 >0 但不足 8：允许透支一次，代价是把油扣到 0
		player.lamp.drain(player.lamp.oil)
		hud.flash_bell_notice("铃 已 透 支")
	if soul.captured:
		# 魂在屋里：先让它出来、归位，再强制扣一笔灯油
		soul.release_from_house()
		soul.recall(player.facing_dir)
		player.lamp.drain(GameConfig.HOUSE_CAPTURE_OIL)
		_log_event("soul_released", "oil_penalty=%.1f oil_after=%.1f" % [
			GameConfig.HOUSE_CAPTURE_OIL, player.lamp.oil,
		])
	else:
		soul.recall(player.facing_dir)

	# 槐下摇铃：禁忌（闷响 + 转青 + 怨念 + 魂幡）
	if _in_dark(player.global_position):
		_trigger_huai_taboo()

	_log_event("bell", "d_before=%.1f oil_after=%.1f" % [d_before, player.lamp.oil])


func _on_soul_state_changed(from_state: int, to_state: int) -> void:
	_log_event("state", "%d->%d d=%.1f t=%.2f" % [from_state, to_state, soul.distance_to_lamp(), soul.t_lost])


func _on_dispersed() -> void:
	_finish("DISPERSED")


func _on_oil_depleted() -> void:
	_log_event("oil_depleted", "d=%.1f" % soul.distance_to_lamp())


func _on_time_up() -> void:
	_finish("TIMEOUT")


# --- 结算：判定只有三种，文案保留副归因（C04） ---

func _finish(result: String) -> void:
	if _finished:
		return
	_finished = true
	GameClock.stop()
	player.set_physics_process(false)
	soul.set_physics_process(false)
	get_tree().call_group("hazards", "set_physics_process", false)
	hud.set_interact_hint(false)
	hud.set_rule_hint(false)
	_hint_key = ""
	_rule_key = ""

	var reason := "离灯太久，魂散于夜路"
	if result == "DISPERSED" and player.lamp.oil <= 0.0:
		reason = "灯油耗尽"
	elif result == "TIMEOUT":
		reason = "未在鸡鸣前抵达土地庙"

	_log_event("result", result)
	_flush_log()
	run_finished.emit(result)

	# 观察窗口：先让画面停住（魂淡出上飘、鬼与纸人定格），再弹结算
	if result != "WIN":
		await get_tree().create_timer(GameConfig.FINISH_DELAY).timeout
		if not is_instance_valid(result_panel):
			return  # 窗口期内玩家按 R 重开，面板已随场景释放
	result_panel.show_result(result, reason)


# --- 暗区：遮罩由判定区派生，几个判定区就画几块（单一真源） ---

func _build_dark_shades() -> void:
	for zone in _dark_zones:
		var z: Rect2 = zone
		var shade := Polygon2D.new()
		shade.color = Color(0, 0, 0, 0.6)
		shade.z_index = 5
		shade.position = z.position
		var w := z.size.x
		var h := z.size.y
		shade.polygon = PackedVector2Array([
			Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h),
		])
		add_child(shade)


func _in_dark(pos: Vector2) -> bool:
	for zone in _dark_zones:
		var z: Rect2 = zone
		if z.has_point(pos):
			return true
	return false


## 一段与地面同高的桥面/断茬（世界坐标 y 940–958），用于断桥的板与断口
func _make_deck(x0: float, x1: float, color: Color) -> Polygon2D:
	var poly := Polygon2D.new()
	poly.z_index = 6
	poly.color = color
	poly.polygon = PackedVector2Array([
		Vector2(x0, GROUND_Y), Vector2(x1, GROUND_Y),
		Vector2(x1, GROUND_Y + 18.0), Vector2(x0, GROUND_Y + 18.0),
	])
	return poly


# --- 地标：按概念图从左到右排布，纯参照物，无任何交互 ---

func _build_landmarks() -> void:
	var sky := Polygon2D.new()
	sky.color = Color(0.15, 0.18, 0.27)
	sky.z_index = -10
	sky.polygon = PackedVector2Array([
		Vector2(0, 0), Vector2(LEVEL_LENGTH, 0),
		Vector2(LEVEL_LENGTH, 1080), Vector2(0, 1080),
	])
	_landmarks.add_child(sky)

	var ground := Polygon2D.new()
	ground.color = Color(0.22, 0.21, 0.23)
	ground.polygon = PackedVector2Array([
		Vector2(0, 0), Vector2(LEVEL_LENGTH, 0),
		Vector2(LEVEL_LENGTH, 140), Vector2(0, 140),
	])
	ground.position = Vector2(0, GROUND_Y)
	_landmarks.add_child(ground)

	# [名称, 中心 x, 宽, 高, 颜色]
	var items := [
		["起点", 260.0, 120.0, 90.0, Color(0.46, 0.44, 0.42)],
		["供桌", 900.0, 220.0, 90.0, Color(0.44, 0.38, 0.33)],
		["石敢当", 2100.0, 80.0, 130.0, Color(0.56, 0.53, 0.50)],
		["祠堂", 4000.0, 340.0, 300.0, Color(0.40, 0.35, 0.33)],
		["牌坊", 4500.0, 200.0, 320.0, Color(0.40, 0.36, 0.34)],
		["土地庙（终点）", 5300.0, 460.0, 360.0, Color(0.48, 0.39, 0.35)],
	]
	for item in items:
		_landmarks.add_child(_make_block(item[1], item[2], item[3], item[4]))
		_add_label(item[0], item[1], GROUND_Y - item[3] - 36.0)

	_add_huai_tree()
	_add_paper_man()
	_add_shrine()
	if LIT_HOUSE_ENABLED:
		_add_lit_house_door()
	_add_soul_banner()
	_add_altar()
	_build_shards()

	# 终点门：全场景唯一暖色光源，替代文字提示（C13）
	_landmarks.add_child(_make_block(GOAL_X, 130.0, 210.0, Color(0.98, 0.78, 0.46)))
	_add_label("门", GOAL_X, GROUND_Y - 260.0)


## 纸人：被灯光连续照到 2 秒即活化追赶（判定在 PaperMan 内部，这里只负责装配与埋点）
func _add_paper_man() -> void:
	var paper: PaperMan = PAPER_MAN_SCENE.instantiate()
	paper.position = Vector2(2600.0, GROUND_Y)
	paper.awakened.connect(_on_paper_awakened)
	add_child(paper)
	# 用字符串形式调 setup / connect：PaperMan 的签名与信号刚改过，
	# 不依赖编辑器脚本缓存是否已刷新
	paper.call("setup", player.lamp, player, soul)
	paper.connect("soul_grabbed", _on_soul_grabbed)
	_add_label("纸人", 2600.0, GROUND_Y - 232.0)


func _on_paper_awakened() -> void:
	_log_event("paper_awake", "t=%.1f" % (GameConfig.T_LIMIT - GameClock.time_left))


func _on_soul_grabbed() -> void:
	_log_event("paper_grab", "d=%.0f" % soul.distance_to_lamp())
	_add_resentment(GameConfig.RESENTMENT_PAPER, "paper_grab")


# --- 拦路鬼：越过触发点后从玩家身后放出，尾随并拖拽魂 ---

func _check_ghost_spawn() -> void:
	if _ghost_triggers.is_empty():
		return
	if player.global_position.x < float(_ghost_triggers[0]):
		return
	var trigger_x := float(_ghost_triggers.pop_front())
	var ghost: Node2D = ROAD_GHOST_SCENE.instantiate()
	ghost.position = Vector2(trigger_x - GHOST_SPAWN_BACK, GROUND_Y)
	add_child(ghost)
	ghost.call("setup", player.lamp, player, soul)
	ghost.connect("caught", _on_ghost_caught)
	_ghosts.append(ghost)
	_log_event("ghost_spawn", "x=%.0f" % trigger_x)


## 鬼逼近到 260 px 内就算"被追"，玩家身体前倾（纯表现，不影响判定）
func _update_threat() -> void:
	var near := false
	for ghost in _ghosts:
		if is_instance_valid(ghost):
			if absf(ghost.global_position.x - player.global_position.x) < 260.0:
				near = true
				break
	player.threat = near


func _on_ghost_caught() -> void:
	_log_event("ghost_catch", "d=%.0f" % soul.distance_to_lamp())
	_add_resentment(GameConfig.RESENTMENT_GHOST, "ghost_catch")


func _make_block(center_x: float, w: float, h: float, color: Color) -> Polygon2D:
	var poly := Polygon2D.new()
	# 地标一律画在暗区遮罩（z=5）之上：牌坊整座落在暗区里，压下去就完全读不出来
	poly.z_index = 6
	poly.color = color
	poly.position = Vector2(center_x, GROUND_Y)
	poly.polygon = PackedVector2Array([
		Vector2(-w * 0.5, -h), Vector2(w * 0.5, -h),
		Vector2(w * 0.5, 0.0), Vector2(-w * 0.5, 0.0),
	])
	return poly


## 以中心点定位的矩形块，用于悬空部件（龛檐、案面、案腿）
func _make_bar(center_x: float, center_y: float, w: float, h: float, color: Color) -> Polygon2D:
	var poly := Polygon2D.new()
	poly.color = color
	poly.position = Vector2(center_x, center_y)
	poly.polygon = PackedVector2Array([
		Vector2(-w * 0.5, -h * 0.5), Vector2(w * 0.5, -h * 0.5),
		Vector2(w * 0.5, h * 0.5), Vector2(-w * 0.5, h * 0.5),
	])
	return poly


## 神龛（x = 3600）：龛体 + 龛内暗腔 + 香案 + 案上红烛（可拾取）。
## 除红烛外均为静态景物，不触发任何规则（C14）。
func _add_shrine() -> void:
	const X := 3600.0
	const W := 200.0
	const H := 256.0
	var wood := Color(0.42, 0.30, 0.24)
	var wood_dark := Color(0.40, 0.29, 0.21)

	# 龛室背板：让龛内形成暗腔，香案与红烛才读得出来
	_landmarks.add_child(_make_bar(X, GROUND_Y - 135.0, 140.0, 190.0, Color(0.24, 0.20, 0.18)))
	# 左右立柱
	_landmarks.add_child(_make_bar(X - 75.0, GROUND_Y - 135.0, 20.0, 190.0, wood))
	_landmarks.add_child(_make_bar(X + 75.0, GROUND_Y - 135.0, 20.0, 190.0, wood))
	# 顶檐（出檐，比龛体宽）
	_landmarks.add_child(_make_bar(X, GROUND_Y - 243.0, W, 26.0, wood))
	# 底座
	_landmarks.add_child(_make_bar(X, GROUND_Y - 20.0, W, 40.0, wood))

	# 龛内香案：案面 + 两条案腿
	var altar_top := GROUND_Y - 92.0
	_landmarks.add_child(_make_bar(X, altar_top + 5.0, 116.0, 10.0, Color(0.50, 0.36, 0.26)))
	_landmarks.add_child(_make_bar(X - 52.0, altar_top + 31.0, 12.0, 42.0, wood_dark))
	_landmarks.add_child(_make_bar(X + 52.0, altar_top + 31.0, 12.0, 42.0, wood_dark))

	_add_label("神龛", X, GROUND_Y - H - 36.0)
	_spawn_red_candles(X, altar_top)


# --- 红烛：神龛香案上的可拾取物，拾取即消失 ---

## 用内建类型 + 字符串信号连接：不依赖 RedCandle 的 class_name 注册时机
## （class_name 依赖编辑器扫描结果，新脚本首次运行前可能尚未进入全局类缓存）
## 香案上只放一支红烛（用户指令：供品数量减到各一份）
func _spawn_red_candles(center_x: float, top_y: float) -> void:
	var candle: Node2D = RED_CANDLE_SCENE.instantiate()
	candle.position = Vector2(center_x, top_y)
	candle.connect("picked_up", _on_red_candle_picked)
	add_child(candle)


func _on_red_candle_picked(candle: Node2D) -> void:
	_candles += 1
	hud.set_offering(_offerings, _candles)
	_log_event("red_candle", "count=%d x=%.0f" % [_candles, candle.position.x])


# --- 牌坊烛台：石座 + 未点亮时不可见的火苗（插烛后才亮） ---

func _add_altar() -> void:
	_landmarks.add_child(_make_block(ALTAR_X, 56.0, 88.0, Color(0.42, 0.40, 0.38)))
	_add_label("烛台", ALTAR_X, GROUND_Y - 190.0)  # 抬高：否则玩家站在烛台前会把标签挡住
	_altar_flame = Polygon2D.new()
	_altar_flame.color = Color(1.0, 0.86, 0.52, 0.95)
	_altar_flame.z_index = 6
	_altar_flame.polygon = PackedVector2Array([
		Vector2(0, 0), Vector2(-7, -12), Vector2(0, -30), Vector2(7, -12),
	])
	_altar_flame.position = Vector2(ALTAR_X, GROUND_Y - 88.0)
	_altar_flame.visible = false
	_landmarks.add_child(_altar_flame)


# --- 亮灯的屋子：门缝透光（视觉诱因；判定在 Soul 与下面的敲门交互） ---

func _add_lit_house_door() -> void:
	# 门缝：一条竖向暖光，是魂被吸住的目标点
	# 与终点门同一暖色：让「暖光＝安全」的读法自己成立
	var slit := Polygon2D.new()
	slit.color = Color(0.98, 0.78, 0.46, 0.85)
	slit.z_index = 1
	slit.position = Vector2(LIT_HOUSE_DOOR_X, GROUND_Y)
	slit.polygon = PackedVector2Array([
		Vector2(-3, -210), Vector2(3, -210), Vector2(3, 0), Vector2(-3, 0),
	])
	_landmarks.add_child(slit)

	# 洒到地上的光斑：朝玩家来向（左）铺开
	var spill := Polygon2D.new()
	spill.color = Color(0.98, 0.78, 0.46, 0.12)
	spill.z_index = 1
	spill.position = Vector2(LIT_HOUSE_DOOR_X, GROUND_Y)
	spill.polygon = PackedVector2Array([
		Vector2(-3, -180), Vector2(-3, 0), Vector2(-190, 0),
	])
	_landmarks.add_child(spill)


# --- 槐树禁忌：槐下摇铃 → 铃声闷响、灯焰转青、怨念增加、魂幡显现 ---

## 魂幡：竖在槐树右侧，初始隐藏，首次槐下摇铃才显现
func _add_soul_banner() -> void:
	var root := Node2D.new()
	root.z_index = 6
	root.visible = false
	_landmarks.add_child(root)
	_banner = root

	# 幡杆
	root.add_child(_make_block(BANNER_X, 10.0, 272.0, Color(0.34, 0.30, 0.26)))

	# 幡布（挂在杆右侧）
	var cloth := Polygon2D.new()
	cloth.color = Color(0.88, 0.86, 0.76, 0.95)
	cloth.position = Vector2(BANNER_X + 5.0, GROUND_Y - 262.0)
	cloth.polygon = PackedVector2Array([
		Vector2(0, 0), Vector2(90, 0), Vector2(84, 168), Vector2(6, 168),
	])
	root.add_child(cloth)

	# 幡上标注
	var label := Label.new()
	label.text = "槐下\n莫摇铃"
	label.size = Vector2(90, 90)
	label.position = Vector2(BANNER_X + 5.0, GROUND_Y - 236.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(0.34, 0.10, 0.09))
	root.add_child(label)


## 槐下摇铃的四项表现：闷响提示、灯焰转青、怨念累加、魂幡显现
func _trigger_huai_taboo(source: String = "huai_bell") -> void:
	player.lamp.set_flame_blue(true)
	hud.set_flame_blue(true)
	_blue_timer = GameConfig.BLUE_FLAME_TIME
	if _banner != null:
		_banner.visible = true
	hud.flash_bell_notice("铃声闷响")
	_log_event("huai_taboo", "x=%.0f" % player.global_position.x)
	_add_resentment(GameConfig.RESENTMENT_BELL, source)


# --- 暗区碎瓦：重步即出声，与「暗处忌出声」同源 ---

## 碎瓦带：暗区里唯一需要「轻步」通过的一段。
## 先铺一条比地面亮的瓦砾底衬（读作「这段地面不一样」），再撒碎片——只靠碎片在暗处读不出来
func _build_shards() -> void:
	var root := Node2D.new()
	root.z_index = 4  # 遮罩（5）之下：会被压暗，保留「暗处只在反光里看见」的读法
	_landmarks.add_child(root)

	var bed := Polygon2D.new()
	bed.color = Color(0.58, 0.60, 0.66, 0.55)
	bed.polygon = PackedVector2Array([
		Vector2(SHARD_FROM, GROUND_Y - 14.0), Vector2(SHARD_TO, GROUND_Y - 14.0),
		Vector2(SHARD_TO, GROUND_Y), Vector2(SHARD_FROM, GROUND_Y),
	])
	root.add_child(bed)

	var i := 0
	while i < 9:
		var x := SHARD_FROM + 14.0 + float(i) * 15.0
		var shard := Polygon2D.new()
		shard.color = Color(0.88, 0.90, 0.94, 0.95)
		shard.polygon = PackedVector2Array([
			Vector2(-10, 0), Vector2(-2, -9), Vector2(7, -6), Vector2(11, 0),
		])
		shard.position = Vector2(x, GROUND_Y)
		root.add_child(shard)
		_shard_polys.append(shard)
		i += 1


## 每趟最多响一次：只有冲刺会踩碎，走/慢走/站定都不响；离开带子后重新武装
func _check_shards() -> void:
	var px := player.global_position.x
	var inside := px >= SHARD_FROM and px <= SHARD_TO
	if not inside:
		_shard_armed = true
		return
	if not _shard_armed:
		return
	if absf(player.velocity.x) < GameConfig.V_FAST - 1.0:
		return  # 只有冲刺（200）才踩得碎：走 110 与慢走 80 都不碎
	_shard_armed = false
	_trigger_shard()


func _trigger_shard() -> void:
	hud.flash_bell_notice("脚下瓦片响了")
	_add_resentment(GameConfig.RESENTMENT_SHARD, "shard")
	_log_event("shard", "x=%.0f" % player.global_position.x)
	for shard in _shard_polys:
		var poly := shard as Polygon2D
		var tw := create_tween()
		tw.tween_property(poly, "color", Color(1.0, 0.96, 0.80, 1.0), 0.06)
		tw.tween_property(poly, "color", Color(0.80, 0.82, 0.86, 0.75), 0.35)


# --- 怨念与幻境：四条来源都是「做错事」，满阈值把来时路显出来 ---

## 累加怨念并刷新 HUD；满阈值即显现幻境（每局一次）
func _add_resentment(amount: float, source: String) -> void:
	if _illusion_seen or amount <= 0.0:
		return
	_resentment = minf(_resentment + amount, GameConfig.RESENTMENT_THRESHOLD)
	hud.set_resentment(_resentment, GameConfig.RESENTMENT_THRESHOLD)
	_log_event("resentment", "%s +%.0f total=%.0f" % [source, amount, _resentment])
	if _resentment >= GameConfig.RESENTMENT_THRESHOLD:
		_open_illusion()


## 幻境：显现来时路（视觉），并把魂引向身后的路——摇铃才唤得回
func _open_illusion() -> void:
	_illusion_seen = true
	_illusion_timer = GameConfig.ILLUSION_TIME
	soul.set_illusion(player.global_position.x - GameConfig.ILLUSION_REACH)
	_build_illusion_road()
	hud.flash_bell_notice("怨念满了")
	_log_event("illusion", "x=%.0f reach=%.0f" % [
		player.global_position.x, GameConfig.ILLUSION_REACH,
	])


## 来时路：一条虚化的路面 + 三个「刚才的你」残影，只画身后，不挡判定
## 层级取 7：幻境要压在暗区遮罩（5）与槐树（6）之上，否则暗区里完全看不见
func _build_illusion_road() -> void:
	var px := player.global_position.x
	var left := px - GameConfig.ILLUSION_REACH - 120.0
	var root := Node2D.new()
	root.z_index = 7
	_landmarks.add_child(root)
	_illusion_root = root

	# 路面：冷色半透明，上沿一条亮线把它读成「路」而不是一块地
	var band := Polygon2D.new()
	band.color = Color(0.52, 0.66, 0.92, 0.30)
	band.polygon = PackedVector2Array([
		Vector2(left, GROUND_Y - 140.0), Vector2(px, GROUND_Y - 140.0),
		Vector2(px, GROUND_Y), Vector2(left, GROUND_Y),
	])
	root.add_child(band)

	var edge := Polygon2D.new()
	edge.color = Color(0.78, 0.88, 1.0, 0.55)
	edge.polygon = PackedVector2Array([
		Vector2(left, GROUND_Y - 143.0), Vector2(px, GROUND_Y - 143.0),
		Vector2(px, GROUND_Y - 140.0), Vector2(left, GROUND_Y - 140.0),
	])
	root.add_child(edge)

	# 残影：越远越淡。身 + 头两段，才读得出是「人」不是方块
	for i in [1, 2, 3]:
		var alpha := 0.42 - 0.10 * float(i)
		var body := Polygon2D.new()
		body.color = Color(0.86, 0.90, 1.0, alpha)
		body.polygon = PackedVector2Array([
			Vector2(-22, -120), Vector2(22, -120), Vector2(22, 0), Vector2(-22, 0),
		])
		body.position = Vector2(px - 110.0 * float(i), GROUND_Y)
		root.add_child(body)

		var head := Polygon2D.new()
		head.color = Color(0.94, 0.96, 1.0, alpha)
		head.polygon = PackedVector2Array([
			Vector2(-16, -160), Vector2(16, -160), Vector2(16, -124), Vector2(-16, -124),
		])
		head.position = Vector2(px - 110.0 * float(i), GROUND_Y)
		root.add_child(head)

	var label := Label.new()
	label.text = "来时路"
	label.size = Vector2(200, 40)
	label.position = Vector2(left, GROUND_Y - 196.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_color", Color(0.80, 0.88, 1.0))
	root.add_child(label)


func _close_illusion() -> void:
	_illusion_timer = 0.0
	soul.set_illusion(-1.0)
	if is_instance_valid(_illusion_root):
		_illusion_root.queue_free()
	_illusion_root = null


func _close_blue_flame() -> void:
	_blue_timer = 0.0
	player.lamp.set_flame_blue(false)
	hud.set_flame_blue(false)


# --- 门禁：身后一道不可见静态墙，提交供品后移除（两处共用一套逻辑） ---

func _build_gates() -> void:
	for def in GATE_DEFS:
		var body := StaticBody2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(24.0, 640.0)
		var shape := CollisionShape2D.new()
		shape.shape = rect
		body.add_child(shape)
		body.position = Vector2(float(def["x"]) + 60.0, GROUND_Y - 320.0)
		add_child(body)
		_gates.append({"def": def, "wall": body, "opened": false})


## 断桥：断口 + 两侧断茬 + 对岸门环 + 三块待落的桥板。
## 本作没有跳跃与重力，所以「断」只表达为一道空气墙 + 一段没有桥面的深渊；过法只有遣魂。
func _build_bridge() -> void:
	# 深渊：比天空更黑，且一直黑到屏幕底——桥面缺口才读得出来
	var void_poly := Polygon2D.new()
	void_poly.z_index = 4   # 压在地面（0）之上、地标（6）之下
	void_poly.color = Color(0.03, 0.035, 0.05)
	void_poly.polygon = PackedVector2Array([
		Vector2(BRIDGE_GAP_FROM, GROUND_Y - 2.0), Vector2(BRIDGE_GAP_TO, GROUND_Y - 2.0),
		Vector2(BRIDGE_GAP_TO, 1080.0), Vector2(BRIDGE_GAP_FROM, 1080.0),
	])
	_landmarks.add_child(void_poly)

	# 断茬：两侧各伸进缺口一小段，浅一档，读作「桥面在这里断了」
	var stub_col := Color(0.40, 0.37, 0.34)
	_landmarks.add_child(_make_deck(BRIDGE_GAP_FROM - 26.0, BRIDGE_GAP_FROM + 22.0, stub_col))
	_landmarks.add_child(_make_deck(BRIDGE_GAP_TO - 22.0, BRIDGE_GAP_TO + 26.0, stub_col))
	_add_label("断桥", (BRIDGE_GAP_FROM + BRIDGE_GAP_TO) * 0.5, GROUND_Y - 236.0)

	# 对岸门环：石柱 + 中空金环，是魂要够的那个点
	_landmarks.add_child(_make_block(BRIDGE_SWITCH_X, 30.0, 108.0, Color(0.36, 0.34, 0.33)))
	for i in [0, 1]:
		var ring := Polygon2D.new()
		ring.z_index = 6
		# 外圈金、内圈夜色 → 读作「环」而不是「一条金条」
		ring.color = Color(0.90, 0.76, 0.46) if i == 0 else Color(0.10, 0.11, 0.15)
		var r := 15.0 if i == 0 else 8.0
		ring.polygon = PackedVector2Array([
			Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0),
		])
		ring.position = Vector2(BRIDGE_SWITCH_X, GROUND_Y - 104.0)
		_landmarks.add_child(ring)
	_add_label("门环", BRIDGE_SWITCH_X, GROUND_Y - 300.0)

	# 三块桥板：与地面同高（y 940–958），触发前不可见；落下时从上方掉到位
	var span := (BRIDGE_GAP_TO - BRIDGE_GAP_FROM) / 3.0
	var i := 0
	while i < 3:
		var x0 := BRIDGE_GAP_FROM + span * float(i) + 2.0
		var x1 := BRIDGE_GAP_FROM + span * float(i + 1) - 2.0
		var plank := _make_deck(x0, x1, Color(0.50, 0.46, 0.41))
		plank.visible = false
		_landmarks.add_child(plank)
		_bridge_planks.append(plank)
		i += 1

	var body := StaticBody2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(24.0, 640.0)
	var shape := CollisionShape2D.new()
	shape.shape = rect
	body.add_child(shape)
	body.position = Vector2(BRIDGE_WALL_X, GROUND_Y - 320.0)
	add_child(body)
	_bridge_wall = body


# --- 交互提示与「同意」结算：石敢当交供品、祠堂上供红烛，都必须按 E ---

## 只做提示：三处共用同一个 interact 键，按优先级取文案（位置互不重叠，不会同时成立）
func _update_interact_hint() -> void:
	var key := ""
	if not _finished:
		if _can_light_altar():
			key = "altar"
		elif _can_offer_candles():
			key = "candle"
		elif _can_knock_door():
			key = "house"
		elif _can_pass_gate():
			key = "gate"
		elif _can_send_soul():
			key = "send"
		elif _in_dark(player.global_position):
			key = "slow"
	if key == _hint_key:
		return
	_hint_key = key
	match key:
		"altar":
			hud.set_interact_hint(true, "按 E 插烛")
		"slow":
			hud.set_interact_hint(true, "Ctrl　缓行")
		"candle":
			hud.set_interact_hint(true, "按 E 上供香烛")
		"house":
			hud.set_interact_hint(true, "莫敲门")
		"gate":
			hud.set_interact_hint(true, "按 E 上供")
		"send":
			hud.set_interact_hint(true, "按 E 遣魂")
		_:
			hud.set_interact_hint(false)


## 当前可交供品的门禁（未开、已到触发线、供品够）；没有则返回空字典
func _gate_ready() -> Dictionary:
	for gate in _gates:
		if bool(gate["opened"]):
			continue
		var def: Dictionary = gate["def"]
		if player.global_position.x < float(def["x"]) + 10.0:
			continue
		if _total_offerings() < int(def.get("need", GameConfig.OFFERING_GATE)):
			continue
		return gate
	return {}


## 任一门禁可交互（提示与结算共用）
func _can_pass_gate() -> bool:
	return not _gate_ready().is_empty()


func _in_zone(idx: int) -> bool:
	if idx < 0 or idx >= _dark_zones.size():
		return false
	var z: Rect2 = _dark_zones[idx]
	return z.has_point(player.global_position)


## 牌坊烛台：身上有红烛、站在烛台旁、还没插过
func _can_light_altar() -> bool:
	if _altar_lit or _candles <= 0:
		return false
	return absf(player.global_position.x - ALTAR_X) <= ALTAR_RANGE


## 插烛：消耗 1 支红烛（等于放弃它 +20 油的用途），换牌坊暗区不压牵引
func _light_altar() -> void:
	_candles -= 1
	_altar_lit = true
	hud.set_offering(_offerings, _candles)
	if _altar_flame != null:
		_altar_flame.visible = true
	_clear_interact_hint()
	_log_event("altar", "left_candle=%d" % _candles)


## 祠堂：在范围内且身上有红烛
func _can_offer_candles() -> bool:
	if _candles <= 0:
		return false
	return absf(player.global_position.x - ANCESTRAL_X) <= ANCESTRAL_HALF


## 亮灯的屋子：还没敲过，且站在门前可交互范围内
func _can_knock_door() -> bool:
	if not LIT_HOUSE_ENABLED:
		return false  # 2026-11-18 起本版停用
	if _door_knocked:
		return false
	return absf(player.global_position.x - LIT_HOUSE_DOOR_X) <= DOOR_INTERACT_RANGE


## 玩家按 E：祠堂香案 → 亮灯屋子 → 石敢当门禁（位置互不重叠）
# --- 遣魂：断桥对岸的门环只有魂够得着 ---

## 站在断口前、桥还没落、且这次遣魂还没出发 → 可以按 E
func _can_send_soul() -> bool:
	if _send_state != 0:
		return false
	return player.global_position.x >= BRIDGE_WALL_X - BRIDGE_HINT_RANGE


## 遣魂：把魂送往对岸门环。代价不是油，是「魂离灯的那两秒」——掉队计时照走
func _send_soul() -> void:
	soul.send_to(BRIDGE_SWITCH_X)
	_send_state = 1
	_send_dwell = 0.0
	_clear_interact_hint()
	hud.flash_bell_notice("魂 已 遣 出")
	_log_event("send", "d=%.0f lead=%.0f" % [soul.distance_to_lamp(), soul.current_lead()])


## 遣魂状态机：① 摇铃把它叫回来 → 取消（桥不落，可重来）；② 到门环 → 停留够时长 → 落桥
func _update_send(delta: float) -> void:
	if _send_state != 1:
		return
	if soul.send_x < 0.0:
		_send_state = 0
		_send_dwell = 0.0
		_log_event("send_cancel", "d=%.0f" % soul.distance_to_lamp())
		return
	if absf(soul.global_position.x - BRIDGE_SWITCH_X) > 5.0:
		return
	_send_dwell += delta
	if _send_dwell >= GameConfig.SOUL_SEND_DWELL:
		_trigger_bridge()


## 门环认下：拆墙、桥板落下、魂自己回灯边
func _trigger_bridge() -> void:
	_send_state = 2
	_send_dwell = 0.0
	if _bridge_wall != null:
		_bridge_wall.queue_free()
		_bridge_wall = null
	soul.recall(player.facing_dir)
	_rule_done["bridge"] = true   # 桥已落，这条规则提示不必再出现
	_rule_key = ""
	hud.set_rule_hint(false)
	hud.flash_bell_notice("桥 板 落 下")
	for plank in _bridge_planks:
		var p := plank as Polygon2D
		p.visible = true
		p.position.y = -240.0
		p.modulate.a = 0.0
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(p, "position:y", 0.0, GameConfig.BRIDGE_FALL_TIME)
		tw.tween_property(p, "modulate:a", 1.0, GameConfig.BRIDGE_FALL_TIME * 0.6)
	_log_event("bridge", "x=%.0f" % player.global_position.x)


func _on_player_interact() -> void:
	if _finished:
		return
	if _can_light_altar():
		_light_altar()
		return
	if _can_offer_candles():
		_offer_candles()
		return
	if _can_knock_door():
		_knock_door()
		return
	if _can_pass_gate():
		_offer_at_gate()
		return
	if _can_send_soul():
		_send_soul()


## 门禁：扣足份数的供品、拆墙，只结算一次
func _offer_at_gate() -> void:
	var gate := _gate_ready()
	if gate.is_empty():
		return
	var def: Dictionary = gate["def"]
	# 供品 = 素供 + 红烛（红烛隶属供品）；先扣素供，不足再扣红烛
	var need := int(def.get("need", GameConfig.OFFERING_GATE))
	var from_offerings := mini(_offerings, need)
	_offerings -= from_offerings
	var from_candles := need - from_offerings
	_candles -= from_candles
	hud.set_offering(_offerings, _candles)
	gate["opened"] = true
	var wall: StaticBody2D = gate["wall"]
	if is_instance_valid(wall):
		wall.queue_free()
	gate["wall"] = null
	if String(def["name"]) == "石敢当":
		_rule_done["stone"] = true
	_clear_interact_hint()
	_log_event("gate", "%s need=%d from_offering=%d from_candle=%d left=%d/%d" % [
		def["name"], need, from_offerings, from_candles, _offerings, _candles,
	])


## 身上供品总数：素供 + 红烛（石敢当门禁按总数判定）
func _total_offerings() -> int:
	return _offerings + _candles


# --- 祠堂上供：按 E 同意后，把身上红烛全部上供，按支补灯油 ---

func _offer_candles() -> void:
	var count := _candles
	_candles = 0
	hud.set_offering(_offerings, _candles)
	var gain := GameConfig.CANDLE_OIL * float(count)
	player.lamp.add_oil(gain)
	_rule_done["ancestral"] = true
	_clear_interact_hint()
	_log_event("offered_candles", "n=%d oil_gain=%.1f oil=%.1f" % [count, gain, player.lamp.oil])


## 规则句提示位：一个地标前只显示一句。与按键提示分占屏幕上下两处（规则在上、按键在下），
## 互不遮挡，因此不需要互相让位——让位反而会在按键提示出现/消失时造成规则提示闪回。
func _update_rule_hint() -> void:
	var key := ""
	var text := ""
	# 迟滞：当前这条规则在自己的区间外 30 px 内仍然保持。
	# 玩家会在两条规则的交界处来回走（例如牌坊前转身驱鬼），没有迟滞的话文字会逐帧闪。
	var px := player.global_position.x
	if _rule_key != "" and _rule_from - 30.0 <= px and px <= _rule_to + 30.0:
		return
	if not _finished:
		for zone in _rule_zones:
			if _rule_done.has(String(zone["key"])):
				continue
			if (player.global_position.x >= float(zone["from"])
					and player.global_position.x <= float(zone["to"])):
				key = String(zone["key"])
				text = String(zone["text"])
				_rule_from = float(zone["from"])
				_rule_to = float(zone["to"])
				break
	if key == _rule_key:
		return
	_rule_key = key
	hud.set_rule_hint(key != "", text)
	if key != "":
		_log_event("rule_hint", key)


func _clear_interact_hint() -> void:
	_hint_key = ""
	hud.set_interact_hint(false)


# --- 亮灯的屋子：敲门 → 魂穿门消失，必须摇铃才回来 ---

func _knock_door() -> void:
	_door_knocked = true
	_rule_done["house"] = true
	soul.capture_into_house(LIT_HOUSE_DOOR_X)
	_clear_interact_hint()
	_log_event("door_knock", "x=%.0f" % player.global_position.x)


## 槐树：单独画树干 + 树冠，并越过暗区遮罩取值（剪影可见，但本身不被照亮）
func _add_huai_tree() -> void:
	const TRUNK_X := 1650.0
	const TRUNK_H := 300.0

	var trunk := _make_block(TRUNK_X, 64.0, TRUNK_H, Color(0.40, 0.32, 0.26))
	trunk.z_index = 6
	_landmarks.add_child(trunk)

	var canopy := Polygon2D.new()
	canopy.color = Color(0.34, 0.46, 0.34)
	canopy.z_index = 6
	canopy.position = Vector2(TRUNK_X, GROUND_Y - TRUNK_H)
	canopy.polygon = PackedVector2Array([
		Vector2(-165, -30), Vector2(-118, -122), Vector2(-46, -172),
		Vector2(0, -200), Vector2(46, -172), Vector2(118, -122),
		Vector2(165, -30), Vector2(72, 12), Vector2(-72, 12),
	])
	_landmarks.add_child(canopy)

	var label := _add_label("槐树", TRUNK_X, GROUND_Y - TRUNK_H - 236.0)
	label.z_index = 6


func _add_label(text: String, center_x: float, y: float) -> Label:
	var label := Label.new()
	label.z_index = 6  # 同上：标签不能比遮罩低，否则暗区里的地标没有名字
	label.text = text
	label.size = Vector2(200, 32)
	label.position = Vector2(center_x - 100.0, y)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(0.74, 0.75, 0.80))
	_landmarks.add_child(label)
	return label


# --- 素供：供桌上的可拾取物，路过自动拾取，只计数不给数值 ---

## 供桌上放两份（用户指令：素供两份、红烛一支）
func _spawn_offerings() -> void:
	var table_top := GROUND_Y - 90.0  # 供桌高 90，物品摆在桌面
	# 三份：刚好够两处门禁（石敢当 1 + 牌坊 2），第三次出现就没有余量
	for offset in [-60.0, 0.0, 60.0]:
		var offering: Offering = OFFERING_SCENE.instantiate()
		offering.position = Vector2(900.0 + offset, table_top)
		offering.picked_up.connect(_on_offering_picked)
		add_child(offering)


func _on_offering_picked(offering: Offering) -> void:
	_offerings += 1
	hud.set_offering(_offerings, _candles)
	_log_event("offering", "count=%d x=%.0f" % [_offerings, offering.position.x])


# --- 埋点（FR-10）：0.5s 采样 + 事件行，结算时落盘 ---

func _sample() -> void:
	_log.append('{"t":%.2f,"oil":%.1f,"d":%.1f,"lead":%.1f,"state":%d}' % [
		GameConfig.T_LIMIT - GameClock.time_left,
		player.lamp.oil,
		soul.distance_to_lamp(),
		soul.current_lead(),
		int(soul.state),
	])


func _log_event(kind: String, detail: String) -> void:
	_log.append('{"t":%.2f,"event":"%s","detail":"%s"}' % [
		GameConfig.T_LIMIT - GameClock.time_left, kind, detail,
	])


func _flush_log() -> void:
	if _log.is_empty():
		return
	DirAccess.make_dir_recursive_absolute("user://logs")
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path := "user://logs/run_%s.jsonl" % stamp
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	for line in _log:
		file.store_line(line)
	file.close()
