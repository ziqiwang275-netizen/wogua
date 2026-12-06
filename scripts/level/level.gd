extends Node2D
## 关卡装载层（D02 §2.1）：按概念图摆放地标，串联 Player / Soul / Lamp / HUD，
## 美术跟随原有的暗区、交互、拾取、摇铃与结算状态。

signal run_finished(result: String)

const OFFERING_SCENE := preload("res://scenes/props/offering.tscn")
const PAPER_MAN_SCENE := preload("res://scenes/props/paper_man.tscn")
const RED_CANDLE_SCENE := preload("res://scenes/props/red_candle.tscn")
const ROAD_GHOST_SCENE := preload("res://scenes/props/road_ghost.tscn")

const GROUND_Y := 940.0
## === 两张地图的坐标表（2026-11-18 用户指令：同局两段）===
## 图一从墓地过门切场景，图二在村口的土地庙判胜。
## 两章共用同一个 Level 实例：Player / Soul / Lamp / HUD 不重建，
## 灯油、怨念、素供、红烛、已做规则跨章继承（见 _switch_chapter）。
## 每张表是本章坐标的唯一真源：把机制挪图只改这里，构建函数不写死坐标。
var _chapters: Array = [
	{
		"name": "墓地",
		"ridge_drop_a": 0,  # 图一使用背景场景的基准构图
		"length": 3600.0,
		"cut_x": 3560.0,          ## 越过此线切场景；0 = 本章无切点
		"goal_x": 0.0,            ## 0 = 本章不判胜，交给切场景
		"goal_soul_x": 0.0,
		"dark": [[1400.0, 1900.0], [2950.0, 3250.0]],
		"altar_zone": -1,         ## 点烛生效的暗区索引；-1 = 本章无烛台
		## 图一是墓地：2100 的门禁是一座坟前的墓碑（原「石敢当」）。
		## rule_key 显式声明交供后要收起哪条规则句，不再靠 name 比对（改名不会掉提示）。
		"gates": [{"x": 2100.0, "need": 1, "name": "墓碑", "rule_key": "stone"}],
		"ghost_triggers": [3500.0],
		"ghost_disperse_x": 0.0, ## 跨章带过来的鬼在本章 x≥此值时消散；0 = 不生效
		"banner_x": 1700.0,
		"huai_x": 1650.0,
		"paper_x": 2600.0,
		"lit_house_x": 0.0,       ## 0 = 本章无亮灯的屋（§9.50 只放在图二空档）
		"offerings": [840.0, 900.0, 960.0],
		"shrine_x": 0.0,          ## 0 = 本章无此机制
		"ancestral_x": 0.0,
		"altar_x": 0.0,
		"bridge": null,
		"shards": [3000.0, 3140.0],
		"landmarks": [
			# [名称, 中心 x, 宽, 高, 旧色（留档）, 建筑类型, 牌面文字（可选）]
			# 起点路牌（2026-11-19 用户指令）：图一的起点读作「墓地」入口。
			# 名称留空 = 不画头顶浮动标签，避免和牌面文字重复。
			# 中心 150（原 260）：出生点 300，牌子放 260 会被主角身体与灯锥整块遮住，读不出字。
			["", 150.0, 120.0, 90.0, Color(0.46, 0.44, 0.42), "road_sign", "墓地"],
			["供桌", 900.0, 220.0, 90.0, Color(0.44, 0.38, 0.33), "offering_table"],
			## 视觉中心 2040，比门禁触发线 2100 靠左 60 px（理由见 _build_tombstone 注释）
			["墓碑", 2040.0, 150.0, 200.0, Color(0.56, 0.53, 0.50), "tombstone"],
		],
		"rules": [
			{"from": 1100.0, "to": 1900.0, "key": "dark", "text": "暗处　忌出声"},
			{"from": 1900.0, "to": 2230.0, "key": "stone", "text": "神位　宜献供"},
			{"from": 2650.0, "to": 3250.0, "key": "dark2", "text": "暗处　忌出声"},
		],
	},
	{
		"name": "村口",
		"ridge_drop_a": 6,  # 图二村口整体下移，保持源稿内的三层构图
		## 2026-11-21 用户指令「场景二整体右移，在村口增加河流」：
		## 村口牌 150 与出生 300 保持不动，溪流插在 450–630，其右侧内容整体 +200。
		## 偏移量 RIVER_SHIFT 只在这一节算过一次，后续坐标都是新值。
		"length": 3600.0,
		"cut_x": 0.0,
		"goal_x": 3400.0,
		"goal_soul_x": 3370.0,
		"dark": [[2350.0, 2570.0]],
		"altar_zone": 0,
		"gates": [{"x": 2450.0, "need": 2, "name": "牌坊"}],
		"ghost_triggers": [],
		## 图一那只拦路鬼会跟着过门（2026-11-19）：追到祠堂门口被香火挡住消散。
		## 原 1150（祠堂 1200 门口），整体右移后为 1350。
		"ghost_disperse_x": 1350.0,
		"banner_x": 0.0,
		"huai_x": 0.0,
		"paper_x": 0.0,
		## 亮灯的屋子（§9.50）：放在烛台 1650 与暗区③ 2350 之间的空档，
		## 门缝中心 1980，台基底心与吸附线分开定位。门缝的光会把魂吸住。
		"lit_house_x": 1980.0,
		"offerings": [],          ## 素供在图一已捡完，图二不再补
		## 村口小溪：浅水可涉，不挡路、不改碰撞。水中摇铃招河童（§9.49）
		"river": {"from": 450.0, "to": 630.0},
		"shrine_x": 900.0,
		"ancestral_x": 1400.0,
		"altar_x": 1650.0,
		"bridge": {"gap_from": 2850.0, "gap_to": 2970.0, "wall": 2850.0, "switch": 2985.0},
		"shards": null,
		"landmarks": [
			# 起点路牌（2026-11-19 用户指令）：图二的起点读作「村口」。
			# 图二是祠堂/牌坊/土地庙一段，进村语义成立；名称留空 = 不画浮动标签。
			["", 150.0, 120.0, 90.0, Color(0.46, 0.44, 0.42), "road_sign", "村口"],
			# 神龛由 _add_shrine() 整体绘制（含香案/红烛），这里只留名称供标签与文档对齐
			["神龛", 900.0, 200.0, 256.0, Color(0.42, 0.30, 0.24), ""],
			["祠堂", 1400.0, 340.0, 300.0, Color(0.40, 0.35, 0.33), "ancestral_hall"],
			["牌坊", 2450.0, 200.0, 320.0, Color(0.40, 0.36, 0.34), "archway"],
			["土地庙（终点）", 3500.0, 460.0, 360.0, Color(0.48, 0.39, 0.35), "temple"],
		],
		"rules": [
			{"from": 700.0, "to": 1750.0, "key": "ancestral", "text": "香火　宜献供"},
			{"from": 2250.0, "to": 2610.0, "key": "dark3", "text": "暗处　忌出声"},
			{"from": 2670.0, "to": 2850.0, "key": "bridge", "text": "断路　宜遣魂"},
		],
	},
]

## 跨章不变的手调参数
const ANCESTRAL_HALF := 150.0
const GHOST_SPAWN_BACK := 240.0
## 与 road_ghost.gd 的 LOSE_DIST 保持一致：超出即视为已被甩脱，不跟着过门
const GHOST_CARRY_MAX_DIST := 800.0
const GHOST_DISPERSE_FADE := 0.4  ## 追到祠堂前消散时的淡出时长（纯表现）
const ALTAR_RANGE := 70.0
const BRIDGE_HINT_RANGE := 70.0
## --- 村口小溪与河童（2026-11-21 按用户指令新增，§9.49） ---
const KAPPA_GRAB_RANGE := 100.0  ## 河童抱魂的判定距离（px）：贴住魂才抱得到
const KAPPA_DEPTH := 72.0        ## 冒头/沉回时身体的垂直行程（px，纯表现，不参与判定）
const KAPPA_BASE_Y := 10.0       ## 完全冒头后身体相对地面下沉的深度：让水面没过腹部，读作「在水里」

## --- 亮灯的屋子（§9.50，2026-11-22 复活）---
## 原版 2026-11-18 因「与来时路幻境重复」停用；幻境已于 2026-11-21 按用户指令删除，
## 冲突消失，遂挂到图二空档（烛台 1650 → 暗区③ 2350）。坐标由数据表 lit_house_x 驱动，0 = 本章无此屋。
## 只保留「门缝光吸」；「敲门抓魂进屋」按指令砍掉（那 38 油是主动作死，没人会按）。
const LURE_RADIUS := 120.0        ## 门缝光的吸魂半径：魂进此范围就朝门走，停在门口不肯跟灯
const LURE_STOP_BACK := 100.0     ## 吸附点比门中心后退 100 px。
## 为什么是 100 而不是 40：魂的 Visual 会朝「离灯更远那一侧」让位约 40 px（避免被玩家挡住），
## 所以判定位置与画面位置差 40。留 100 才能在画面上把魂放在门槛外，而不是正好压在门缝上。
const LURE_PATIENT_RANGE := 60.0  ## 「站定接魂」的距离：灯要停在门口这个范围内
const LURE_PATIENT_TIME := 1.2    ## 站定多久魂才回神。免费解法存在，代价是时间而不是油
const DOOR_INTERACT_RANGE := 90.0  ## 敲门已停用，保留给将来「递供品」一类的交互

## 当前章索引与派生坐标（_ready 里由 _load_chapter 填充）
var _chapter := 0
var _data: Dictionary = {}
var _dark_zones: Array = []
var _gates: Array = []   ## 每个门禁：{"def": 定义, "wall": 墙节点, "opened": 是否已开}
var _rule_zones: Array = []

@onready var player: Player = $Player
@onready var soul: Soul = $Soul
@onready var hud: HUD = $HUD
@onready var result_panel: ResultPanel = $ResultPanel
@onready var _landmarks: Node2D = $Landmarks
## 跨章持久层：_clear_chapter() 不碰它，用来挂「跟着过门」的拦路鬼
@onready var _persistent: Node2D = $Persistent
var _carried_ghost: Node2D = null   ## 从上一章带过来、仍在追的鬼；null = 没有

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
var _lure_patient := 0.0    ## 玩家在门前站定的累计时长（§9.50 的免费解法）
var _ghost_triggers: Array = []
var _ghosts: Array = []
var _paper: Node2D = null  ## 纸人引用：只为写 in_dark（暗区无光），不参与其它判定
var _resentment := 0.0       ## 怨念：触犯禁忌 / 被鬼抓 / 被纸人抱住累加，满阈值触发铃哑
var _bell_mute_seen := false ## 铃哑每局只触发一次
var _bell_mute_timer := 0.0  ## 剩余铃哑时长（s）：>0 时短按与收铃都失效且不耗油
var _blue_timer := 0.0     ## 灯焰转青剩余时间
var _hold_taboo_cd := 0.0  ## 收铃犯忌的冷却（按「8 点油 = 一次声」换算）
var _shard_armed := true   ## 碎瓦是否还没被这一趟踩响（离开带子后重新武装）
var _shards: Array[Sprite2D] = []
## --- 村口小溪与河童（2026-11-21）：溪流是地形，河童是「水中摇铃」的代价 ---
var _river_from := -1.0    ## 溪流左界；-1 = 本章无溪流
var _river_to := -1.0
var _kappa: Node2D = null  ## 河童节点（挂在 _landmarks 下，随章清理）
var _water_splash: AnimatedSprite2D
var _water_reflection: Sprite2D
var _kappa_art: AnimatedSprite2D
var _kappa_palm: Marker2D
var _kappa_state := 0      ## 0 潜伏 / 1 冒头 / 2 抱魂 / 3 沉回
var _kappa_t := 0.0
var _kappa_cd := 0.0       ## 两次现身之间的冷却
var _altar_lit := false        ## 牌坊前是否已点灯（不耗红烛；站定 2 s 完成）
var _altar_charging := false   ## 点灯蓄力中：站定满 ALTAR_LIGHT_TIME 才生效
var _altar_charge_t := 0.0
var _altar_ward := false       ## 镇魂：点灯后免疫下一次铃哑（一次）
var _altar_flame: Node2D = null
var _altar_glow: Polygon2D = null       ## 点亮后烛台周围的暖光晕（纯表现，不参与判定）
var _altar_light_t := -1.0              ## 火苗窜起动画进度；-1 = 未点亮或动画已结束
var _bridge_wall: StaticBody2D = null
var _bridge_planks: Array[Sprite2D] = []
var _send_state := 0   ## 0 = 未遣 / 1 = 魂在途中或正在认门环 / 2 = 桥已落
var _send_dwell := 0.0
var _banner: Node2D = null
## 魂幡飘动（2026-11-19）：幡布与飘带绕自身悬挂点轻摆，纯表现
var _banner_reveal := 0.0   ## 显现进度 0→1（自上方飘落淡入）
var _log: PackedStringArray = PackedStringArray()

## 夜空与时辰（2026-11-19）：屏幕空间背景层，月亮/天色/星随倒计时变化。
## 一局 = 一夜，t=0 深夜 → t=1 拂晓（结算「天亮鸡鸣」）。纯表现，只读 GameClock。
var _sky_layer: CanvasLayer = null
var _sky_base: Polygon2D = null
var _sky_stars: Array = []
var _moon: Node2D = null
var _moon_disc: ColorRect = null


var _switching := false  ## 切场景过场中：暂停一切判定，避免过渡帧误判掉队
var _fade: ColorRect = null  ## 切场景的黑幕（纯表现）


# ============================================================
# 章节装载与切换（2026-11-18：两张地图，同局过门切换）
# 跨章保留：灯油、怨念、素供、红烛、已做规则、铃哑是否已触发、埋点。
# 跨章重建：地标、暗区、门禁、鬼/纸人、供品、红烛、碎瓦、桥——全部挂在 _landmarks 下，
# 一次清空即可；Player / Soul / Lamp / HUD / ResultPanel 不重建，状态天然继承。
# ============================================================

func _load_chapter(idx: int) -> void:
	_chapter = idx
	_data = _chapters[idx]
	var ridge_drop: float = _data["ridge_drop_a"] * 4.0
	$RidgeBackdrop.place_for_chapter(ridge_drop, GROUND_Y)
	_clear_chapter()

	# 章内引用先归零（必须在 build 之前，否则会把刚建的墙/桥板引用抹掉）
	_banner = null


	_banner_reveal = 0.0

	_altar_lit = false
	_altar_charging = false
	_altar_charge_t = 0.0
	_altar_ward = false
	_altar_flame = null
	_altar_glow = null
	_altar_light_t = -1.0
	_bridge_wall = null
	_bridge_planks = []
	_ghosts = []
	_send_state = 0
	_send_dwell = 0.0
	_shards = []
	_shard_armed = true
	_hold_taboo_cd = 0.0
	_lure_noticed = false
	_lure_patient = 0.0
	_bell_mute_timer = 0.0
	_water_splash = null
	_water_reflection = null
	_kappa_art = null
	_kappa_palm = null
	_kappa = null
	_kappa_state = 0
	_kappa_t = 0.0
	_kappa_cd = 0.0
	## 溪流边界：本章没有 river 键时置 -1，_in_river() 恒 false
	var river: Dictionary = _data.get("river", {})
	_river_from = float(river.get("from", -1.0))
	_river_to = float(river.get("to", -1.0))

	_build_dark_shades()
	_build_landmarks()

	# 亮灯的屋子（§9.50）：每章重新武装。上一章若已被摇铃/站定解除，这里必须复位，
	# 否则「一间屋子只吸一次」会变成「一局只吸一次」。0 = 本章无此屋。
	var house_x := float(_data.get("lit_house_x", 0.0))
	if house_x > 0.0:
		# 吸附点取门前 40 px：魂停在门槛外，否则魂火正好压在门缝上，两者都读不清
		soul.lure_x = house_x - LURE_STOP_BACK
		soul.lure_radius = LURE_RADIUS
	else:
		soul.lure_x = -1.0

	_spawn_offerings()
	_build_gates()
	_build_bridge()
	_ghost_triggers = (_data.get("ghost_triggers", []) as Array).duplicate()

	# 规则提示带：按本章地标位置取，离开的章不带过来
	_rule_zones = _data.get("rules", [])
	_rule_key = ""
	_hint_key = ""

	# 玩家与魂回到本章起点：魂置于身后 FOLLOW_STOP 处，不触发掉队
	var spawn_x := 300.0
	player.global_position = Vector2(spawn_x, GROUND_Y)
	player.in_water = false  # 出生点不在溪里：不让上一章的状态带进来
	player.lamp.set_light_fade(0.0)  # 出生点不在暗区：不让上一章的压光状态带进来
	soul.global_position = Vector2(spawn_x - GameConfig.FOLLOW_STOP, GROUND_Y)
	soul.t_lost = 0.0
	soul.in_dark = false
	soul.lead_scale = 1.0
	soul.set_held(false)
	soul.send_to(-1.0)
	# captured 只在停用的亮灯屋子里出现；为真也一并释放，避免带着旧图的状态进新图
	if soul.captured:
		soul.release_from_house()

	# 地面与摄像机边界随本章长度走（.tscn 里的 5400 只是初值）。
	# Ground 留在原点，由 Shape 的局部 position 居中——否则两者偏移会叠加。
	var length := float(_data["length"])
	var ground_col := $Ground/Shape
	var shape := ground_col.shape as RectangleShape2D
	shape.size = Vector2(length, 60.0)
	$Ground.position.x = 0.0
	ground_col.position.x = length * 0.5
	var cam := player.get_node("Camera") as Camera2D
	cam.limit_right = int(length)
	cam.reset_smoothing()

	# 跨章状态（油/怨念/供品/红烛/rule_done/log）不动，只清界面残留
	hud.set_warning(false, false)
	hud.set_interact_hint(false)
	hud.set_rule_hint(false)

	# 跟过门的鬼：放到玩家身后重新开始追（必须在玩家复位之后）
	_resume_carried_ghost()


## 只清空章内节点与引用，不动 Player / Soul / HUD / Ground。
## 立即 free（不是 queue_free）：切场景后马上重建，不能让旧节点活到帧末与新节点重名并存。
func _clear_chapter() -> void:
	for child in _landmarks.get_children():
		_landmarks.remove_child(child)
		child.free()
	_dark_zones = []
	_gates = []
	_ghost_triggers = []
	_ghosts = []
	_paper = null
	_shards = []
	_bridge_planks = []


## 图一过门：黑幕淡入 → 暂停计时 → 装载图二 → 淡出 → 恢复计时
func _switch_chapter() -> void:
	if _switching or _chapter + 1 >= _chapters.size():
		return
	_switching = true
	GameClock.stop()  # 过场不计时：暂停的是时钟，灯油在 Lamp 里也随时钟停（见下）
	player.lamp.set_process(false)  # 过场不耗油、不烧灯
	_log_event("chapter_end", "name=%s t=%.2f oil=%.1f" % [
		_data["name"], GameConfig.T_LIMIT - GameClock.time_left, player.lamp.oil,
	])

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.add_child(_fade)
	add_child(layer)
	_fade.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_fade, "modulate:a", 1.0, 0.35)
	await tween.finished

	# 全黑后移交：把还在追的拦路鬼从 _landmarks 摘到持久层，否则 _clear_chapter() 会 free 掉它
	_carry_ghost_to_next_chapter()

	_load_chapter(_chapter + 1)
	_log_event("chapter_start", "name=%s oil=%.1f resentment=%.0f offering=%d candle=%d" % [
		_data["name"], player.lamp.oil, _resentment, _offerings, _candles,
	])

	var tween2 := create_tween()
	tween2.tween_property(_fade, "modulate:a", 0.0, 0.35)
	await tween2.finished
	layer.queue_free()
	_fade = null

	player.lamp.set_process(true)
	GameClock.running = true  # 恢复而非 restart：剩余时间、累计耗油都保留
	_switching = false


func _ready() -> void:
	RenderingServer.frame_pre_draw.connect(_align_water_reflection)
	_build_sky()          # 屏幕空间背景层：只建一次，跨章保留（同一夜的时辰连续流逝）
	_load_chapter(0)

	soul.setup(player.lamp)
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
	_update_sky()  # 时辰推进：月亮西沉 + 天色渐亮；只读倒计时，不参与任何判定
	_update_banner(delta)  # 魂幡显现动画与飘摆；只改自身 transform
	if _finished or _switching:
		return

	# 暗区：光锥被遮挡（视觉）+ 魂魄基础速度降低（判定）+ 腰间铃铛剧烈抖动（表现）
	var in_dark := _in_dark(player.global_position)
	if not in_dark:
		soul.lead_scale = 1.0
	elif _altar_lit and _in_zone(int(_data.get("altar_zone", -1))):
		soul.lead_scale = 1.0   # 牌坊前已点烛：这一处暗区不压光
	else:
		soul.lead_scale = GameConfig.dark_lead_scale(player.lamp.oil)
	soul.in_dark = in_dark
	player.in_dark = in_dark
	player.lamp.in_dark = in_dark

	# 灯光照不进暗区：光锥按「接近暗区的程度」衰减，边界处归零，并把同一事实写给每只威胁
	player.lamp.set_light_fade(_dark_light_factor(player.global_position))
	_update_hazard_dark()
	# 溪水：涉水降速 + 鬼在水中打折（§9.49）
	_update_water()

	# 收铃：按住铃把魂硬拽向灯，代价是持续耗油；油见底或怨念满致铃哑时，收铃立即失效
	var pulling: bool = player.holding_bell and player.lamp.oil > 0.0 and _bell_mute_timer <= 0.0
	soul.pulling = pulling
	if _hold_taboo_cd > 0.0:
		_hold_taboo_cd -= delta
	if pulling:
		player.lamp.drain(GameConfig.BELL_HOLD_OIL * delta)
		# 收铃也是出声：暗处按住铃同样犯忌，但按油耗节流（8 油 = 一次声 = +20 怨念）
		if in_dark and _hold_taboo_cd <= 0.0:
			_hold_taboo_cd = GameConfig.RESENTMENT_HOLD_COOLDOWN
			_trigger_huai_taboo("huai_hold")

	# 碎瓦：暗处的一段瓦片。走（110）与冲刺（200）都踩碎，只有慢走（70）/站定不响
	_check_shards()

	# 遣魂：魂到门环后停留够时长才落桥
	_update_send(delta)

	# 点灯：站定 2 s 蓄力（蓄力期间油照常烧）；完成才给不压牵引与镇魂
	_update_altar_charge(delta)
	# 火苗窜起 + 光晕淡入（纯表现；判定在蓄力完成帧已生效）
	_update_altar_light(delta)

	# 掉队警告：进入 STRAGGLE 即提示，t_lost 过 T_WARN 升级为紧急
	var straggling := soul.state == Soul.State.STRAGGLE
	hud.set_warning(straggling, straggling and soul.t_lost >= GameConfig.T_WARN)

	# 魂被门缝的光吸住：它停在门口不再跟随，HUD 不掉队、铃不抖，没有任何其它线索。
	# 实测（2026-11-17）停走型玩法会在门前静止 17.6 s 等一个不会回来的魂，故补一条文字。
	if not _lure_noticed and soul.lure_x >= 0.0 \
			and absf(soul.global_position.x - soul.lure_x) <= 6.0:
		_lure_noticed = true
		hud.flash_bell_notice("魂被光吸住")

	# 站定接魂（§9.50）：灯停在门前不动，魂自己会回神。这是免费解法，代价是时间不是油。
	# 判定要求玩家真的停住（velocity≈0）——「走过去」不算，这一点决定了它是不是真取舍。
	if soul.lure_x >= 0.0 and absf(player.velocity.x) <= 8.0 \
			and absf(player.global_position.x - soul.lure_x) <= LURE_PATIENT_RANGE:
		_lure_patient += delta
		if _lure_patient >= LURE_PATIENT_TIME:
			_lure_patient = 0.0
			soul.lure_x = -1.0
			hud.flash_bell_notice("魂回神了")
			_log_event("lure_patient", "x=%.0f" % player.global_position.x)
	else:
		_lure_patient = 0.0

	# 灯焰转青：计时结束自动恢复暖黄（只影响表现，不影响判定）
	if _blue_timer > 0.0:
		_blue_timer -= delta
		if _blue_timer <= 0.0:
			_close_blue_flame()

	# 铃哑：到点自动恢复，补一次复响提示（不耗油、不动怨念）
	if _bell_mute_timer > 0.0:
		_bell_mute_timer -= delta
		if _bell_mute_timer <= 0.0:
			_bell_mute_timer = 0.0
			hud.flash_bell_notice("铃 复 响")
			_log_event("bell_mute_end", "x=%.0f" % player.global_position.x)

	# 拦路鬼：越过触发点后从身后放出；逼近时玩家身体前倾
	_check_ghost_spawn()
	_update_threat()
	# 河童：只在「水中摇铃」时现身，抱住魂后等铃或灯来解（§9.49）
	_update_kappa(delta)
	# 跟过门的鬼：追到祠堂门口就被香火挡住
	_update_carried_ghost()

	# 交互提示：墓碑交供品、祠堂上供红烛，都只提示，等玩家按 E 同意
	_update_interact_hint()
	# 民俗规则提示：地标前先给「忌/宜」，让玩家能用常识推断，而不是靠试错
	_update_rule_hint()

	# 图一：走到过门线切场景（玩家先到、魂跟上才切，避免把魂甩在旧图）。
	# 图二：魂抵达才算（人先到不算）。玩家到门口自动停住等魂，
	# 否则玩家跑过终点会把魂甩出牵引半径，反而掉队。
	var goal_x := float(_data.get("goal_x", 0.0))
	var cut_x := float(_data.get("cut_x", 0.0))
	if goal_x > 0.0:
		if player.global_position.x > goal_x:
			player.global_position.x = goal_x
		if soul.global_position.x >= float(_data["goal_soul_x"]):
			_finish("WIN")
			return
	elif cut_x > 0.0 and player.global_position.x >= cut_x \
			and soul.global_position.x >= cut_x - GameConfig.FOLLOW_STOP - 24.0:
		_switch_chapter()
		return

	_sample_accum += delta
	if _sample_accum >= 0.5:
		_sample_accum = 0.0
		_sample()


# --- 摇铃：扣油与归位由这里协调，Player 只负责发信号 ---

func _on_bell_used() -> void:
	if _finished:
		return
	if _bell_mute_timer > 0.0:
		# 怨念满后的铃哑：不扣油、不归位，也不算「出声」犯忌
		hud.flash_bell_notice("铃 噤 声")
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

	# 溪中摇铃：铃声招河童（§9.49）。放在归位之后——同一次摇铃的 recall() 会清 held，
	# 所以河童要延迟到 KAPPA_EMERGE_TIME 之后才抓，否则会被自己这一声当场解除
	if _in_river(player.global_position.x):
		# 冒头中 / 沉回中 / 冷却中，这一声招不出东西：必须给提示，
		# 否则玩家只看到油被扣了、水面毫无反应，读起来就是「铃坏了」
		if not _trigger_kappa():
			hud.flash_bell_notice("水　下　无　声")
			_log_event("bell_water_quiet", "x=%.0f cd=%.2f" % [
				player.global_position.x, _kappa_cd,
			])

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
	for hazard in get_tree().get_nodes_in_group("hazards"):
		hazard.process_mode = Node.PROCESS_MODE_DISABLED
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
	hud.hide()
	result_panel.show_result(result, reason)


# --- 暗区：遮罩由判定区派生，几个判定区就画几块（单一真源） ---
#
# 2026-11-19 16:10 重做（上一版四层雾影因整批过重被回退）：改动收窄到最小可验证集，
# 判定仍读 _dark_zones 的硬矩形（y 0..1080），视觉只画三类**凸**多边形：
#   ① 主体：左右成对取点的竖向渐变条——地平线以上 α→0（天空与远山露出来），
#      越贴地越浓（0.0 → 0.62），消除「顶天立地黑柱」；
#   ② ③ 左右羽化条：判定区外 46 px，外缘全透明 → 内缘与主体同浓度，硬边化开。
# 全部由顶点色插值，矩形条带必为凸，无凹多边形三角剖分风险。
# 层级 z=5：高于光锥（Cone z=4，暗区要压光）、低于人物与建筑（z=6）。

const SHADE_COLOR := Color(0.02, 0.04, 0.10)  ## 冷夜影；纯黑在冷蓝夜空上像贴片
## 竖向浓度曲线：[y, 不透明度]。顶部全透明，贴地最浓
const SHADE_PROFILE := [
	[635.0, 0.0],
	[704.0, 0.015],
	[764.0, 0.065],
	[820.0, 0.17],
	[879.0, 0.32],
	[940.0, 0.45],
	[1080.0, 0.55],
]
const SHADE_FEATHER_MAX := 150.0  ## 左右羽化上限宽度，画在判定区之外，不参与判定
## 灯光照不进暗区（2026-11-21 按用户指令）：光锥从**羽化外缘**开始衰减，在**暗区边界处恰好归零**。
## 衰减跨度直接取 _shade_feather()，与遮罩开始变浓的位置完全同步，不另设常数（单一真源）。
## §9.46 修订：锥体层级抬到遮罩之上（z=7），不能再靠遮罩压盖，因此必须在边界处就把 α 收到 0，
## 否则暗区内会露出一块残楔。「进区后彻底无光」由 clamp 到 1 保证。


## 羽化宽度：由暗区自身宽度派生（500 px 的区 150、220 px 的区 121）
func _shade_feather(width: float) -> float:
	return clampf(width * 0.55, 60.0, SHADE_FEATHER_MAX)


## 灯锥的暗区衰减：0 = 完全照得进，1 = 完全照不进。
## 单向卷轴只从左侧进入，故只对左边界做渐变；走出右边界即「重见天光」，直接归零。
func _dark_light_factor(pos: Vector2) -> float:
	for zone in _dark_zones:
		var z: Rect2 = zone
		if pos.x >= z.position.x + z.size.x:
			continue
		var span := _shade_feather(z.size.x)  # 与遮罩羽化同宽：边界处恰好 1.0
		var from_x := z.position.x - span
		if pos.x <= from_x:
			continue
		return clampf((pos.x - from_x) / span, 0.0, 1.0)
	return 0.0


func _build_dark_shades() -> void:
	_dark_zones = []
	for pair in _data.get("dark", []):
		var x0: float = pair[0]
		var x1: float = pair[1]
		_dark_zones.append(Rect2(x0, 0.0, x1 - x0, 1080.0))
	for zone in _dark_zones:
		_draw_dark_zone(zone as Rect2)


## 一块暗区的视觉：主体渐变条与两侧羽化。只读 zone，不写回任何判定量。
func _draw_dark_zone(zone: Rect2) -> void:
	var x0 := zone.position.x
	var x1 := zone.position.x + zone.size.x
	_add_shade_band(x0, x1, 1.0, 1.0)
	# 羽化宽度按暗区自身宽度缩放：500 px 的区 150、220 px 的区 121，两章都不会显得过宽
	var feather := _shade_feather(zone.size.x)
	for side in [-1.0, 1.0]:
		var dir: float = float(side)   # 数组元素是 Variant，必须显式转型才能参与类型推断
		var edge: float = x0 if dir < 0.0 else x1
		var mid: float = edge + dir * feather * 0.5
		var far: float = edge + dir * feather
		_add_shade_band(edge, mid, 1.0, 0.55)   # 内段：全浓度 → 半浓度
		_add_shade_band(mid, far, 0.55, 0.0)    # 外段：半浓度 → 全透明


## 一条竖向渐变带：x_in 侧按 in_mix、x_out 侧按 out_mix 乘到 α 上（0 = 全透明）。
## 顶点按「左侧自上而下 → 右侧自下而上」排列，构成一个凸条带。
func _add_shade_band(x_in: float, x_out: float, in_mix: float, out_mix: float) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var n := SHADE_PROFILE.size()
	for i in range(n):
		var in_row: Array = SHADE_PROFILE[i]
		var in_y: float = in_row[0]
		var in_a: float = in_row[1]
		pts.append(Vector2(x_in, in_y))
		cols.append(Color(SHADE_COLOR.r, SHADE_COLOR.g, SHADE_COLOR.b, in_a * in_mix))
	for i in range(n - 1, -1, -1):
		var out_row: Array = SHADE_PROFILE[i]
		var out_y: float = out_row[0]
		var out_a: float = out_row[1]
		pts.append(Vector2(x_out, out_y))
		cols.append(Color(SHADE_COLOR.r, SHADE_COLOR.g, SHADE_COLOR.b, out_a * out_mix))
	var shade := Polygon2D.new()
	shade.polygon = pts
	shade.vertex_colors = cols
	shade.z_index = 5
	_landmarks.add_child(shade)


func _in_dark(pos: Vector2) -> bool:
	for zone in _dark_zones:
		var z: Rect2 = zone
		if z.has_point(pos):
			return true
	return false


# --- 地标：按概念图从左到右排布，纯参照物，无任何交互 ---

## 单件保留未裁切画布的原锚点，倍率从贴图像素换算到世界单位。
func _place_sprite(texture: Texture2D, point: Vector2, pivot: Vector2, density: float = 4.0, depth: int = 6) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.offset = -pivot
	sprite.position = point
	sprite.scale = Vector2.ONE * density
	sprite.z_index = depth
	_landmarks.add_child(sprite)
	return sprite


func _place_scene(scene: PackedScene, point: Vector2, depth: int = 6) -> void:
	var assembly := scene.instantiate() as Node2D
	assembly.position = point
	assembly.z_index = depth
	_landmarks.add_child(assembly)


func _place_animation(parent: Node2D, frames: SpriteFrames, clip: StringName, point: Vector2, pivot: Vector2, density: float, depth: int) -> AnimatedSprite2D:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.centered = false
	sprite.offset = -pivot
	sprite.position = point
	sprite.scale = Vector2.ONE * density
	sprite.z_index = depth
	parent.add_child(sprite)
	sprite.play(clip)
	return sprite


func _tile_strip(texture: Texture2D, origin: Vector2, extent: Vector2, tint: Color, depth: int, density: float = 4.0) -> void:
	var strip := _place_sprite(texture, origin, Vector2.ZERO, density, depth)
	strip.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	strip.region_enabled = true
	strip.region_rect = Rect2(Vector2.ZERO, extent / density)
	strip.self_modulate = tint


func _build_road(length: float) -> void:
	var verge: Texture2D
	var verge_y: float
	if _chapter == 0:
		verge = preload("res://assets/art/env/roadside/grave_verge.png")
		verge_y = GROUND_Y - 130.0
	else:
		verge = preload("res://assets/art/env/roadside/rural_verge.png")
		verge_y = GROUND_Y - 108.0
	_painted_strip(verge, 0.0, length, verge_y, -3, Color(0.78, 0.85, 0.94))
	var bridge = _data.get("bridge")
	if bridge == null:
		_road_segment(0.0, length)
	else:
		_road_segment(0.0, float(bridge["gap_from"]))
		_road_segment(float(bridge["gap_to"]), length)


func _road_segment(left: float, right: float) -> void:
	var width := right - left
	_tile_strip(preload("res://assets/art/common/cliff_face.png"), Vector2(left, GROUND_Y + 26), Vector2(width, 172), Color(0.53, 0.60, 0.69), 0)
	_tile_strip(preload("res://assets/art/common/ground_top.png"), Vector2(left, GROUND_Y), Vector2(width, 32), Color(0.76, 0.81, 0.86), 1)
	_painted_strip(preload("res://assets/art/env/roadside/night_path.png"), left, right, GROUND_Y - 29.0, 2, Color(0.90, 0.93, 0.96))


func _painted_strip(image: Texture2D, left: float, right: float, top: float, depth: int, tint: Color) -> void:
	var strip := _place_sprite(image, Vector2(left, top), Vector2.ZERO, 2.0, depth)
	strip.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	strip.region_enabled = true
	strip.region_rect = Rect2(left / 2.0, 0, (right - left) / 2.0, image.get_height())
	strip.self_modulate = tint


func _build_landmarks() -> void:
	_build_road(float(_data["length"]))
	var roadside := preload("res://scenes/art/cemetery_roadside.tscn") if _chapter == 0 else preload("res://scenes/art/village_roadside.tscn")
	_place_scene(roadside, Vector2(0, GROUND_Y), 0)

	# 村口小溪：只在本章有 river 键时建（图二 450–630）
	if _data.get("river") != null:
		_build_river()
		_build_kappa()

	for item in _data.get("landmarks", []):
		# 第 6 项是建筑类型；空串表示由专属函数整体绘制（目前只有神龛）
		var kind: String = item[5] if item.size() > 5 else "generic"
		if kind == "":
			continue
		# 第 7 项是牌面文字（可选），目前只有路牌用；不写则退回空串
		var plaque_text: String = str(item[6]) if item.size() > 6 else ""
		_build_landmark(kind, item[1], item[2], item[3], plaque_text)
		# 名称为空 = 不画浮动标签（路牌自己的牌面上已经有字）
		if kind in ["offering_table", "tombstone"] and str(item[0]) != "":
			var label_clearance := 60.0 if kind == "offering_table" else 36.0
			_add_label(item[0], item[1], GROUND_Y - item[3] - label_clearance)

	if float(_data.get("huai_x", 0.0)) > 0.0:
		_add_huai_tree()
	if float(_data.get("paper_x", 0.0)) > 0.0:
		_add_paper_man()
	if float(_data.get("shrine_x", 0.0)) > 0.0:
		_add_shrine()
	if float(_data.get("lit_house_x", 0.0)) > 0.0:
		_build_lit_house(float(_data["lit_house_x"]))
	if float(_data.get("banner_x", 0.0)) > 0.0:
		_add_soul_banner()
	if float(_data.get("altar_x", 0.0)) > 0.0:
		_add_altar()
	if _data.get("shards") != null:
		_build_shards()

	# 门：图一是过门切场景（中性色），图二是终点土地庙门（唯一暖色光源，C13）
	var goal_x := float(_data.get("goal_x", 0.0))
	var door_x := goal_x if goal_x > 0.0 else float(_data["cut_x"])
	_build_gatehouse(door_x, goal_x > 0.0)


## 纸人：被灯光连续照到 1.5 秒即活化追赶（判定在 PaperMan 内部，这里只负责装配与埋点）
func _add_paper_man() -> void:
	var x := float(_data["paper_x"])
	var paper: PaperMan = PAPER_MAN_SCENE.instantiate()
	paper.position = Vector2(x, GROUND_Y)
	paper.awakened.connect(_on_paper_awakened)
	_landmarks.add_child(paper)
	_paper = paper
	# 用字符串形式调 setup / connect：PaperMan 的签名与信号刚改过，
	# 不依赖编辑器脚本缓存是否已刷新
	paper.call("setup", player.lamp, player, soul)
	paper.connect("soul_grabbed", _on_soul_grabbed)
	_add_label("纸人", x, GROUND_Y - 232.0)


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
	_landmarks.add_child(ghost)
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


## 暗区里没有光：把「这只看不见灯」写进每个威胁自己身上。
## 判定放在各自脚本里（`_is_lit()` / 活化判定开头的 in_dark 短路），这里只做单一来源的写值。
func _update_hazard_dark() -> void:
	for ghost in _ghosts:
		if is_instance_valid(ghost):
			ghost.set("in_dark", _in_dark(ghost.global_position))
	if _paper != null and is_instance_valid(_paper):
		_paper.set("in_dark", _in_dark(_paper.global_position))


# ============================================================
# 村口小溪与河童（2026-11-21 按用户指令新增，§9.49）
# 溪流是地形：不改碰撞、不挡路，只改两件事——玩家涉水降到 V_SLOW，
# 鬼在水中追击速度打折。代价来自河童：只有「在溪里摇铃」才会招它。
# ============================================================

func _in_river(x: float) -> bool:
	return _river_to > _river_from and x >= _river_from and x <= _river_to


## 溪流视觉：下切的河床 + 分层水面 + 河岸土壁 + 涟漪 + 踏石 + 芦苇。z=4，压在人物（6）之下
## 地面在 GROUND_Y 以下还有 140 px，所以水面必须往下分层，否则会读成一块贴地的蓝垫子
func _build_river() -> void:
	var width := _river_to - _river_from
	var start := Vector2(_river_from, GROUND_Y)
	_place_sprite(preload("res://assets/art/village/stream_bed.png"), start, Vector2.ZERO, 2, 3)
	_tile_strip(preload("res://assets/art/village/stream_surface.png"), start, Vector2(width, 48), Color.WHITE, 4, 2.0)
	_place_sprite(preload("res://assets/art/village/stream_bank_left.png"), start, Vector2.ZERO, 2, 4)
	_place_sprite(preload("res://assets/art/village/stream_bank_right.png"), start + Vector2(width, 0), Vector2(48, 0), 2, 4)
	var fx := preload("res://assets/art/village/water_effects.tres")
	_place_animation(_landmarks, fx, &"ripple", start + Vector2(width * 0.52, 24), Vector2(24, 12), 2, 4)
	_place_sprite(preload("res://assets/art/village/step_stone_low.png"), start + Vector2(width * 0.32, 7), Vector2(16, 8), 2, 4)
	_place_sprite(preload("res://assets/art/village/step_stone_high.png"), start + Vector2(width * 0.69, 4), Vector2(16, 8), 2, 4)
	_water_reflection = _place_sprite(preload("res://assets/art/village/lamp_reflection.png"), start, Vector2(24, 12), 2, 4)
	_water_reflection.hide()
	_water_splash = _place_animation(_landmarks, fx, &"splash", start, Vector2(30, 16), 2, 6)
	_water_splash.stop()
	_water_splash.hide()
	_water_splash.animation_finished.connect(_water_splash.hide)


## 四个独立姿态共用水线锚点。
func _build_kappa() -> void:
	_kappa = Node2D.new()
	_kappa.z_index = 6
	_kappa.hide()
	_landmarks.add_child(_kappa)
	_kappa_art = _place_animation(_kappa, preload("res://assets/art/village/kappa_poses.tres"), &"peek", Vector2(0, -KAPPA_BASE_Y), Vector2(40, 60), 2, 0)
	_kappa_palm = Marker2D.new()
	_kappa_art.add_child(_kappa_palm)


func _splash_at(x: float) -> void:
	_water_splash.position = Vector2(clampf(x, _river_from + 16, _river_to - 16), GROUND_Y + 6)
	_water_splash.show()
	_water_splash.stop()
	_water_splash.play(&"splash")


## 溪水：把「是否涉水」写进玩家与每只鬼。判定在各自脚本里，这里只做单一来源的写值
func _update_water() -> void:
	if _river_to <= _river_from:
		return
	var wading := _in_river(player.global_position.x)
	if wading != player.in_water:
		_splash_at(player.global_position.x)
		_log_event("river_enter" if wading else "river_exit", "x=%.0f" % player.global_position.x)
	player.in_water = wading
	for ghost in _ghosts:
		if is_instance_valid(ghost):
			ghost.set("water", _in_river(ghost.global_position.x))


## 等当前显示帧的握点更新完再投到水面。两岸各收 26 W，熄灯时不留暖斑。
func _align_water_reflection() -> void:
	if not is_instance_valid(_water_reflection):
		return
	var light := player.lamp.get_node("Light") as PointLight2D
	_water_reflection.visible = player.in_water and light.visible
	if _water_reflection.visible:
		var x := clampf(light.global_position.x, _river_from + 26, _river_to - 26)
		_water_reflection.position = Vector2(x, GROUND_Y + 25)


## 河童状态机：0 潜伏 → 1 冒头（0.45 s）→ 2 抱魂（2 s）→ 3 沉回（0.6 s）
func _update_kappa(delta: float) -> void:
	if _kappa == null or not is_instance_valid(_kappa):
		return
	if _kappa_cd > 0.0:
		_kappa_cd -= delta
	match _kappa_state:
		1:
			_kappa_t += delta
			var rise := clampf(_kappa_t / GameConfig.KAPPA_EMERGE_TIME, 0.0, 1.0)
			_kappa.position.y = GROUND_Y + KAPPA_BASE_Y + KAPPA_DEPTH * (1.0 - rise)
			if rise < 0.30:
				_kappa_art.animation = &"peek"
			elif rise < 0.66:
				_kappa_art.animation = &"rise"
			else:
				_kappa_art.animation = &"reach"
			if _kappa_t >= GameConfig.KAPPA_EMERGE_TIME:
				_kappa.position.y = GROUND_Y + KAPPA_BASE_Y
				if _in_river(soul.global_position.x) \
						and absf(soul.global_position.x - _kappa.global_position.x) <= KAPPA_GRAB_RANGE:
					_grip_soul()
				else:
					_kappa_state = 3
					_kappa_t = 0.0
		2:
			_kappa_t += delta
			if not soul.held:
				# 又被摇了一次铃（recall 清 held）或别的机制解开：直接沉回去
				_kappa_state = 3
				_kappa_t = 0.0
			elif _kappa_lit():
				soul.set_held(false)
				hud.flash_bell_notice("火　逼退了它")
				_log_event("kappa_retreat", "x=%.0f" % _kappa.global_position.x)
				_kappa_state = 3
				_kappa_t = 0.0
			elif _kappa_t >= GameConfig.KAPPA_HOLD_TIME:
				soul.set_held(false)
				_log_event("kappa_release", "d=%.0f" % soul.distance_to_lamp())
				_kappa_state = 3
				_kappa_t = 0.0
			if _kappa_state == 3:
				soul.end_grip(_kappa_palm)
		3:
			_kappa_t += delta
			var sink := clampf(_kappa_t / GameConfig.KAPPA_SINK_TIME, 0.0, 1.0)
			_kappa.position.y = GROUND_Y + KAPPA_BASE_Y + KAPPA_DEPTH * sink
			_kappa_art.animation = &"rise" if sink < 0.38 else &"peek"
			_kappa.modulate.a = 1.0 - 0.9 * sink
			if _kappa_t >= GameConfig.KAPPA_SINK_TIME:
				_kappa_state = 0
				_kappa_t = 0.0
				_kappa.visible = false
				_kappa.modulate.a = 1.0
				_kappa_cd = GameConfig.KAPPA_COOLDOWN


## 溪中摇铃：招河童。延迟到冒头结束才抓，避开同一次摇铃的归位（见 _update_kappa 分支 1）
## 返回 false = 这一声没招出任何东西（冒头中 / 沉回中 / 冷却中），由调用方给提示
## 抱魂中（state 2）返回 true：recall() 已解开 held，这一声是有效的，不该报「没动静」
func _trigger_kappa() -> bool:
	if _kappa == null or not is_instance_valid(_kappa):
		return false
	if _kappa_state == 2:
		return true
	if _kappa_state != 0 or _kappa_cd > 0.0:
		return false
	# 河童从魂的身后冒出来：贴得太近会和魂火叠在一起，读不出两只东西
	var x := clampf(soul.global_position.x - 52.0, _river_from + 20.0, _river_to - 20.0)
	_kappa.position = Vector2(x, GROUND_Y + KAPPA_BASE_Y + KAPPA_DEPTH)
	_kappa.modulate.a = 1.0
	# 以玩家和岸线之间的空位安排头盘、下掌和魂。只挪贴图，判定根、灯距和水线不动。
	var keeper_x := player.global_position.x
	if x > player.lamp.global_position.x:
		# 靠左岸反身时，灯在左，河童从身后向右伸手。
		_kappa_art.flip_h = true
		_kappa_art.position.x = maxf(0.0, keeper_x + 44.0 - x)
	elif x - _river_from < 44.0:
		# 岸太窄，向外托魂，背甲仍搭在水沿。
		_kappa_art.flip_h = false
		_kappa_art.position.x = clampf(keeper_x - 46.0 - x, -34.0, 0.0)
	else:
		_kappa_art.flip_h = true
		_kappa_art.position.x = -12.0
	# 刚踏入第一块石时没有足够的横向空隙，让头盘从衣摆前露出。
	_kappa_art.z_index = 1 if absf(_kappa_art.global_position.x - keeper_x) < 38.0 else 0
	# 下掌相对水线锚点 (40,60) 的原图偏移。flip_h 只翻贴图，手点同步翻转。
	_kappa_palm.position = Vector2(21 if _kappa_art.flip_h else -21, -17)
	_kappa_art.animation = &"peek"
	_splash_at(x)
	_kappa.visible = true
	_kappa_state = 1
	_kappa_t = 0.0
	_log_event("kappa_emerge", "x=%.0f" % x)
	return true


## 抱住魂：2 s 内不跟灯、掉队计时照走；再摇一次铃或同向灯照都能解开
func _grip_soul() -> void:
	soul.set_held(true)
	_kappa_art.animation = &"hold"
	soul.show_kappa_contact(_kappa_palm)
	_kappa_state = 2
	_kappa_t = 0.0
	hud.flash_bell_notice("水　里　有　东　西")
	_add_resentment(GameConfig.RESENTMENT_KAPPA, "kappa_grab")
	_log_event("kappa_grab", "x=%.0f d=%.0f" % [
		_kappa.global_position.x, soul.distance_to_lamp(),
	])


## 灯照同向且够近 → 逼退（与拦路鬼同一套判据：方向、照射距离、暗区无光）
func _kappa_lit() -> bool:
	if _kappa == null or _in_dark(_kappa.global_position):
		return false
	var d := absf(_kappa.global_position.x - player.lamp.global_position.x)
	if d > player.lamp.effective_reach():
		return false
	return signf(_kappa.global_position.x - player.lamp.global_position.x) == signf(player.facing_dir)


func _on_ghost_caught() -> void:
	_log_event("ghost_catch", "d=%.0f" % soul.distance_to_lamp())
	_add_resentment(GameConfig.RESENTMENT_GHOST, "ghost_catch")


# --- 跨章追击：图一那只拦路鬼跟着过门，追到祠堂门口被香火挡住 ---
# 三条约束：① 不能留在 _landmarks 下（_clear_chapter 会 free 掉）；
# ② 过场 0.7 s 里 GameClock 停了但 _physics_process 照跑，必须冻结；
# ③ 只带走「还在追」的，被甩到 800 px 外的视为甩脱，不带（甩掉这个玩法才有回报）。

## 过门移交（切场景全黑时调用）：把还在追的鬼从章内层摘到持久层。
func _carry_ghost_to_next_chapter() -> void:
	_carried_ghost = null
	var carried_d := 0.0
	for ghost in _ghosts:
		if not is_instance_valid(ghost):
			continue
		var d := absf(ghost.global_position.x - player.global_position.x)
		if d > GHOST_CARRY_MAX_DIST:
			continue
		_carried_ghost = ghost
		carried_d = d
		break
	if _carried_ghost == null:
		return
	_carried_ghost.set_physics_process(false)
	var from_parent := _carried_ghost.get_parent()
	if from_parent != null:
		from_parent.remove_child(_carried_ghost)
	_persistent.add_child(_carried_ghost)
	_ghosts.erase(_carried_ghost)
	_log_event("ghost_carry", "d=%.0f oil=%.1f" % [carried_d, player.lamp.oil])


## 本章装载完成后复位：固定放到玩家身后 GHOST_SPAWN_BACK，而不是沿用上一章的相对位置
## （图二开头玩家在 300，沿用会让鬼跑到负坐标）。
func _resume_carried_ghost() -> void:
	if _carried_ghost == null or not is_instance_valid(_carried_ghost):
		_carried_ghost = null
		return
	_carried_ghost.global_position = Vector2(
		player.global_position.x - GHOST_SPAWN_BACK, GROUND_Y
	)
	_carried_ghost.set_physics_process(true)
	if not _ghosts.has(_carried_ghost):
		_ghosts.append(_carried_ghost)
	_log_event("ghost_follow", "x=%.0f chapter=%s" % [
		_carried_ghost.global_position.x, _data["name"],
	])


## 追到祠堂之前就散。判定只用一个界：鬼或玩家任一越过 disperse_x。
## 是否报幕看「鬼还在不在画面里」（距玩家 300 px 内）——
## 贴身追到的会被玩家看见，值得报；被冲刺甩在画面外的静默移除，否则是空口报幕。
func _update_carried_ghost() -> void:
	if _carried_ghost == null or not is_instance_valid(_carried_ghost):
		_carried_ghost = null
		return
	var disperse_x := float(_data.get("ghost_disperse_x", 0.0))
	if disperse_x <= 0.0:
		return
	var ghost_x := _carried_ghost.global_position.x
	var player_x := player.global_position.x
	if ghost_x < disperse_x and player_x < disperse_x:
		return
	_disperse_carried_ghost(absf(ghost_x - player_x) <= 300.0)


## 消散：先停判定，再淡出释放。只改视觉与节点生命周期，不碰怨念/油/时间。
## announce = true 时才弹台词——被玩家甩在画面外的那种消散不该报幕。
func _disperse_carried_ghost(announce: bool) -> void:
	var ghost := _carried_ghost
	_carried_ghost = null
	if ghost == null or not is_instance_valid(ghost):
		return
	ghost.set_physics_process(false)
	_ghosts.erase(ghost)
	if announce:
		hud.flash_bell_notice("香火　把它挡在门外")
	_log_event("ghost_disperse", "x=%.0f player=%.0f announce=%s" % [
		ghost.global_position.x, player.global_position.x, str(announce),
	])
	var tw := create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, GHOST_DISPERSE_FADE)
	await tw.finished
	if is_instance_valid(ghost):
		ghost.queue_free()


# ============================================================
# 夜空与时辰（2026-11-19：背景 + 月亮代表时辰，纯表现零判定）
# 屏幕空间 CanvasLayer：摄像机跟随玩家，世界坐标的天空会被甩出画面。
# 一局 = 一夜：t=0 深夜 → t=1 拂晓，呼应结算文案「天亮鸡鸣」。
# ============================================================

const SKY_NIGHT := Color("#2d405c")   ## 深夜天顶
const SKY_DAWN := Color(0.36, 0.34, 0.40)    ## 拂晓天顶（灰青泛白）
const MOON_START := Vector2(1580.0, 250.0)   ## 开局月亮位置（右上）
const MOON_END := Vector2(360.0, 470.0)      ## 拂晓月亮位置（左下，西沉）


func _build_sky() -> void:
	_sky_layer = CanvasLayer.new()
	_sky_layer.layer = -10  # 在世界之下、不随摄像机移动；HUD(layer 0) 仍在其上
	add_child(_sky_layer)

	# 天顶底色：整屏矩形，颜色由 _update_sky 按 t 从深夜插值到拂晓
	_sky_base = Polygon2D.new()
	_sky_base.self_modulate = SKY_NIGHT
	_sky_base.polygon = PackedVector2Array([
		Vector2(0, 0), Vector2(1920, 0), Vector2(1920, 1080), Vector2(0, 1080),
	])
	# 地平线取 D09 黛山色，天顶压暗；拂晓时保留由下而上的天光。
	var zenith := Color(0.44, 0.48, 0.55)
	_sky_base.vertex_colors = PackedColorArray([zenith, zenith, Color.WHITE, Color.WHITE])
	_sky_layer.add_child(_sky_base)

	# 星点：固定伪随机分布在上半屏，拂晓前渐隐
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261119
	for i in range(46):
		var s := Polygon2D.new()
		s.color = Color(0.88, 0.90, 1.0, rng.randf_range(0.35, 0.85))
		var p := Vector2(rng.randf_range(40.0, 1880.0), rng.randf_range(30.0, 620.0))
		var r := rng.randf_range(1.5, 3.2)
		s.position = p
		s.polygon = PackedVector2Array([
			Vector2(-r, 0), Vector2(0, -r), Vector2(r, 0), Vector2(0, r),
		])
		_sky_stars.append(s)
		_sky_layer.add_child(s)

	# 月盘、微弱的月晕与原时钟一起西沉
	_moon = Node2D.new()
	_sky_layer.add_child(_moon)
	_moon_disc = ColorRect.new()
	_moon_disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moon_disc.position = Vector2(-96, -96)
	_moon_disc.size = Vector2(192, 192)
	var moonlight := ShaderMaterial.new()
	moonlight.shader = preload("res://assets/art/env/parallax/moon.gdshader")
	_moon_disc.material = moonlight
	_moon.add_child(_moon_disc)

	var weather := FastNoiseLite.new()
	weather.seed = 5639
	weather.frequency = 0.012
	weather.fractal_octaves = 4
	var field := NoiseTexture2D.new()
	field.width = 512
	field.height = 256
	field.seamless = true
	field.noise = weather
	var clouds := ColorRect.new()
	clouds.name = "NightClouds"
	clouds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clouds.size = Vector2(1920,1080)
	var cloud_material := ShaderMaterial.new()
	cloud_material.shader = preload("res://assets/art/env/parallax/night_clouds.gdshader")
	cloud_material.set_shader_parameter("weather", field)
	clouds.material = cloud_material
	_sky_layer.add_child(clouds)


## 每帧按剩余时间推进时辰：月亮由右上向西沉到左下，天色渐亮、星渐隐、月转暖白。
func _update_sky() -> void:
	if _sky_layer == null or GameConfig.T_LIMIT <= 0.0:
		return
	var t := clampf(1.0 - GameClock.time_left / GameConfig.T_LIMIT, 0.0, 1.0)
	if _sky_base != null:
		_sky_base.self_modulate = SKY_NIGHT.lerp(SKY_DAWN, t)
	if _moon != null:
		_moon.position = MOON_START.lerp(MOON_END, t)
		if _moon_disc != null:
			_moon_disc.color = Color(0.81, 0.84, 0.83).lerp(Color(0.91, 0.84, 0.73), t)
	for s in _sky_stars:
		var star := s as Polygon2D
		if star != null:
			star.modulate.a = clampf(1.0 - t * 1.6, 0.0, 1.0)


# ============================================================
# 未列入两图美术配置的通用石碑与后备色块。

var C_WALL := Color(0.60, 0.52, 0.41)       ## 黄土墙
var C_STONE := Color(0.54, 0.53, 0.49)      ## 青石
var C_STONE_DARK := Color(0.35, 0.34, 0.33)

## 任意多边形：pts 为世界坐标点列
func _pl(parent: Node2D, pts: Array, color: Color, z: int = 6) -> Polygon2D:
	var p := Polygon2D.new()
	p.color = color
	p.z_index = z
	var pa := PackedVector2Array()
	for v in pts:
		pa.append(v as Vector2)
	p.polygon = pa
	parent.add_child(p)
	return p


## 轴对齐矩形：x/y 为左上角
func _rect(parent: Node2D, x: float, y: float, w: float, h: float, color: Color, z: int = 6) -> Polygon2D:
	return _pl(parent, [
		Vector2(x, y), Vector2(x + w, y),
		Vector2(x + w, y + h), Vector2(x, y + h),
	], color, z)


## 凸椭圆：按角度均分取点，保证 Godot 三角剖分完整（旧版手写 8 点为凹多边形，
## 剖分后只剩一块三角亮斑）。仅表现层用，圆心为局部原点。
func _make_ellipse(rx: float, ry: float, segments: int = 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var step := TAU / float(segments)
	for i in range(segments):
		var a := step * float(i)
		pts.append(Vector2(cos(a) * rx, sin(a) * ry))
	return pts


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


# --- 具体地标：全部以坐标表的 (中心 x, 宽, 高) 为唯一输入，不改任何判定量 ---

## 分发器：kind → 建筑绘制。未知类型退回旧色块，避免数据表加错字导致地标消失
## plaque_text 只在路牌上用（牌面文字由数据表给，不再写死）
func _build_landmark(kind: String, cx: float, w: float, h: float, plaque_text: String = "") -> void:
	var foot := Vector2(cx, GROUND_Y)
	match kind:
		"road_sign":
			if plaque_text == "墓地":
				_place_scene(preload("res://scenes/art/cemetery_sign.tscn"), foot)
			else:
				_place_scene(preload("res://scenes/art/village_sign.tscn"), foot)
		"offering_table":
			_place_sprite(preload("res://assets/art/cemetery/offering_table.png"), foot, Vector2(55, 46), 2.0)
		"tombstone":
			_place_sprite(preload("res://assets/art/cemetery/tombstone_gate.png"), foot, Vector2(38, 100), 2.0)
		"ancestral_hall":
			_place_scene(preload("res://scenes/art/ancestral_hall.tscn"), foot)
		"archway":
			_place_scene(preload("res://scenes/art/archway.tscn"), foot)
		"temple":
			_place_scene(preload("res://scenes/art/earth_temple.tscn"), foot)
		"stone_tablet":
			_build_stone_tablet(cx, GROUND_Y, w, h)
		_:
			_landmarks.add_child(_make_block(cx, w, h, C_WALL))


## 石敢当：石基 + 上窄下宽的碑身 + 兽面双角 + 竖排刻字
## 2026-11-20 停用：图一改读墓地后，2100 的门禁换成墓碑（kind="tombstone"）。
## 墓地里不摆镇宅石，故无任何章引用此 kind。代码保留备用。
func _build_stone_tablet(cx: float, bottom: float, w: float, h: float) -> void:
	_rect(_landmarks, cx - w * 0.5 - 10.0, bottom - 14.0, w + 20.0, 14.0, C_STONE_DARK)
	_pl(_landmarks, [
		Vector2(cx - w * 0.5 + 4.0, bottom - h + 18.0),
		Vector2(cx - w * 0.5 + 18.0, bottom - h),
		Vector2(cx + w * 0.5 - 18.0, bottom - h),
		Vector2(cx + w * 0.5 - 4.0, bottom - h + 18.0),
		Vector2(cx + w * 0.5, bottom - 12.0),
		Vector2(cx - w * 0.5, bottom - 12.0),
	], C_STONE)
	_pl(_landmarks, [
		Vector2(cx - 20.0, bottom - h + 16.0), Vector2(cx - 12.0, bottom - h + 30.0),
		Vector2(cx - 4.0, bottom - h + 16.0),
	], C_STONE_DARK)
	_pl(_landmarks, [
		Vector2(cx + 4.0, bottom - h + 16.0), Vector2(cx + 12.0, bottom - h + 30.0),
		Vector2(cx + 20.0, bottom - h + 16.0),
	], C_STONE_DARK)
	var t := Label.new()
	t.text = "石\n敢\n当"
	t.size = Vector2(w, h - 40.0)
	t.position = Vector2(cx - w * 0.5, bottom - h + 30.0)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 19)
	t.add_theme_color_override("font_color", Color(0.22, 0.21, 0.20))
	t.z_index = 6
	_landmarks.add_child(t)


## 门楼：图一是过门切场景（青石框），图二是终点庙门（暖光，C13 唯一暖色光源）
func _build_gatehouse(cx: float, warm: bool) -> void:
	var gate := preload("res://scenes/art/temple_gate.tscn") if warm else preload("res://scenes/art/cemetery_exit.tscn")
	_place_scene(gate, Vector2(cx, GROUND_Y))


## 神龛：瓦顶 + 龛内暗腔 + 立柱 + 神位牌 + 香案 + 案上红烛（坐标由表驱动）。
## 除红烛外均为静态景物，不触发任何规则（C14）。
func _add_shrine() -> void:
	var x := float(_data["shrine_x"])
	_place_scene(preload("res://scenes/art/shrine.tscn"), Vector2(x, GROUND_Y))
	_spawn_red_candles(x, GROUND_Y - 92.0)


# --- 红烛：神龛香案上的可拾取物，拾取即消失 ---

## 用内建类型 + 字符串信号连接：不依赖 RedCandle 的 class_name 注册时机
## （class_name 依赖编辑器扫描结果，新脚本首次运行前可能尚未进入全局类缓存）
## 香案上只放一支红烛（用户指令：供品数量减到各一份）
func _spawn_red_candles(center_x: float, top_y: float) -> void:
	var candle: Node2D = RED_CANDLE_SCENE.instantiate()
	candle.position = Vector2(center_x, top_y)
	# 红烛原本 z=1，会被新神龛的暗腔/香案（z=6）盖住；抬到 7 才看得见。
	# Area2D 的拾取判定与 z 无关，所以只改视觉层级。
	candle.z_index = 7
	candle.connect("picked_up", _on_red_candle_picked)
	_landmarks.add_child(candle)


func _on_red_candle_picked(candle: Node2D) -> void:
	_candles += 1
	hud.set_offering(_offerings, _candles)
	_log_event("red_candle", "count=%d x=%.0f" % [_candles, candle.position.x])


# --- 牌坊烛台：石座 + 未点亮时不可见的火苗（按 E 点烛后窜起，并亮起暖光晕） ---

func _add_altar() -> void:
	var x := float(_data["altar_x"])
	_place_sprite(preload("res://assets/art/village/candle_altar.png"), Vector2(x, GROUND_Y), Vector2(23, 80), 2.0)
	var wick := Vector2(x, GROUND_Y - 88.0)
	_altar_glow = Polygon2D.new()
	_altar_glow.color = Color(0.95, 0.71, 0.37)
	_altar_glow.z_index = 6
	_altar_glow.position = wick
	_altar_glow.polygon = _make_ellipse(36, 27)
	_altar_glow.modulate.a = 0.0
	_altar_glow.hide()
	_landmarks.add_child(_altar_glow)
	_altar_flame = Node2D.new()
	_altar_flame.position = wick
	_altar_flame.z_index = 6
	_altar_flame.hide()
	_landmarks.add_child(_altar_flame)
	_place_animation(_altar_flame, preload("res://assets/art/common/lantern_flames.tres"), &"flame_warm", Vector2.ZERO, Vector2(4, 15), 2.0, 0)


# --- 亮灯的屋子（§9.50）：一间还点着灯的民居，门缝的光会把魂吸住 ---

## 民居：台基 + 土墙 + 瓦顶 + 两扇亮窗 + 门缝暖光 + 洒到地上的光斑。
## 村口的门扇以提灯人的站姿为参照，屋壳和门窗共用台基底心。
## 窗口与门缝的暖光是本机制唯一的视觉诱因：「屋里有人」→ 魂不肯走。
## 全部 z=6（与地标同层），门缝最后加所以压在门洞与门框之上；地面光斑 z=5，让玩家踩在光上。
func _build_lit_house(cx: float) -> void:
	_place_scene(preload("res://scenes/art/lit_house.tscn"), Vector2(cx, GROUND_Y))


# --- 槐树禁忌：槐下摇铃 → 铃声闷响、灯焰转青、怨念增加、魂幡显现 ---

const BANNER_REVEAL_TIME := 0.55  ## 魂幡自上方飘落的时长（纯表现）

## 魂幡（2026-11-19 重做）：悬在半空的招魂幡，不落地。
## 结构：横杆悬于 y=GROUND_Y-372，两端细索向上收拢到一点再渐隐（读作「被无形之物提着」），
## 幡布自横杆垂下 226 px，两侧各一条细飘带。初始隐藏，首次槐下摇铃才自上方飘落淡入。
## 全部挂在 root 下，root.z_index=6（暗区遮罩 5 之上，因此暗处也能看见）。纯表现，零判定。
func _add_soul_banner() -> void:
	_banner = Node2D.new()
	_banner.z_index = 5
	_banner.hide()
	_landmarks.add_child(_banner)
	var bar := Vector2(float(_data["banner_x"]), GROUND_Y - 372.0)
	_place_animation(_banner, preload("res://assets/art/cemetery/banner_actions.tres"), &"huai_banner_sway", bar, Vector2(20.5, 55), 4.0, 0)


## 魂幡的显现与飘摆：只改自身 transform / modulate，不参与任何判定。
func _update_banner(delta: float) -> void:
	if _banner == null or not _banner.visible or _banner_reveal >= 1.0:
		return
	_banner_reveal = minf(_banner_reveal + delta / BANNER_REVEAL_TIME, 1.0)
	var ease := 1.0 - pow(1.0 - _banner_reveal, 3.0)
	_banner.position.y = -64.0 * (1.0 - ease)
	_banner.modulate.a = ease


## 槐下摇铃的四项表现：闷响提示、灯焰转青、怨念累加、魂幡显现
func _trigger_huai_taboo(source: String = "huai_bell") -> void:
	player.lamp.set_flame_blue(true)
	hud.set_flame_blue(true)
	_blue_timer = GameConfig.BLUE_FLAME_TIME
	if _banner != null and not _banner.visible:
		# 首次显现：自上方飘落淡入（见 _update_banner）
		_banner.visible = true
		_banner_reveal = 0.0
		_banner.position.y = -64.0
		_banner.modulate.a = 0.0
	hud.flash_bell_notice("铃声闷响")
	_log_event("huai_taboo", "x=%.0f" % player.global_position.x)
	_add_resentment(GameConfig.RESENTMENT_BELL, source)


# --- 暗区碎瓦：重步即出声，与「暗处忌出声」同源 ---

## 碎瓦带：暗区里唯一需要「轻步」通过的一段。
## 三种瓦片沿原判定带错落排布，触发时各自提亮。
func _build_shards() -> void:
	var scatter := [preload("res://assets/art/cemetery/roof_shard_00.png"), preload("res://assets/art/cemetery/roof_shard_01.png"), preload("res://assets/art/cemetery/roof_shard_02.png")]
	var bounds: Array = _data["shards"]
	for i in range(9):
		var x := lerpf(float(bounds[0]) + 6.0, float(bounds[1]) - 6.0, i / 8.0)
		var point := Vector2(x, GROUND_Y + [2, 7, 1, 4][i % 4])
		_shards.append(_place_sprite(scatter[i % 3], point, Vector2(3, 3), 4, 6))


## 每趟最多响一次：走与冲刺都踩碎，只有慢走/站定不响；离开带子后重新武装
func _check_shards() -> void:
	if _data.get("shards") == null:
		return
	var from_x: float = _data["shards"][0]
	var to_x: float = _data["shards"][1]
	var px := player.global_position.x
	var inside := px >= from_x and px <= to_x
	if not inside:
		_shard_armed = true
		return
	if not _shard_armed:
		return
	if absf(player.velocity.x) < GameConfig.V_WALK - 1.0:
		return  # 慢走 70 与站定不碎：走 110 与冲刺 200 都踩响
	_shard_armed = false
	_trigger_shard()


func _trigger_shard() -> void:
	hud.flash_bell_notice("脚下瓦片响了")
	_add_resentment(GameConfig.RESENTMENT_SHARD, "shard")
	_log_event("shard", "x=%.0f" % player.global_position.x)
	for shard in _shards:
		var tw := shard.create_tween()
		tw.tween_property(shard, "self_modulate", Color(1.65, 1.45, 1.20), 0.06)
		tw.tween_property(shard, "self_modulate", Color.WHITE, 0.35)


# --- 怨念与铃哑：四条来源都是「做错事」，满阈值让铃暂时哑掉 ---

## 累加怨念并刷新 HUD；满阈值触发铃哑（每局一次）
func _add_resentment(amount: float, source: String) -> void:
	if _bell_mute_seen or amount <= 0.0:
		return
	_resentment = minf(_resentment + amount, GameConfig.RESENTMENT_THRESHOLD)
	hud.set_resentment(_resentment, GameConfig.RESENTMENT_THRESHOLD)
	_log_event("resentment", "%s +%.0f total=%.0f" % [source, amount, _resentment])
	if _resentment >= GameConfig.RESENTMENT_THRESHOLD:
		if _altar_ward:
			# 烛火镇魂：挡下这一次铃哑，怨念归零；不设 _bell_mute_seen，下次仍可触发
			_altar_ward = false
			_resentment = 0.0
			hud.set_resentment(0.0, GameConfig.RESENTMENT_THRESHOLD)
			hud.flash_bell_notice("烛火镇魂")
			_log_event("altar_ward", "blocked_bell_mute source=%s" % source)
		else:
			_start_bell_mute()


## 铃哑：短时间内短按与收铃都失效且不耗油；魂不再被拉走，玩家仍可停走自救
func _start_bell_mute() -> void:
	_bell_mute_seen = true
	_bell_mute_timer = GameConfig.BELL_MUTE_TIME
	hud.flash_bell_notice("铃 噤 声")
	_log_event("bell_mute", "x=%.0f duration=%.1f" % [
		player.global_position.x, GameConfig.BELL_MUTE_TIME,
	])


func _close_blue_flame() -> void:
	_blue_timer = 0.0
	player.lamp.set_flame_blue(false)
	hud.set_flame_blue(false)


# --- 门禁：身后一道不可见静态墙，提交供品后移除（两处共用一套逻辑） ---

func _build_gates() -> void:
	_gates = []
	for def in _data.get("gates", []):
		var body := StaticBody2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(24.0, 640.0)
		var shape := CollisionShape2D.new()
		shape.shape = rect
		body.add_child(shape)
		body.position = Vector2(float(def["x"]) + 60.0, GROUND_Y - 320.0)
		_landmarks.add_child(body)
		_gates.append({"def": def, "wall": body, "opened": false})


## 断桥：断口 + 两侧断茬 + 对岸门环 + 三块待落的桥板。
## 本作没有跳跃与重力，所以「断」只表达为一道空气墙 + 一段没有桥面的深渊；过法只有遣魂。
func _build_bridge() -> void:
	if _data.get("bridge") == null:
		return
	var b: Dictionary = _data["bridge"]
	var gap_from: float = b["gap_from"]
	var gap_to: float = b["gap_to"]
	var wall_x: float = b["wall"]
	var switch_x: float = b["switch"]
	# 深渊：比天空更黑，且一直黑到屏幕底——桥面缺口才读得出来
	var void_poly := Polygon2D.new()
	void_poly.z_index = 4   # 压在地面（0）之上、地标（6）之下
	void_poly.color = Color(0.03, 0.035, 0.05)
	void_poly.polygon = PackedVector2Array([
		Vector2(gap_from, GROUND_Y - 2.0), Vector2(gap_to, GROUND_Y - 2.0),
		Vector2(gap_to, 1080.0), Vector2(gap_from, 1080.0),
	])
	_landmarks.add_child(void_poly)

	_place_sprite(preload("res://assets/art/common/cliff_right.png"), Vector2(gap_from - 2, GROUND_Y + 4), Vector2(16, 0), 4, 4)
	_place_sprite(preload("res://assets/art/common/cliff_left.png"), Vector2(gap_to + 2, GROUND_Y + 4), Vector2.ZERO, 4, 4)
	_place_sprite(preload("res://assets/art/village/bridge_abutment_left.png"), Vector2(gap_from, GROUND_Y), Vector2(17, 2), 2)
	_place_sprite(preload("res://assets/art/village/bridge_abutment_right.png"), Vector2(gap_to, GROUND_Y), Vector2(15, 2), 2)
	_place_sprite(preload("res://assets/art/village/bridge_ring_post.png"), Vector2(switch_x, GROUND_Y), Vector2(10, 56), 2)
	_place_sprite(preload("res://assets/art/village/bridge_ring.png"), Vector2(switch_x, GROUND_Y - 104), Vector2(3, 3))
	var boards := [
		preload("res://assets/art/village/bridge_plank_left.png"),
		preload("res://assets/art/village/bridge_plank_middle.png"),
		preload("res://assets/art/village/bridge_plank_right.png"),
	]
	var span := (gap_to - gap_from) / boards.size()
	for i in range(boards.size()):
		var point := Vector2(gap_from + span * (i + 0.5), GROUND_Y)
		var board := _place_sprite(boards[i], point, Vector2(11, 0), 2)
		board.hide()
		_bridge_planks.append(board)

	var body := StaticBody2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(24.0, 640.0)
	var shape := CollisionShape2D.new()
	shape.shape = rect
	body.add_child(shape)
	body.position = Vector2(wall_x, GROUND_Y - 320.0)
	_landmarks.add_child(body)
	_bridge_wall = body


# --- 交互提示与「同意」结算：墓碑交供品、祠堂上供红烛，都必须按 E ---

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
			hud.set_interact_hint(true, "按 E 点灯（站定）")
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


## 牌坊烛台：站在烛台旁、还没点过。与红烛彻底解耦——红烛只在祠堂上供换油。
const ALTAR_LIGHT_TIME := 2.0  ## 站定点灯的蓄力时长（s）；期间油照常烧，约 2 油

func _can_light_altar() -> bool:
	if _altar_lit or _altar_charging:
		return false
	if float(_data.get("altar_x", 0.0)) <= 0.0:
		return false
	return absf(player.global_position.x - float(_data["altar_x"])) <= ALTAR_RANGE


## 按 E 起手：只启动蓄力，不立即给效果。玩家必须站定 ALTAR_LIGHT_TIME 才算点成。
func _start_altar_charge() -> void:
	_altar_charging = true
	_altar_charge_t = 0.0
	hud.set_interact_hint(true, "站定　点灯中")
	_log_event("altar_charge", "start x=%.0f" % player.global_position.x)


## 蓄力推进：移动（|vx| > 1）或走出范围即打断，不惩罚、可重来。
## 灯油由 lamp 自己按 OIL_RATE 扣，蓄力不额外扣油——代价就是这 2 s 的时间与油。
func _update_altar_charge(delta: float) -> void:
	if not _altar_charging:
		return
	var x := float(_data.get("altar_x", 0.0))
	var moved := absf(player.velocity.x) > 1.0
	var outside := absf(player.global_position.x - x) > ALTAR_RANGE
	if moved or outside:
		_altar_charging = false
		_altar_charge_t = 0.0
		hud.set_interact_hint(true, "按 E 点灯")
		_log_event("altar_charge", "cancel moved=%s outside=%s" % [str(moved), str(outside)])
		return
	_altar_charge_t += delta
	if _altar_charge_t >= ALTAR_LIGHT_TIME:
		_finish_altar_light()


## 蓄力完成：不压牵引 + 镇魂（怨念清零、提前结束铃哑、免疫下一次铃哑）。
func _finish_altar_light() -> void:
	_altar_charging = false
	_altar_charge_t = 0.0
	_altar_lit = true
	_altar_ward = true
	var cleared := _resentment
	_resentment = 0.0
	hud.set_resentment(_resentment, GameConfig.RESENTMENT_THRESHOLD)
	if _bell_mute_timer > 0.0:
		_bell_mute_timer = 0.0
		hud.flash_bell_notice("烛火镇魂 · 铃复响")
	else:
		hud.flash_bell_notice("烛火镇魂")
	if _altar_flame != null:
		_altar_flame.visible = true
	if _altar_glow != null:
		_altar_glow.visible = true
	_altar_light_t = 0.0
	_clear_interact_hint()
	_log_event("altar", "resentment_cleared=%.0f ward=1 oil=%.1f" % [
		cleared, player.lamp.oil,
	])


## 点烛后的 0.35 s 点亮动画：火苗窜起并轻微过冲，光晕同步淡入。
## 只动缩放与透明度；判定量 _altar_lit 已在上一条里生效，动画不参与任何判定。
func _update_altar_light(delta: float) -> void:
	if _altar_light_t < 0.0:
		return
	_altar_light_t += delta
	var p := clampf(_altar_light_t / 0.35, 0.0, 1.0)
	var ease := 1.0 - pow(1.0 - p, 3.0)
	var overshoot := 1.0 + 0.12 * sin(p * PI)
	if _altar_flame != null:
		_altar_flame.scale = Vector2(
			0.35 + 0.65 * ease,
			(0.10 + 0.90 * ease) * overshoot
		)
	if _altar_glow != null:
		_altar_glow.modulate.a = 0.11 * ease
	if p >= 1.0:
		_altar_light_t = -1.0


## 祠堂：在范围内且身上有红烛
func _can_offer_candles() -> bool:
	if _candles <= 0:
		return false
	if float(_data.get("ancestral_x", 0.0)) <= 0.0:
		return false
	return absf(player.global_position.x - float(_data["ancestral_x"])) <= ANCESTRAL_HALF


## 敲门：§9.50 已停用。原版按 E 让魂穿门消失、代价 38 油，属于「主动作死」——没人会按，
## 真正有压力的是被动光吸。函数与下方的 _knock_door() 保留，将来若做「递供品进屋」可在此外接。
func _can_knock_door() -> bool:
	return false


## 玩家按 E：祠堂香案 → 亮灯屋子 → 墓碑门禁（位置互不重叠）
# --- 遣魂：断桥对岸的门环只有魂够得着 ---

## 站在断口前、桥还没落、且这次遣魂还没出发 → 可以按 E
func _can_send_soul() -> bool:
	if _send_state != 0:
		return false
	if _data.get("bridge") == null:
		return false
	return player.global_position.x >= float(_data["bridge"]["wall"]) - BRIDGE_HINT_RANGE


## 遣魂：把魂送往对岸门环。代价不是油，是「魂离灯的那两秒」——掉队计时照走
func _send_soul() -> void:
	soul.send_to(float(_data["bridge"]["switch"]))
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
	if absf(soul.global_position.x - float(_data["bridge"]["switch"])) > 5.0:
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
	for p in _bridge_planks:
		p.visible = true
		p.position.y = GROUND_Y - 240.0
		p.modulate.a = 0.0
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(p, "position:y", GROUND_Y, GameConfig.BRIDGE_FALL_TIME)
		tw.tween_property(p, "modulate:a", 1.0, GameConfig.BRIDGE_FALL_TIME * 0.6)
	_log_event("bridge", "x=%.0f" % player.global_position.x)


func _on_player_interact() -> void:
	if _finished:
		return
	if _can_light_altar():
		_start_altar_charge()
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
	# 交完这份供，收起对应的规则句（key 由门禁定义显式给出，不靠地名比对）
	var rule_key := String(def.get("rule_key", ""))
	if rule_key != "":
		_rule_done[rule_key] = true
	_clear_interact_hint()
	_log_event("gate", "%s need=%d from_offering=%d from_candle=%d left=%d/%d" % [
		def["name"], need, from_offerings, from_candles, _offerings, _candles,
	])


## 身上供品总数：素供 + 红烛（墓碑门禁按总数判定）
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
	soul.capture_into_house(float(_data.get("lit_house_x", 0.0)))
	_clear_interact_hint()
	_log_event("door_knock", "x=%.0f" % player.global_position.x)


## 槐树底锚贴地，树冠与悬幡独立显示。
func _add_huai_tree() -> void:
	var foot := Vector2(float(_data["huai_x"]), GROUND_Y)
	_place_sprite(preload("res://assets/art/cemetery/scholar_tree.png"), foot, Vector2(47.5, 115), 4.0, 4)


func _add_label(text: String, center_x: float, y: float) -> Label:
	var label := Label.new()
	label.z_index = 6  # 同上：标签不能比遮罩低，否则暗区里的地标没有名字
	label.text = text
	label.size = Vector2(200, 32)
	label.position = Vector2(center_x - 100.0, y)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", Color(0.67, 0.71, 0.72))
	_landmarks.add_child(label)
	return label


# --- 素供：供桌上的可拾取物，路过自动拾取，只计数不给数值 ---

## 供桌上放两份（用户指令：素供两份、红烛一支）
func _spawn_offerings() -> void:
	var table_top := GROUND_Y - 90.0  # 供桌高 90，物品摆在桌面
	# 三份：刚好够两处门禁（墓碑 1 + 牌坊 2），第三次出现就没有余量
	var xs: Array = _data.get("offerings", [])
	var i := 0
	while i < xs.size():
		var offering: Offering = OFFERING_SCENE.instantiate()
		offering.z_index = 6
		offering.position = Vector2(float(xs[i]), table_top)
		offering.picked_up.connect(_on_offering_picked)
		_landmarks.add_child(offering)
		i += 1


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
