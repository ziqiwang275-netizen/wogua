extends Node2D
## 关卡装载层（D02 §2.1）：按概念图摆放地标，串联 Player / Soul / Lamp / HUD，
## 并做三件事——暗区判定、摇铃协调、结算归因。地标只做参照，不含交互。

signal run_finished(result: String)

const OFFERING_SCENE := preload("res://scenes/props/offering.tscn")
const PAPER_MAN_SCENE := preload("res://scenes/props/paper_man.tscn")
const RED_CANDLE_SCENE := preload("res://scenes/props/red_candle.tscn")
const ROAD_GHOST_SCENE := preload("res://scenes/props/road_ghost.tscn")

const GROUND_Y := 940.0
## === 两张地图的坐标表（2026-11-18 用户指令：同局两段）===
## 图一「村落」走到 cut_x 过门切场景；图二「墓地」走到 goal_soul_x 判胜。
## 两章共用同一个 Level 实例：Player / Soul / Lamp / HUD 不重建，
## 灯油、怨念、素供、红烛、已做规则跨章继承（见 _switch_chapter）。
## 每张表是本章坐标的唯一真源：把机制挪图只改这里，构建函数不写死坐标。
var _chapters: Array = [
	{
		"name": "村落",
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
		"offerings": [840.0, 900.0, 960.0],
		"shrine_x": 0.0,          ## 0 = 本章无此机制
		"ancestral_x": 0.0,
		"altar_x": 0.0,
		"bridge": null,
		"shards": [3000.0, 3140.0],
		## --- 跳跃与放灯（2026-12-07，D08 §2.5）：三级高度 120 / 240 / 360 ---
		## 全部是单向平台：可以从下方穿过跳上去，横向不挡路。
		## kind = haystack 是软落点（唯一消音落地处）；step / wall / eave 是硬平台。
		"platforms": [
			{"x0": 980.0, "x1": 1040.0, "h": 120.0, "kind": "haystack"},
			{"x0": 1060.0, "x1": 1120.0, "h": 240.0, "kind": "wall"},
			{"x0": 1140.0, "x1": 1260.0, "h": 360.0, "kind": "eave"},
			{"x0": 1960.0, "x1": 2020.0, "h": 120.0, "kind": "step"},
			{"x0": 2480.0, "x1": 2540.0, "h": 120.0, "kind": "haystack"},
			{"x0": 2560.0, "x1": 2600.0, "h": 240.0, "kind": "wall"},
			{"x0": 2640.0, "x1": 2760.0, "h": 360.0, "kind": "eave"},
			{"x0": 2660.0, "x1": 2720.0, "h": 120.0, "kind": "haystack"},
			## 2240–2300 的矮墙旁边没有一级台阶：必须把箱子推过来垫脚（箱 110 + 跳 140 ≥ 240）
			{"x0": 2240.0, "x1": 2300.0, "h": 240.0, "kind": "wall"},
		],
		## 补给点：都放在必须离开魂才拿得到的高处。wick = 屋檐灯芯，flask = 油壶
		"wicks": [
			{"x": 1200.0, "h": 360.0, "oil": 30.0, "kind": "wick"},
			{"x": 1990.0, "h": 120.0, "oil": 15.0, "kind": "flask"},
			{"x": 2700.0, "h": 360.0, "oil": 30.0, "kind": "wick"},
		],
		## 篝火 = 复活点 + 存档快照 + 一次性油缸
		"bonfires": [1300.0, 2300.0, 3300.0],
		## 箱子：初始在 2400（离矮墙 70 px），要推到墙边才能垫上去
		"crates": [{"x": 2400.0}],
		## 遗物：拿到后必须带回魂身边 60 px 内交付才生效
		"relics": [
			{"x": 2270.0, "h": 240.0, "name": "一只鞋"},
			{"x": 1240.0, "h": 360.0, "name": "半块饼"},
		],
		## 执念点：把魂带进圈里待 2 s → 牵引 +40 且本章门禁免供品
		"obsession": {"x": 1650.0, "name": "老槐树"},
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
		"name": "墓地",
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
		## 亮灯的屋已于 2026-12-07 按 D08 §2.9 删除：它与「放灯」是同一母题（魂被光留住），只留放灯。
		"offerings": [],          ## 素供在图一已捡完，图二不再补
		## 村口小溪：浅水可涉，不挡路、不改碰撞。水中摇铃招河童（§9.49）
		"river": {"from": 450.0, "to": 630.0},
		"shrine_x": 900.0,
		"ancestral_x": 1400.0,
		"altar_x": 1650.0,
		"bridge": {"gap_from": 2850.0, "gap_to": 2970.0, "wall": 2850.0, "switch": 2985.0},
		"shards": null,
		## --- 跳跃与放灯（2026-12-07）：1830–2130 的空档做成第一个教学房间 ---
		## 柴垛（120，软落点）→ 矮墙（240）→ 屋檐（360，灯芯 +30）。
		## 提灯上去只有 3 秒；先放灯再上去就没有时间压力——玩家第一次必失败，自己得出「要放灯」。
		## 牌坊一段在暗区③里：暗区不能放灯，只能提灯抢 3 秒。
		"platforms": [
			{"x0": 960.0, "x1": 1020.0, "h": 120.0, "kind": "step"},
			{"x0": 1850.0, "x1": 1910.0, "h": 120.0, "kind": "haystack"},
			{"x0": 1930.0, "x1": 1990.0, "h": 240.0, "kind": "wall"},
			{"x0": 2010.0, "x1": 2130.0, "h": 360.0, "kind": "eave"},
			{"x0": 2380.0, "x1": 2430.0, "h": 120.0, "kind": "step"},
			{"x0": 2440.0, "x1": 2480.0, "h": 240.0, "kind": "wall"},
			## 溪上踏石（险路）：跳着过溪不涉水、不降速，但灯离地 → 魂冻结，只有 3 秒
			{"x0": 460.0, "x1": 500.0, "h": 120.0, "kind": "step"},
			{"x0": 520.0, "x1": 560.0, "h": 120.0, "kind": "step"},
			{"x0": 580.0, "x1": 620.0, "h": 120.0, "kind": "step"},
		],
		"wicks": [
			{"x": 990.0, "h": 120.0, "oil": 15.0, "kind": "flask"},
			{"x": 2070.0, "h": 360.0, "oil": 30.0, "kind": "wick"},
			{"x": 2460.0, "h": 240.0, "oil": 30.0, "kind": "wick"},
		],
		"bonfires": [1100.0, 1800.0, 2700.0],
		"crates": [],
		"relics": [
			{"x": 2450.0, "h": 240.0, "name": "一枚顶针"},
			{"x": 2110.0, "h": 360.0, "name": "一封信"},
		],
		"obsession": {"x": 1400.0, "name": "祠堂"},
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

## --- 亮灯的屋子：已于 2026-12-07 按 D08 §2.9 删除 ---
## 它与「放灯」是同一母题的两个实现（魂被光留住），只留放灯。原 LURE_* 常量与
## _build_lit_house / _can_knock_door / _knock_door 一并移除；Soul 里的 lure 字段保留但不再被写入。

## 当前章索引与派生坐标（_ready 里由 _load_chapter 填充）
var _chapter := 0
var _data: Dictionary = {}
var _dark_zones: Array = []
var _gates: Array = []   ## 每个门禁：{"def": 定义, "wall": 墙节点, "opened": 是否已开}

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
var _hint_key := ""  ## 当前交互提示的种类："bonfire" / "gate" / "candle" / "pickup" / ""（空 = 不显示）
var _rule_key := ""
var _rule_done := {}  ## 已在该地标做过动作的 key（规则句已改场景碑刻，这里只留作埋点）
var _rule_from := 0.0
var _rule_to := 0.0
var _ghost_triggers: Array = []
var _ghosts: Array = []
var _paper: Node2D = null  ## 纸人引用：只为写 in_dark（暗区无光），不参与其它判定
var _resentment := 0.0       ## 怨念：触犯禁忌 / 被鬼抓 / 被纸人抱住累加，满阈值触发铃哑
var _bell_mute_seen := false ## 铃哑每局只触发一次
var _bell_mute_timer := 0.0  ## 剩余铃哑时长（s）：>0 时短按与收铃都失效且不耗油
var _blue_timer := 0.0     ## 灯焰转青剩余时间
var _hold_taboo_cd := 0.0  ## 收铃犯忌的冷却（按「8 点油 = 一次声」换算）
var _shard_armed := true   ## 碎瓦是否还没被这一趟踩响（离开带子后重新武装）
var _shard_polys: Array = []
## --- 村口小溪与河童（2026-11-21）：溪流是地形，河童是「水中摇铃」的代价 ---
var _river_from := -1.0    ## 溪流左界；-1 = 本章无溪流
var _river_to := -1.0
var _kappa: Node2D = null  ## 河童节点（挂在 _landmarks 下，随章清理）
var _kappa_state := 0      ## 0 潜伏 / 1 冒头 / 2 抱魂 / 3 沉回
var _kappa_t := 0.0
var _kappa_cd := 0.0       ## 两次现身之间的冷却
var _altar_lit := false        ## 牌坊前是否已点灯（不耗红烛；站定 2 s 完成）
var _altar_charging := false   ## 点灯蓄力中：站定满 ALTAR_LIGHT_TIME 才生效
var _altar_charge_t := 0.0
var _altar_ward := false       ## 镇魂：点灯后免疫下一次铃哑（一次）
var _altar_flame: Polygon2D = null
var _altar_glow: Polygon2D = null       ## 点亮后烛台周围的暖光晕（纯表现，不参与判定）
var _altar_light_t := -1.0              ## 火苗窜起动画进度；-1 = 未点亮或动画已结束
var _bridge_wall: StaticBody2D = null
var _bridge_planks: Array = []
var _send_state := 0   ## 0 = 未遣 / 1 = 魂在途中或正在认门环 / 2 = 桥已落
var _send_dwell := 0.0
var _banner: Node2D = null
## 魂幡飘动（2026-11-19）：幡布与飘带绕自身悬挂点轻摆，纯表现
var _banner_cloth: Node2D = null
var _banner_ribbon_l: Node2D = null
var _banner_ribbon_r: Node2D = null
var _banner_reveal := 0.0   ## 显现进度 0→1（自上方飘落淡入）
var _banner_sway := 0.0

## --- 跳跃与放灯（2026-12-07 按用户指令，D08 §2.2–§2.8）---
var _platforms: Array = []      ## 本章平台：{"x0","x1","h","kind","body"}
var _wicks: Array = []          ## 本章补给点：{"x","h","oil","kind","node","key"}
var _bonfires: Array = []       ## 本章篝火：{"x","key","root","flame"}
var _wicks_taken := {}          ## 已拿走的补给点（跨章、跨复活保留）
## --- 抓 / 推 / 拉、遗物与执念（2026-12-07 第二轮）---
var _crates: Array = []         ## 本章箱子：{"x","w","h","body","node","key"}
var _crate_x := {}              ## 箱子位置（跨章 / 跨复活保留：推好的垫脚石不会复位）
var _grabbed: Dictionary = {}   ## 当前抓着的箱子（空 = 没抓）
var _last_px := 0.0             ## 上一物理帧的玩家 x（用来同步箱子位移）
var _relics: Array = []         ## 本章遗物：{"x","h","name","node","key"}
var _relics_taken := {}         ## 已拾取的遗物
var _relics_carried: Array = [] ## 身上还没交给魂的遗物 key
var _relics_given := {}         ## 已交付的遗物
var _obsession: Dictionary = {} ## 本章执念点：{"x","name","t","done","key"}
var _obsessions_done := {}      ## 已满足的执念
var _gate_free := {}            ## 执念满足后免供品的章
var _lightened := false         ## 魂是否已变轻（油耗 ×0.85 只生效一次）
var _bonfire_lit := {}          ## 已点亮的篝火
var _bonfire_refilled := {}     ## 已用掉的油缸（每座一次性）
var _gates_opened := {}         ## 已交过供品的门禁（复活后不必重交）
var _checkpoint := {}           ## 最近一座已点亮篝火的快照
var _elapsed := 0.0             ## 本局已用时间（倒计时删除后的唯一计时口径，只进埋点）
var _respawning := false        ## 复活过场中：暂停一切判定
var _recover_t := 0.0           ## 扶灯剩余时间（>0 表示正在扶）

var _log: PackedStringArray = PackedStringArray()

## 夜空与时辰（2026-11-19）：屏幕空间背景层，月亮/天色/星随倒计时变化。
## 一局 = 一夜，t=0 深夜 → t=1 拂晓（结算「天亮鸡鸣」）。纯表现，只读灯油比例。
var _sky_layer: CanvasLayer = null
var _sky_base: Polygon2D = null
var _sky_stars: Array = []
var _moon: Node2D = null
var _moon_disc: Polygon2D = null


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
	_clear_chapter()

	# 章内引用先归零（必须在 build 之前，否则会把刚建的墙/桥板引用抹掉）
	_banner = null
	_banner_cloth = null
	_banner_ribbon_l = null
	_banner_ribbon_r = null
	_banner_reveal = 0.0
	_banner_sway = 0.0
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
	_shard_polys = []
	_shard_armed = true
	_hold_taboo_cd = 0.0
	_bell_mute_timer = 0.0
	_kappa = null
	_kappa_state = 0
	_kappa_t = 0.0
	_kappa_cd = 0.0
	_platforms = []
	_wicks = []
	_bonfires = []
	_crates = []
	_grabbed = {}
	_relics = []
	_obsession = {}
	_crates = []
	_grabbed = {}
	_relics = []
	_obsession = {}
	_recover_t = 0.0
	## 溪流边界：本章没有 river 键时置 -1，_in_river() 恒 false
	var river: Dictionary = _data.get("river", {})
	_river_from = float(river.get("from", -1.0))
	_river_to = float(river.get("to", -1.0))

	_build_dark_shades()
	_build_landmarks()
	_build_platforms()
	_build_wicks()
	_build_bonfires()
	_build_crates()
	_build_relics()
	_build_obsession()
	_build_rule_tablets()

	_spawn_offerings()
	_build_gates()
	_restore_opened_gates()
	_build_bridge()
	_ghost_triggers = (_data.get("ghost_triggers", []) as Array).duplicate()

	_rule_key = ""
	_hint_key = ""

	# 玩家与魂回到本章起点：魂置于身后 FOLLOW_STOP 处，不触发掉队
	var spawn_x := 300.0
	if player.lamp.placed:
		player.lamp.pickup()  # 灯不能带着过门：先收回手上
	player.restore_lamp()
	player.global_position = Vector2(spawn_x, GROUND_Y)
	player.velocity = Vector2.ZERO
	player.in_water = false  # 出生点不在溪里：不让上一章的状态带进来
	player.lamp.set_light_fade(0.0)  # 出生点不在暗区：不让上一章的压光状态带进来
	soul.global_position = Vector2(spawn_x - GameConfig.FOLLOW_STOP, GROUND_Y)
	soul.t_lost = 0.0
	soul.in_dark = false
	soul.lead_scale = 1.0
	soul.lure_x = -1.0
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
	_shard_polys = []
	_bridge_planks = []
	_platforms = []
	_wicks = []
	_bonfires = []


## 图一过门：黑幕淡入 → 暂停耗油 → 装载图二 → 淡出 → 恢复耗油
func _switch_chapter() -> void:
	if _switching or _chapter + 1 >= _chapters.size():
		return
	_switching = true
	player.lamp.set_process(false)  # 过场不耗油、不烧灯
	_log_event("chapter_end", "name=%s t=%.2f oil=%.1f" % [
		_data["name"], _elapsed, player.lamp.oil,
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
	_switching = false


func _ready() -> void:
	_build_sky()          # 屏幕空间背景层：只建一次，跨章保留（同一夜的时辰连续流逝）
	_load_chapter(0)

	soul.setup(player.lamp)
	player.bell_used.connect(_on_bell_used)
	player.interact_pressed.connect(_on_player_interact)
	player.lamp_pressed.connect(_on_lamp_pressed)
	player.landed.connect(_on_player_landed)
	soul.dispersed.connect(_on_dispersed)
	soul.state_changed.connect(_on_soul_state_changed)
	player.lamp.oil_changed.connect(hud.set_oil)
	player.lamp.oil_depleted.connect(_on_oil_depleted)

	_log_event("start", "oil=%.1f lead=%.1f" % [player.lamp.oil, soul.current_lead()])


func _process(delta: float) -> void:
	_update_sky()  # 时辰推进：月亮西沉 + 天色渐亮；只读灯油，不参与任何判定
	_update_banner(delta)  # 魂幡显现动画与飘摆；只改自身 transform
	if _finished or _switching or _respawning:
		return
	_elapsed += delta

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

	# 补给点：灯芯 / 油壶都在高处，走近即取
	_check_wicks()
	# 抓握：按住 K / 鼠标右键抓住箱子（推拉同步在 _physics_process）
	_update_grab()
	# 遗物：拾取 → 必须带回魂身边交付；执念点：魂进圈待够时间
	_check_relics()
	_check_delivery()
	_update_obsession(delta)
	# 扶灯：被鬼撞翻后要站定 LAMP_RECOVER_TIME 才扶得起来
	_update_recover(delta)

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

	# 交互提示：墓碑交供品、祠堂上供红烛、点篝火，都只提示，等玩家按 E 同意
	_update_interact_hint()

	# 图一：走到过门线切场景（玩家先到、魂跟上才切，避免把魂甩在旧图）。
	# 图二：魂抵达才算（人先到不算）。玩家到门口自动停住等魂，
	# 否则玩家跑过终点会把魂甩出牵引半径，反而掉队。
	var goal_x := float(_data.get("goal_x", 0.0))
	var cut_x := float(_data.get("cut_x", 0.0))
	if goal_x > 0.0:
		if player.global_position.x > goal_x:
			player.global_position.x = goal_x
		if soul.global_position.x >= float(_data["goal_soul_x"]):
			_finish("WIN_HIDDEN" if _hidden_ending_ready() else "WIN")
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
	# 灯放在地上时，铃在人身上：魂被拽回人身边（放弃寄存），而不是拽回灯边
	var anchor := player.global_position.x if player.lamp.placed else -1.0
	if soul.captured:
		# 魂在屋里：先让它出来、归位，再强制扣一笔灯油
		soul.release_from_house()
		soul.recall(player.facing_dir, anchor)
		player.lamp.drain(GameConfig.HOUSE_CAPTURE_OIL)
		_log_event("soul_released", "oil_penalty=%.1f oil_after=%.1f" % [
			GameConfig.HOUSE_CAPTURE_OIL, player.lamp.oil,
		])
	else:
		soul.recall(player.facing_dir, anchor)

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
	# 魂散 = 软失败：不再整局结算，回最近一座已点亮的篝火（2026-12-07，D08 §2.7）
	_respawn()


func _on_oil_depleted() -> void:
	# 灯油耗尽 = 天亮 = 唯一的硬失败（用户裁决：灯油随时间流逝，耗尽即失败）
	_log_event("oil_depleted", "d=%.1f" % soul.distance_to_lamp())
	_finish("TIMEOUT")


# --- 结算：只剩两种出口 —— 天亮（油耗尽）与抵达（WIN） ---

func _finish(result: String) -> void:
	if _finished:
		return
	_finished = true
	player.set_physics_process(false)
	soul.set_physics_process(false)
	get_tree().call_group("hazards", "set_physics_process", false)
	hud.set_interact_hint(false)
	hud.set_rule_hint(false)
	_hint_key = ""
	_rule_key = ""

	var reason := "灯油耗尽，天光已起"
	if result == "WIN":
		reason = "魂归其所"

	_log_event("result", result)
	_flush_log()
	run_finished.emit(result)

	# 观察窗口：先让画面停住，再弹结算
	if result != "WIN":
		await get_tree().create_timer(GameConfig.FINISH_DELAY).timeout
		if not is_instance_valid(result_panel):
			return  # 窗口期内玩家按 R 重开，面板已随场景释放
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
	[460.0, 0.0],
	[600.0, 0.08],
	[700.0, 0.22],
	[790.0, 0.40],
	[870.0, 0.58],
	[940.0, 0.70],
	[1080.0, 0.78],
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


## 一块暗区的视觉：主体渐变条 + 左右双段羽化 + 贴地雾团。只读 zone，不写回任何判定量。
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
	_add_dark_mist(zone)


## 贴地雾团：低透明度冷灰椭圆，压在遮罩之上，让暗区有体积感而不是一块平涂。
## seed 由暗区左边界派生，切章重建时形状稳定，不会每帧跳动。
func _add_dark_mist(zone: Rect2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(zone.position.x) * 7 + 131
	var count := clampi(int(zone.size.x / 70.0), 3, 6)
	for i in range(count):
		var mist := Polygon2D.new()
		mist.polygon = _make_ellipse(rng.randf_range(56.0, 96.0), rng.randf_range(14.0, 26.0), 16)
		mist.position = Vector2(
			rng.randf_range(zone.position.x + 24.0, zone.position.x + zone.size.x - 24.0),
			rng.randf_range(900.0, 1010.0)
		)
		mist.color = Color(0.60, 0.70, 0.82, rng.randf_range(0.045, 0.085))
		mist.z_index = 5
		_landmarks.add_child(mist)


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
	var length := float(_data["length"])
	# 天空已移到屏幕空间背景层（_build_sky）：摄像机跟随玩家，世界坐标天空会被甩出画面。
	var ground := Polygon2D.new()
	ground.color = Color(0.22, 0.21, 0.23)
	ground.polygon = PackedVector2Array([
		Vector2(0, 0), Vector2(length, 0),
		Vector2(length, 140), Vector2(0, 140),
	])
	ground.position = Vector2(0, GROUND_Y)
	_landmarks.add_child(ground)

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
		if str(item[0]) != "":
			_add_label(item[0], item[1], GROUND_Y - item[3] - 36.0)

	if float(_data.get("huai_x", 0.0)) > 0.0:
		_add_huai_tree()
	if float(_data.get("paper_x", 0.0)) > 0.0:
		_add_paper_man()
	if float(_data.get("shrine_x", 0.0)) > 0.0:
		_add_shrine()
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
	_add_label("门", door_x, GROUND_Y - 260.0)


## 纸人：被灯光连续照到 2 秒即活化追赶（判定在 PaperMan 内部，这里只负责装配与埋点）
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
	_log_event("paper_awake", "t=%.1f" % _elapsed)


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
	ghost.connect("lamp_knocked", _on_lamp_knocked)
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
	if _river_to <= _river_from:
		return
	var x0 := _river_from
	var x1 := _river_to
	var w := x1 - x0
	# 河床：整条下切的水道，深 48 px，比地面暗两档
	_rect(_landmarks, x0, GROUND_Y - 2.0, w, 48.0, Color(0.07, 0.10, 0.15), 4)
	# 水主体
	_rect(_landmarks, x0 + 3.0, GROUND_Y + 3.0, w - 6.0, 40.0, Color(0.12, 0.26, 0.40), 4)
	# 深水：底部再压一档，制造「有深度」的读法
	_rect(_landmarks, x0 + 3.0, GROUND_Y + 28.0, w - 6.0, 15.0, Color(0.08, 0.18, 0.29), 4)
	# 水面亮线：夜色里唯一能读出「这里有水」的东西
	_rect(_landmarks, x0 + 3.0, GROUND_Y, w - 6.0, 3.0, Color(0.52, 0.70, 0.88), 4)
	# 涟漪：三条不等宽的浅色横线，错开横向位置与高度，避免读成规则条纹
	for r in [[0.10, 30.0, 7.0], [0.44, 46.0, 12.0], [0.72, 24.0, 19.0]]:
		var rt: float = r[0]
		var rw: float = r[1]
		var ry: float = r[2]
		_rect(_landmarks, x0 + w * rt, GROUND_Y + ry, rw, 1.5, Color(0.40, 0.60, 0.78, 0.55), 4)
	# 踏石：三块露出水面的石头，暗示「可以踩」，但判定上并不需要踩
	for s in [[0.30, 16.0, 5.0], [0.58, 20.0, 6.0], [0.84, 14.0, 4.0]]:
		var st: float = s[0]
		var srx: float = s[1]
		var sry: float = s[2]
		_ellipse_at(_landmarks, x0 + w * st, GROUND_Y + 1.0, srx * 0.5, sry, Color(0.30, 0.32, 0.34), 4)
	# 两岸：土壁 + 顶沿湿土。垂直截面把「这是一条切下去的水道」画实
	for edge in [x0, x1]:
		var ex := float(edge)
		_rect(_landmarks, ex - 7.0, GROUND_Y - 2.0, 7.0, 48.0, Color(0.29, 0.26, 0.22), 4)
		_rect(_landmarks, ex - 7.0, GROUND_Y - 6.0, 7.0, 4.0, Color(0.38, 0.34, 0.28), 4)
	# 芦苇：两岸各三丛，压深一档的橄榄绿，别让它们抢主角
	for i in range(3):
		var lx: float = x0 - 6.0 + 2.0 * float(i)
		_pl(_landmarks, [
			Vector2(lx, GROUND_Y + 2.0),
			Vector2(lx + 2.0, GROUND_Y - 44.0 - 8.0 * float(i)),
			Vector2(lx + 5.0, GROUND_Y + 2.0),
		], Color(0.24, 0.28, 0.18), 4)
		var rx2: float = x1 + 1.0 + 2.0 * float(i)
		_pl(_landmarks, [
			Vector2(rx2, GROUND_Y + 2.0),
			Vector2(rx2 + 2.0, GROUND_Y - 40.0 - 8.0 * float(i)),
			Vector2(rx2 + 5.0, GROUND_Y + 2.0),
		], Color(0.24, 0.28, 0.18), 4)


## 河童：纯多边形拼装，不新建场景。蹲在水下，冒头后抱住魂。
func _build_kappa() -> void:
	if _river_to <= _river_from:
		return
	var root := Node2D.new()
	root.z_index = 6
	root.visible = false
	_landmarks.add_child(root)
	_kappa = root

	# 水花：把「它刚从水里出来」画出来。跟随根节点，z=-1 → 压在本体之后
	var splash := Polygon2D.new()
	splash.color = Color(0.45, 0.66, 0.86, 0.5)
	splash.z_index = -1
	splash.polygon = _make_ellipse(32.0, 5.0, 12)
	root.add_child(splash)

	# 躯干（深青，蹲姿）
	_pl(root, [
		Vector2(-26, -8), Vector2(-30, -36), Vector2(-18, -54),
		Vector2(18, -54), Vector2(30, -36), Vector2(26, -8),
	], Color(0.09, 0.30, 0.25))
	# 背甲：亮一档的凸椭圆
	_ellipse_at(root, -4.0, -32.0, 19.0, 13.0, Color(0.15, 0.42, 0.34))
	# 头
	_ellipse_at(root, 4.0, -64.0, 16.0, 14.0, Color(0.36, 0.66, 0.55))
	# 头顶的碟：河童的标志
	_ellipse_at(root, 4.0, -78.0, 11.0, 3.5, Color(0.76, 0.87, 0.82))
	# 喙
	_pl(root, [Vector2(18, -66), Vector2(31, -63), Vector2(18, -59)], Color(0.86, 0.60, 0.26))
	# 眼
	_ellipse_at(root, -2.0, -68.0, 2.6, 2.6, Color(0.04, 0.10, 0.09))
	_ellipse_at(root, 11.0, -68.0, 2.6, 2.6, Color(0.04, 0.10, 0.09))
	# 前爪：伸向魂
	_pl(root, [
		Vector2(22, -42), Vector2(42, -46), Vector2(43, -36), Vector2(22, -33),
	], Color(0.28, 0.56, 0.46))


## 凸椭圆定位版：把圆心放到父节点局部坐标 (cx, cy)。
## 不能走 _pl()——它的参数是 Array，PackedVector2Array 不能传进去。
func _ellipse_at(parent: Node2D, cx: float, cy: float, rx: float, ry: float, color: Color, z: int = 6) -> Polygon2D:
	var p := Polygon2D.new()
	p.color = color
	p.z_index = z
	p.polygon = _make_ellipse(rx, ry)
	p.position = Vector2(cx, cy)
	parent.add_child(p)
	return p


## 溪水：把「是否涉水」写进玩家与每只鬼。判定在各自脚本里，这里只做单一来源的写值
func _update_water() -> void:
	if _river_to <= _river_from:
		return
	var wading := _in_river(player.global_position.x)
	if wading != player.in_water:
		_log_event("river_enter" if wading else "river_exit", "x=%.0f" % player.global_position.x)
	player.in_water = wading
	for ghost in _ghosts:
		if is_instance_valid(ghost):
			ghost.set("water", _in_river(ghost.global_position.x))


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
		3:
			_kappa_t += delta
			var sink := clampf(_kappa_t / GameConfig.KAPPA_SINK_TIME, 0.0, 1.0)
			_kappa.position.y = GROUND_Y + KAPPA_BASE_Y + KAPPA_DEPTH * sink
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
	_kappa.visible = true
	_kappa_state = 1
	_kappa_t = 0.0
	_log_event("kappa_emerge", "x=%.0f" % x)
	return true


## 抱住魂：2 s 内不跟灯、掉队计时照走；再摇一次铃或同向灯照都能解开
func _grip_soul() -> void:
	soul.set_held(true)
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
# ② 过场 0.7 s 里灯油停了但 _physics_process 照跑，必须冻结；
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

const SKY_NIGHT := Color(0.09, 0.12, 0.22)   ## 深夜天顶
const SKY_DAWN := Color(0.36, 0.34, 0.40)    ## 拂晓天顶（灰青泛白）
const MOON_START := Vector2(1580.0, 250.0)   ## 开局月亮位置（右上）
const MOON_END := Vector2(360.0, 470.0)      ## 拂晓月亮位置（左下，西沉）


func _build_sky() -> void:
	_sky_layer = CanvasLayer.new()
	_sky_layer.layer = -10  # 在世界之下、不随摄像机移动；HUD(layer 0) 仍在其上
	add_child(_sky_layer)

	# 天顶底色：整屏矩形，颜色由 _update_sky 按 t 从深夜插值到拂晓
	_sky_base = Polygon2D.new()
	_sky_base.color = SKY_NIGHT
	_sky_base.polygon = PackedVector2Array([
		Vector2(0, 0), Vector2(1920, 0), Vector2(1920, 1080), Vector2(0, 1080),
	])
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

	# 远山剪影：两层折线，压在月亮之下，给夜空一个地平线
	_add_ridge(760.0, Color(0.13, 0.16, 0.23), 7, 0.0)
	_add_ridge(830.0, Color(0.08, 0.10, 0.16), 9, 1.7)

	# 月亮：外圈柔光 + 月盘 + 两块环形山暗斑；挂在 Node2D 上整体随时间移动
	_moon = Node2D.new()
	_sky_layer.add_child(_moon)
	var halo := Polygon2D.new()
	halo.color = Color(1.0, 0.95, 0.76, 0.12)
	halo.polygon = _make_ellipse(96.0, 96.0, 20)
	_moon.add_child(halo)
	var ring2 := Polygon2D.new()
	ring2.color = Color(1.0, 0.95, 0.78, 0.18)
	ring2.polygon = _make_ellipse(68.0, 68.0, 20)
	_moon.add_child(ring2)
	_moon_disc = Polygon2D.new()
	_moon_disc.color = Color(1.0, 0.97, 0.84)
	_moon_disc.polygon = _make_ellipse(50.0, 50.0, 24)
	_moon.add_child(_moon_disc)
	for spot in [[-15.0, -10.0, 11.0], [14.0, 12.0, 8.0], [-6.0, 20.0, 6.0]]:
		var crater := Polygon2D.new()
		crater.color = Color(0.90, 0.87, 0.73, 0.55)
		crater.position = Vector2(spot[0], spot[1])
		crater.polygon = _make_ellipse(float(spot[2]), float(spot[2]), 12)
		_moon.add_child(crater)


## 远山：一条起伏折线填充到底边。phase 错开两层的峰谷
func _add_ridge(base_y: float, color: Color, segments: int, phase: float) -> void:
	var pts := PackedVector2Array([Vector2(0, 1080), Vector2(0, base_y)])
	for i in range(segments + 1):
		var x := 1920.0 * float(i) / float(segments)
		var y := base_y - 46.0 * (0.5 + 0.5 * sin(float(i) * 1.35 + phase))
		pts.append(Vector2(x, y))
	pts.append(Vector2(1920, 1080))
	var ridge := Polygon2D.new()
	ridge.color = color
	ridge.polygon = pts
	_sky_layer.add_child(ridge)


## 每帧按灯油推进时辰：月亮由右上向西沉到左下，天色渐亮、星渐隐、月转暖白。
## 倒计时已于 2026-12-07 删除，时辰改由灯油推进：油满 = 深夜，油尽 = 拂晓。
func _update_sky() -> void:
	if _sky_layer == null:
		return
	var t := clampf(1.0 - player.lamp.oil / GameConfig.OIL_INIT, 0.0, 1.0)
	if _sky_base != null:
		_sky_base.color = SKY_NIGHT.lerp(SKY_DAWN, t)
	if _moon != null:
		_moon.position = MOON_START.lerp(MOON_END, t)
		if _moon_disc != null:
			_moon_disc.color = Color(1.0, 0.97, 0.84).lerp(Color(1.0, 0.90, 0.72), t)
	for s in _sky_stars:
		var star := s as Polygon2D
		if star != null:
			star.modulate.a = clampf(1.0 - t * 1.6, 0.0, 1.0)


# ============================================================
# 中式建筑构件（2026-11-18：地标从纯色矩形升级为像素风建筑）
# 全部 Polygon2D 硬边色块，无外部贴图；z_index 与旧 _make_block 一致（6），
# 同层靠添加顺序叠细节。本节几何量纯视觉——判定只读 _chapters 坐标表。
# ============================================================

var C_TILE := Color(0.23, 0.26, 0.31)       ## 青灰瓦
var C_RIDGE := Color(0.16, 0.18, 0.22)      ## 正脊 / 瓦沟 / 檐口
var C_WOOD := Color(0.42, 0.27, 0.21)       ## 赭木
var C_WOOD_DARK := Color(0.26, 0.17, 0.14)  ## 深木
var C_WALL := Color(0.60, 0.52, 0.41)       ## 黄土墙
var C_STONE := Color(0.54, 0.53, 0.49)      ## 青石
var C_STONE_DARK := Color(0.35, 0.34, 0.33)
var C_DOOR := Color(0.14, 0.12, 0.11)       ## 门洞
var C_GOLD := Color(0.88, 0.72, 0.42)       ## 匾字 / 门钉
var C_RED := Color(0.60, 0.20, 0.16)        ## 桌围 / 灯笼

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


## 中式屋顶：梯形坡面 + 五道瓦沟 + 正脊 + 檐口 + 两端翘角。eave_y 为檐口 y
func _roof(parent: Node2D, cx: float, eave_y: float, w: float, h: float, z: int = 6) -> void:
	var half := w * 0.5
	var top := half * 0.40
	_pl(parent, [
		Vector2(cx - top, eave_y - h), Vector2(cx + top, eave_y - h),
		Vector2(cx + half, eave_y), Vector2(cx - half, eave_y),
	], C_TILE, z)
	# 瓦沟：上窄下宽，跟着坡面透视走
	var i := 1.0
	while i < 6.0:
		var t := i / 6.0
		var xt := cx - top + 2.0 * top * t
		var xe := cx - half + 2.0 * half * t
		_pl(parent, [
			Vector2(xt - 2.0, eave_y - h + 3.0), Vector2(xt + 2.0, eave_y - h + 3.0),
			Vector2(xe + 3.0, eave_y - 4.0), Vector2(xe - 3.0, eave_y - 4.0),
		], C_RIDGE, z)
		i += 1.0
	_rect(parent, cx - top - 8.0, eave_y - h - 5.0, 2.0 * top + 16.0, 9.0, C_RIDGE, z)
	_rect(parent, cx - half - 5.0, eave_y - 4.0, w + 10.0, 7.0, C_RIDGE, z)
	_pl(parent, [
		Vector2(cx - half - 3.0, eave_y - 1.0), Vector2(cx - half - 16.0, eave_y - 16.0),
		Vector2(cx - half + 17.0, eave_y - 2.0),
	], C_TILE, z)
	_pl(parent, [
		Vector2(cx + half + 3.0, eave_y - 1.0), Vector2(cx + half + 16.0, eave_y - 16.0),
		Vector2(cx + half - 17.0, eave_y - 2.0),
	], C_TILE, z)


## 窗：深木外框 + 暗窗心 + 十字窗棂
func _window(parent: Node2D, cx: float, cy: float, w: float, h: float, z: int = 6) -> void:
	_rect(parent, cx - w * 0.5 - 3.0, cy - h * 0.5 - 3.0, w + 6.0, h + 6.0, C_WOOD_DARK, z)
	_rect(parent, cx - w * 0.5, cy - h * 0.5, w, h, Color(0.18, 0.19, 0.23), z)
	_rect(parent, cx - 1.5, cy - h * 0.5, 3.0, h, C_WOOD, z)
	_rect(parent, cx - w * 0.5, cy - 1.5, w, 3.0, C_WOOD, z)


## 墙体：石基 + 土墙 + 木柱 + 门洞 + 门框 + 门钉 + 双窗
func _wall(parent: Node2D, cx: float, bottom: float, w: float, h: float, z: int = 6) -> void:
	_rect(parent, cx - w * 0.5, bottom - h, w, h, C_WALL, z)
	_rect(parent, cx - w * 0.5 - 4.0, bottom - 16.0, w + 8.0, 16.0, C_STONE_DARK, z)
	_rect(parent, cx - w * 0.5 + 2.0, bottom - h, 13.0, h, C_WOOD, z)
	_rect(parent, cx + w * 0.5 - 15.0, bottom - h, 13.0, h, C_WOOD, z)
	var dw := minf(64.0, w * 0.30)
	var dh := h * 0.64
	_rect(parent, cx - dw * 0.5, bottom - dh, dw, dh, C_DOOR, z)
	_rect(parent, cx - dw * 0.5 - 5.0, bottom - dh - 5.0, 5.0, dh + 5.0, C_WOOD_DARK, z)
	_rect(parent, cx + dw * 0.5, bottom - dh - 5.0, 5.0, dh + 5.0, C_WOOD_DARK, z)
	_rect(parent, cx - dw * 0.5 - 5.0, bottom - dh - 5.0, dw + 10.0, 5.0, C_WOOD_DARK, z)
	_rect(parent, cx - 12.0, bottom - dh * 0.45, 5.0, 5.0, C_GOLD, z)
	_rect(parent, cx + 7.0, bottom - dh * 0.45, 5.0, 5.0, C_GOLD, z)
	var wx := dw * 0.5 + 30.0
	if wx + 24.0 < w * 0.5 - 18.0:
		_window(parent, cx - wx, bottom - h * 0.62, 30.0, 34.0, z)
		_window(parent, cx + wx, bottom - h * 0.62, 30.0, 34.0, z)


## 匾额：深木框 + 木底 + 金字（Label 挂在传入容器下，切场景随容器一起清理）
func _plaque(parent: Node2D, cx: float, cy: float, w: float, text: String, z: int = 6) -> void:
	_rect(parent, cx - w * 0.5 - 3.0, cy - 17.0, w + 6.0, 34.0, C_WOOD_DARK, z)
	_rect(parent, cx - w * 0.5, cy - 14.0, w, 28.0, C_WOOD, z)
	_rect(parent, cx - w * 0.5 + 3.0, cy - 11.0, w - 6.0, 22.0, Color(0.20, 0.15, 0.12), z)
	var label := Label.new()
	label.text = text
	label.size = Vector2(w, 26.0)
	label.position = Vector2(cx - w * 0.5, cy - 13.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", C_GOLD)
	label.z_index = z
	parent.add_child(label)


## 灯笼：挂檐下，夜景里的暖色识别点
func _lantern(parent: Node2D, cx: float, cy: float, z: int = 6) -> void:
	_rect(parent, cx - 9.0, cy - 15.0, 18.0, 4.0, C_WOOD_DARK, z)
	_rect(parent, cx - 13.0, cy - 11.0, 26.0, 23.0, Color(0.72, 0.26, 0.19), z)
	_rect(parent, cx - 9.0, cy - 7.0, 18.0, 15.0, Color(0.96, 0.55, 0.30), z)
	_rect(parent, cx - 9.0, cy + 12.0, 18.0, 3.0, C_WOOD_DARK, z)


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
	match kind:
		"road_sign":
			_build_road_sign(cx, GROUND_Y, w, h, plaque_text)
		"offering_table":
			_build_offering_table(cx, GROUND_Y, w, h)
		"tombstone":
			_build_tombstone(cx, GROUND_Y, w, h)
		"stone_tablet":
			_build_stone_tablet(cx, GROUND_Y, w, h)
		"ancestral_hall":
			_build_ancestral_hall(cx, GROUND_Y, w, h)
		"archway":
			_build_archway(cx, GROUND_Y, w, h)
		"temple":
			_build_temple(cx, GROUND_Y, w, h)
		_:
			_landmarks.add_child(_make_block(cx, w, h, C_WALL))


## 起点路牌：石座 + 木柱 + 横板 + 小瓦顶。牌面文字由数据表第 7 项传入
## （2026-11-19：图一「墓地」、图二「村口」，不再写死「村口」）
func _build_road_sign(cx: float, bottom: float, w: float, h: float, text: String = "村口") -> void:
	_rect(_landmarks, cx - w * 0.5, bottom - 12.0, w, 12.0, C_STONE_DARK)
	_rect(_landmarks, cx - 5.0, bottom - h + 16.0, 10.0, h - 28.0, C_WOOD_DARK)
	_rect(_landmarks, cx - w * 0.5, bottom - h, w, 30.0, C_WOOD)
	_rect(_landmarks, cx - w * 0.5 + 3.0, bottom - h + 3.0, w - 6.0, 24.0, Color(0.24, 0.17, 0.13))
	var l := Label.new()
	l.text = text
	l.size = Vector2(w, 26.0)
	l.position = Vector2(cx - w * 0.5, bottom - h + 2.0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", C_GOLD)
	l.z_index = 6
	_landmarks.add_child(l)
	_roof(_landmarks, cx, bottom - h - 2.0, w + 14.0, 18.0)


## 供桌：桌面 + 桌腿 + 红桌围与折纹。素供摆在桌面（y = GROUND_Y - 90）不变
func _build_offering_table(cx: float, bottom: float, w: float, h: float) -> void:
	_rect(_landmarks, cx - w * 0.5 - 8.0, bottom - h - 4.0, w + 16.0, 4.0, C_WOOD_DARK)
	_rect(_landmarks, cx - w * 0.5 - 8.0, bottom - h, w + 16.0, 12.0, C_WOOD)
	_rect(_landmarks, cx - w * 0.5 + 12.0, bottom - h + 12.0, 14.0, h - 12.0, C_WOOD_DARK)
	_rect(_landmarks, cx + w * 0.5 - 26.0, bottom - h + 12.0, 14.0, h - 12.0, C_WOOD_DARK)
	_rect(_landmarks, cx - w * 0.5 + 20.0, bottom - h + 18.0, w - 40.0, h - 28.0, C_RED)
	_rect(_landmarks, cx - w * 0.5 + 24.0, bottom - h + 22.0, w - 48.0, 4.0, Color(0.76, 0.32, 0.24))
	var i := 0
	while i < 6:
		_rect(_landmarks, cx - w * 0.5 + 28.0 + float(i) * 32.0,
			bottom - h + 30.0, 3.0, h - 40.0, Color(0.42, 0.14, 0.12))
		i += 1


## 墓碑（图一墓地的门禁，2026-11-20 按用户指令替换「石敢当」）：
## 坟包 + 石基 + 拱顶碑身 + 竖排碑文 + 碑前香炉。纯视觉——判定只读 _chapters.gates。
## 数据表给的中心 2040 比门禁触发线 2100 靠左 60 px：玩家停在 2160 空气墙前
## （身体左缘约 2134），碑身右缘 2106，留 28 px 身位，读作「站在碑前」。
## 坟包再左移 52 px，露在碑的左侧——两者同宽时坟包会被碑整块挡住。
func _build_tombstone(cx: float, bottom: float, w: float, h: float) -> void:
	# 坟包：两枚地面以上的半椭圆（暗土 + 顶面受光），落在碑的左侧
	var mound_cx := cx - 52.0
	var mound_rx := w * 0.52
	_add_mound(mound_cx, bottom, mound_rx, 52.0, Color(0.27, 0.23, 0.19))
	_add_mound(mound_cx - 8.0, bottom, mound_rx * 0.66, 34.0, Color(0.33, 0.28, 0.23))
	# 坟头枯草（高低交错，压在土丘上缘）
	var g := 0
	while g < 4:
		var gx := mound_cx - mound_rx * 0.70 + float(g) * (mound_rx * 0.42)
		var gtop := 26.0 + float(g % 2) * 6.0
		_pl(_landmarks, [
			Vector2(gx - 3.0, bottom),
			Vector2(gx, bottom - gtop),
			Vector2(gx + 3.0, bottom),
		], Color(0.36, 0.34, 0.22))
		g += 1

	# 碑身：半椭圆碑首 + 直身（凸多边形，避免凹多边形剖分出错）
	var cap := w * 0.44
	var base_y := bottom - 16.0
	var top_y := base_y - (h - 18.0)
	var pts := []
	var steps := 12
	var s := 0
	while s <= steps:
		var a := PI - PI * float(s) / float(steps)
		pts.append(Vector2(cx + cos(a) * cap, top_y + cap - sin(a) * cap))
		s += 1
	pts.append(Vector2(cx + cap, base_y))
	pts.append(Vector2(cx - cap, base_y))
	_pl(_landmarks, pts, C_STONE)

	# 碑面：深色阴刻底 + 内嵌一层浅石
	var face_w := cap * 2.0 - 16.0
	var face_top := top_y + 22.0
	var face_h := base_y - face_top - 30.0
	_rect(_landmarks, cx - face_w * 0.5, face_top, face_w, face_h, Color(0.44, 0.43, 0.40))
	_rect(_landmarks, cx - face_w * 0.5 + 3.0, face_top + 3.0,
		face_w - 6.0, face_h - 6.0, Color(0.49, 0.48, 0.45))
	# 竖排碑文：四行 × 字号 18 约 96 px，碑面留 130 px（数据表 h=200）
	var t := Label.new()
	t.text = "亡\n者\n之\n墓"
	t.size = Vector2(face_w - 6.0, face_h - 6.0)
	t.position = Vector2(cx - (face_w - 6.0) * 0.5, face_top + 3.0)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 18)
	t.add_theme_color_override("font_color", Color(0.20, 0.19, 0.18))
	t.z_index = 6
	_landmarks.add_child(t)

	# 石基：压住碑身底缝
	_rect(_landmarks, cx - cap - 12.0, base_y, (cap + 12.0) * 2.0, 16.0, C_STONE_DARK)
	_rect(_landmarks, cx - cap - 6.0, base_y - 4.0, (cap + 6.0) * 2.0, 6.0, C_STONE)

	# 碑前香炉：深铜色，与灰石拉开明度差。整体压在碑面下缘与石基之间的空档里，
	# 炉身不遮碑文（第一版炉口顶到碑面上，把「墓」字盖掉了）
	_pl(_landmarks, [
		Vector2(cx - 15.0, bottom - 34.0), Vector2(cx + 15.0, bottom - 34.0),
		Vector2(cx + 11.0, bottom - 20.0), Vector2(cx - 11.0, bottom - 20.0),
	], Color(0.31, 0.25, 0.19))
	_rect(_landmarks, cx - 19.0, bottom - 38.0, 38.0, 5.0, Color(0.42, 0.34, 0.26))
	_rect(_landmarks, cx - 14.0, bottom - 37.0, 28.0, 3.0, Color(0.15, 0.12, 0.10))
	_rect(_landmarks, cx - 16.0, bottom - 20.0, 4.0, 5.0, Color(0.26, 0.21, 0.16))
	_rect(_landmarks, cx + 12.0, bottom - 20.0, 4.0, 5.0, Color(0.26, 0.21, 0.16))
	var k := 0
	while k < 3:
		var sx := cx - 9.0 + float(k) * 9.0
		_rect(_landmarks, sx, bottom - 54.0, 2.0, 17.0, Color(0.72, 0.62, 0.50))
		_rect(_landmarks, sx - 0.5, bottom - 57.0, 3.0, 3.0, Color(0.96, 0.58, 0.30))
		k += 1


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


## 祠堂：台基 + 阶 + 土墙木构 + 大屋顶 + 匾额 + 两盏灯笼
func _build_ancestral_hall(cx: float, bottom: float, w: float, h: float) -> void:
	_rect(_landmarks, cx - w * 0.5 - 10.0, bottom - 22.0, w + 20.0, 22.0, C_STONE_DARK)
	_rect(_landmarks, cx - 60.0, bottom - 22.0, 120.0, 22.0, C_STONE)
	_wall(_landmarks, cx, bottom - 22.0, w - 24.0, h - 86.0)
	_roof(_landmarks, cx, bottom - h + 66.0, w + 40.0, 78.0)
	_plaque(_landmarks, cx, bottom - h + 84.0, 116.0, "祠堂")
	_lantern(_landmarks, cx - w * 0.30, bottom - h * 0.52)
	_lantern(_landmarks, cx + w * 0.30, bottom - h * 0.52)


## 牌坊：双石柱 + 两道横梁 + 匾额 + 小瓦顶。整座落在暗区内，z 仍在遮罩之上
func _build_archway(cx: float, bottom: float, w: float, h: float) -> void:
	var half := w * 0.5
	for s in [-1.0, 1.0]:
		var px: float = cx + float(s) * (half - 16.0)
		_rect(_landmarks, px - 16.0, bottom - 14.0, 32.0, 14.0, C_STONE_DARK)
		_rect(_landmarks, px - 11.0, bottom - h + 48.0, 22.0, h - 62.0, C_STONE)
		_rect(_landmarks, px - 13.0, bottom - h + 44.0, 26.0, 8.0, C_STONE_DARK)
	_rect(_landmarks, cx - half, bottom - h * 0.54, w, 18.0, C_WOOD_DARK)
	_rect(_landmarks, cx - half - 8.0, bottom - h + 50.0, w + 16.0, 22.0, C_WOOD)
	_plaque(_landmarks, cx, bottom - h * 0.54 + 9.0, 96.0, "牌坊")
	_roof(_landmarks, cx, bottom - h + 46.0, w + 34.0, 52.0)


## 土地庙：台基 + 墙体 + 屋顶 + 匾额 + 灯笼 + 门前香炉
func _build_temple(cx: float, bottom: float, w: float, h: float) -> void:
	_rect(_landmarks, cx - w * 0.5 - 12.0, bottom - 20.0, w + 24.0, 20.0, C_STONE_DARK)
	_wall(_landmarks, cx, bottom - 20.0, w - 40.0, h - 96.0)
	_roof(_landmarks, cx, bottom - h + 72.0, w + 44.0, 88.0)
	_plaque(_landmarks, cx, bottom - h + 88.0, 128.0, "土地庙")
	_lantern(_landmarks, cx - w * 0.32, bottom - h * 0.50)
	_lantern(_landmarks, cx + w * 0.32, bottom - h * 0.50)
	_rect(_landmarks, cx - 30.0, bottom - 30.0, 60.0, 8.0, C_STONE_DARK)
	_rect(_landmarks, cx - 24.0, bottom - 30.0, 48.0, 26.0, C_STONE)
	_rect(_landmarks, cx - 18.0, bottom - 26.0, 36.0, 12.0, C_STONE_DARK)


## 门楼：图一是过门切场景（青石框），图二是终点庙门（暖光，C13 唯一暖色光源）
func _build_gatehouse(cx: float, warm: bool) -> void:
	var frame := C_WOOD if warm else C_STONE
	var glow := Color(0.98, 0.78, 0.46) if warm else Color(0.62, 0.60, 0.56)
	var bottom := GROUND_Y
	_rect(_landmarks, cx - 66.0, bottom - 210.0, 22.0, 210.0, frame)
	_rect(_landmarks, cx + 44.0, bottom - 210.0, 22.0, 210.0, frame)
	_rect(_landmarks, cx - 76.0, bottom - 214.0, 152.0, 22.0, C_WOOD_DARK)
	_rect(_landmarks, cx - 42.0, bottom - 192.0, 84.0, 192.0, glow)
	_rect(_landmarks, cx - 1.5, bottom - 192.0, 3.0, 192.0, C_WOOD_DARK)
	var row := 0
	while row < 3:
		var y := bottom - 44.0 - float(row) * 42.0
		_rect(_landmarks, cx - 28.0, y, 6.0, 6.0, C_WOOD_DARK)
		_rect(_landmarks, cx + 22.0, y, 6.0, 6.0, C_WOOD_DARK)
		row += 1
	_roof(_landmarks, cx, bottom - 218.0, 168.0, 34.0)


## 神龛：瓦顶 + 龛内暗腔 + 立柱 + 神位牌 + 香案 + 案上红烛（坐标由表驱动）。
## 除红烛外均为静态景物，不触发任何规则（C14）。
func _add_shrine() -> void:
	var X := float(_data["shrine_x"])
	const W := 200.0
	const H := 256.0
	var altar_top := GROUND_Y - 92.0   # 红烛落点：与旧版一致，不改拾取判定

	# 石基 + 龛室暗腔
	_rect(_landmarks, X - W * 0.5 - 6.0, GROUND_Y - 18.0, W + 12.0, 18.0, C_STONE_DARK)
	_rect(_landmarks, X - 70.0, GROUND_Y - 232.0, 140.0, 214.0, Color(0.22, 0.18, 0.16))
	# 左右朱漆立柱 + 柱础
	_rect(_landmarks, X - 84.0, GROUND_Y - 232.0, 16.0, 214.0, C_WOOD)
	_rect(_landmarks, X + 68.0, GROUND_Y - 232.0, 16.0, 214.0, C_WOOD)
	_rect(_landmarks, X - 88.0, GROUND_Y - 18.0, 24.0, 10.0, C_STONE_DARK)
	_rect(_landmarks, X + 64.0, GROUND_Y - 18.0, 24.0, 10.0, C_STONE_DARK)
	# 龛内神位牌 + 出檐小瓦顶
	_plaque(_landmarks, X, GROUND_Y - 190.0, 76.0, "神位")
	_roof(_landmarks, X, GROUND_Y - 236.0, W + 26.0, 34.0)
	# 龛内香案：案面 + 两条案腿（案面 y 保持旧值，红烛仍落在原位）
	_rect(_landmarks, X - 58.0, altar_top, 116.0, 10.0, C_WOOD)
	_rect(_landmarks, X - 52.0, altar_top + 10.0, 12.0, 42.0, C_WOOD_DARK)
	_rect(_landmarks, X + 40.0, altar_top + 10.0, 12.0, 42.0, C_WOOD_DARK)

	_add_label("神龛", X, GROUND_Y - H - 36.0)
	_spawn_red_candles(X, altar_top)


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
	# 石础 + 刻纹柱身 + 烛盘；火苗仍落在 GROUND_Y - 88（点烛判定的视觉锚点不变）
	_rect(_landmarks, x - 34.0, GROUND_Y - 12.0, 68.0, 12.0, C_STONE_DARK)
	_rect(_landmarks, x - 20.0, GROUND_Y - 76.0, 40.0, 64.0, C_STONE)
	_rect(_landmarks, x - 20.0, GROUND_Y - 56.0, 40.0, 4.0, C_STONE_DARK)
	_rect(_landmarks, x - 20.0, GROUND_Y - 36.0, 40.0, 4.0, C_STONE_DARK)
	_rect(_landmarks, x - 28.0, GROUND_Y - 88.0, 56.0, 12.0, C_STONE_DARK)
	_rect(_landmarks, x - 22.0, GROUND_Y - 92.0, 44.0, 6.0, C_STONE)
	_add_label("烛台", x, GROUND_Y - 190.0)  # 抬高：否则玩家站在烛台前会把标签挡住
	# 点亮后才出现的暖光晕：先添加，让火苗盖在光晕之上。
	# 旧版 8 点手绘顶点是凹多边形，Godot 剖分后只画出一块三角形亮斑（2026-11-19 实测）；
	# 改为按角度均分的凸椭圆，圆心对齐火苗，不再偏下。
	_altar_glow = Polygon2D.new()
	_altar_glow.color = Color(1.0, 0.80, 0.45, 1.0)
	_altar_glow.modulate.a = 0.0
	_altar_glow.z_index = 6
	_altar_glow.position = Vector2(x, GROUND_Y - 88.0)
	_altar_glow.polygon = _make_ellipse(92.0, 64.0, 16)
	_altar_glow.visible = false
	_landmarks.add_child(_altar_glow)

	# 火苗初始缩在烛盘里，点烛时窜起（缩放只影响画面，不影响拾取/判定）
	_altar_flame = Polygon2D.new()
	_altar_flame.color = Color(1.0, 0.86, 0.52, 0.95)
	_altar_flame.z_index = 6
	_altar_flame.polygon = PackedVector2Array([
		Vector2(0, 0), Vector2(-7, -12), Vector2(0, -30), Vector2(7, -12),
	])
	_altar_flame.position = Vector2(x, GROUND_Y - 88.0)
	_altar_flame.scale = Vector2(0.35, 0.10)
	_altar_flame.visible = false
	_landmarks.add_child(_altar_flame)


# --- 亮灯的屋子（§9.50）：一间还点着灯的民居，门缝的光会把魂吸住 ---

## 民居（亮灯的屋）已于 2026-12-07 按 D08 §2.9 删除：与「放灯」同母题，只留放灯。


# --- 槐树禁忌：槐下摇铃 → 铃声闷响、灯焰转青、怨念增加、魂幡显现 ---

const BANNER_REVEAL_TIME := 0.55  ## 魂幡自上方飘落的时长（纯表现）
const BANNER_SWAY_HZ := 0.55      ## 幡布飘摆频率（纯表现）

## 魂幡（2026-11-19 重做）：悬在半空的招魂幡，不落地。
## 结构：横杆悬于 y=GROUND_Y-372，两端细索向上收拢到一点再渐隐（读作「被无形之物提着」），
## 幡布自横杆垂下 226 px，两侧各一条细飘带。初始隐藏，首次槐下摇铃才自上方飘落淡入。
## 全部挂在 root 下，root.z_index=6（暗区遮罩 5 之上，因此暗处也能看见）。纯表现，零判定。
func _add_soul_banner() -> void:
	var x := float(_data["banner_x"])
	var y_bar := GROUND_Y - 372.0     # 横杆高度
	var y_anchor := GROUND_Y - 496.0  # 两端细索的汇聚点：抬到树冠之上，才读作「从空中提下来」

	var root := Node2D.new()
	root.z_index = 5  # 与暗区遮罩同层但后添加（因此不被压暗），低于人物 z=6（玩家可从幡前走过）
	root.visible = false
	_landmarks.add_child(root)
	_banner = root

	# --- 悬索：横杆两端向上收拢到一点，越往上越淡（无形提手） ---
	for side in [-1.0, 1.0]:
		var dir: float = float(side)   # 必须显式转型：数组元素是 Variant
		var ex := x + dir * 44.0
		_pl(root, [
			Vector2(ex, y_bar + 1.0), Vector2(x - dir * 3.0, y_anchor + 2.0),
			Vector2(x + dir * 3.0, y_anchor - 2.0), Vector2(ex + dir * 3.0, y_bar + 1.0),
		], Color(0.17, 0.16, 0.17, 0.72))
	# 汇聚点以上：两段更淡的短索，渐渐化进夜色
	_pl(root, [
		Vector2(x - 3.0, y_anchor + 2.0), Vector2(x + 3.0, y_anchor - 2.0),
		Vector2(x + 2.0, y_anchor - 44.0), Vector2(x - 2.0, y_anchor - 40.0),
	], Color(0.17, 0.16, 0.17, 0.34))
	_pl(root, [
		Vector2(x - 2.0, y_anchor - 40.0), Vector2(x + 2.0, y_anchor - 44.0),
		Vector2(x + 1.0, y_anchor - 88.0), Vector2(x - 1.0, y_anchor - 84.0),
	], Color(0.17, 0.16, 0.17, 0.12))

	# --- 横杆：深木 + 亮棱 + 两端铜箍 ---
	_rect(root, x - 50.0, y_bar, 100.0, 7.0, C_WOOD_DARK)
	_rect(root, x - 50.0, y_bar, 100.0, 2.4, Color(0.46, 0.36, 0.26))
	_rect(root, x - 53.0, y_bar - 1.0, 5.0, 9.0, C_GOLD)
	_rect(root, x + 48.0, y_bar - 1.0, 5.0, 9.0, C_GOLD)

	# --- 幡布：独立节点，绕横杆中点摆动 ---
	var cloth := Node2D.new()
	cloth.position = Vector2(x, y_bar + 7.0)
	root.add_child(cloth)
	_banner_cloth = cloth

	# 主布：略上收下放的梯形（凸），米黄纸色——不能太白，否则被灯光一照就过曝成光柱
	_pl(cloth, [
		Vector2(-38.0, 0.0), Vector2(38.0, 0.0),
		Vector2(33.0, 226.0), Vector2(-33.0, 226.0),
	], Color(0.69, 0.66, 0.57))
	# 左右两道折痕暗面：给平面布一点体积
	_pl(cloth, [
		Vector2(-38.0, 0.0), Vector2(-23.0, 0.0),
		Vector2(-20.0, 226.0), Vector2(-33.0, 226.0),
	], Color(0.57, 0.54, 0.46))
	_pl(cloth, [
		Vector2(25.0, 0.0), Vector2(38.0, 0.0),
		Vector2(33.0, 226.0), Vector2(22.0, 226.0),
	], Color(0.62, 0.59, 0.51))
	# 中央折线
	_pl(cloth, [
		Vector2(-2.0, 8.0), Vector2(2.0, 8.0),
		Vector2(3.0, 220.0), Vector2(-1.0, 220.0),
	], Color(0.62, 0.59, 0.51, 0.55))
	# 横向布纹：三道淡压痕，灯光打上来时能读出「布」而不是一块光
	var wefts := [58.0, 116.0, 174.0]
	for wy in wefts:
		var wyy: float = float(wy)
		_pl(cloth, [
			Vector2(-35.0, wyy), Vector2(35.0, wyy),
			Vector2(35.0, wyy + 3.0), Vector2(-35.0, wyy + 3.0),
		], Color(0.58, 0.55, 0.47, 0.20))
	# 顶部系布：压在横杆下方的一道暗带
	_pl(cloth, [
		Vector2(-40.0, -4.0), Vector2(40.0, -4.0),
		Vector2(38.0, 11.0), Vector2(-38.0, 11.0),
	], Color(0.54, 0.49, 0.40))
	# 撕裂下摆：四枚下垂尖齿（三角恒凸，避免凹多边形剖分出错）
	var teeth := [
		[-31.0, -12.0, 30.0], [-11.0, 9.0, 20.0],
		[10.0, 30.0, 34.0], [31.0, 31.0, 16.0],
	]
	for t in teeth:
		var ta: float = float(t[0])
		var tb: float = float(t[1])
		var tl: float = float(t[2])
		_pl(cloth, [
			Vector2(ta, 224.0), Vector2(tb, 224.0), Vector2((ta + tb) * 0.5, 224.0 + tl),
		], Color(0.66, 0.63, 0.55))

	# 幡上竖排字：z 用绝对值，避免被布层按相对 z 覆盖
	var label := Label.new()
	label.z_as_relative = false
	label.z_index = 20
	label.text = "槐\n下\n莫\n摇\n铃"
	label.size = Vector2(66.0, 200.0)
	label.position = Vector2(-33.0, 28.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 21)
	label.add_theme_color_override("font_color", Color(0.26, 0.06, 0.05))
	label.add_theme_color_override("font_shadow_color", Color(0.62, 0.58, 0.49, 0.7))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	cloth.add_child(label)

	# --- 飘带：横杆两端各一条，比幡布更轻、摆幅更大 ---
	for side in [-1.0, 1.0]:
		var dir: float = float(side)
		var ribbon := Node2D.new()
		ribbon.position = Vector2(x + dir * 47.0, y_bar + 5.0)
		root.add_child(ribbon)
		_pl(ribbon, [
			Vector2(-5.0, 0.0), Vector2(5.0, 0.0),
			Vector2(3.0, 118.0), Vector2(-3.0, 118.0),
		], Color(0.70, 0.67, 0.59, 0.92))
		_pl(ribbon, [
			Vector2(-3.0, 116.0), Vector2(3.0, 116.0), Vector2(0.0, 142.0),
		], Color(0.70, 0.67, 0.59, 0.92))
		if dir < 0.0:
			_banner_ribbon_l = ribbon
		else:
			_banner_ribbon_r = ribbon


## 魂幡的显现与飘摆：只改自身 transform / modulate，不参与任何判定。
func _update_banner(delta: float) -> void:
	if _banner == null or not _banner.visible:
		return
	_banner_sway += delta * TAU * BANNER_SWAY_HZ
	if _banner_reveal < 1.0:
		_banner_reveal = minf(_banner_reveal + delta / BANNER_REVEAL_TIME, 1.0)
		var k: float = 1.0 - pow(1.0 - _banner_reveal, 3.0)   # 缓出
		_banner.position.y = -64.0 * (1.0 - k)
		_banner.modulate.a = k
	if _banner_cloth != null:
		_banner_cloth.rotation = sin(_banner_sway) * 0.026
	if _banner_ribbon_l != null:
		_banner_ribbon_l.rotation = sin(_banner_sway + 0.8) * 0.070
	if _banner_ribbon_r != null:
		_banner_ribbon_r.rotation = sin(_banner_sway + 0.4) * 0.062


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
## 先铺一条比地面亮的瓦砾底衬（读作「这段地面不一样」），再撒碎片——只靠碎片在暗处读不出来
func _build_shards() -> void:
	var from_x: float = _data["shards"][0]
	var to_x: float = _data["shards"][1]
	var root := Node2D.new()
	root.z_index = 4  # 遮罩（5）之下：会被压暗，保留「暗处只在反光里看见」的读法
	_landmarks.add_child(root)

	var bed := Polygon2D.new()
	bed.color = Color(0.58, 0.60, 0.66, 0.55)
	bed.polygon = PackedVector2Array([
		Vector2(from_x, GROUND_Y - 14.0), Vector2(to_x, GROUND_Y - 14.0),
		Vector2(to_x, GROUND_Y), Vector2(from_x, GROUND_Y),
	])
	root.add_child(bed)

	var i := 0
	while i < 9:
		var x := from_x + 14.0 + float(i) * 15.0
		var shard := Polygon2D.new()
		shard.color = Color(0.88, 0.90, 0.94, 0.95)
		shard.polygon = PackedVector2Array([
			Vector2(-10, 0), Vector2(-2, -9), Vector2(7, -6), Vector2(11, 0),
		])
		shard.position = Vector2(x, GROUND_Y)
		root.add_child(shard)
		_shard_polys.append(shard)
		i += 1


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
	for shard in _shard_polys:
		var poly := shard as Polygon2D
		var tw := create_tween()
		tw.tween_property(poly, "color", Color(1.0, 0.96, 0.80, 1.0), 0.06)
		tw.tween_property(poly, "color", Color(0.80, 0.82, 0.86, 0.75), 0.35)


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

	# 断茬：两侧各伸进缺口一小段，浅一档，读作「桥面在这里断了」
	var stub_col := Color(0.40, 0.37, 0.34)
	_landmarks.add_child(_make_deck(gap_from - 26.0, gap_from + 22.0, stub_col))
	_landmarks.add_child(_make_deck(gap_to - 22.0, gap_to + 26.0, stub_col))
	_add_label("断桥", (gap_from + gap_to) * 0.5, GROUND_Y - 236.0)

	# 对岸门环：石柱 + 中空金环，是魂要够的那个点
	# 门环石柱：柱础 + 刻纹柱身 + 柱头帽（金环落点 GROUND_Y-104 不变）
	_rect(_landmarks, switch_x - 20.0, GROUND_Y - 12.0, 40.0, 12.0, C_STONE_DARK)
	_rect(_landmarks, switch_x - 15.0, GROUND_Y - 108.0, 30.0, 96.0, C_STONE)
	_rect(_landmarks, switch_x - 15.0, GROUND_Y - 80.0, 30.0, 3.0, C_STONE_DARK)
	_rect(_landmarks, switch_x - 15.0, GROUND_Y - 52.0, 30.0, 3.0, C_STONE_DARK)
	_rect(_landmarks, switch_x - 19.0, GROUND_Y - 112.0, 38.0, 8.0, C_STONE_DARK)
	for i in [0, 1]:
		var ring := Polygon2D.new()
		ring.z_index = 6
		# 外圈金、内圈夜色 → 读作「环」而不是「一条金条」
		ring.color = Color(0.90, 0.76, 0.46) if i == 0 else Color(0.10, 0.11, 0.15)
		var r := 15.0 if i == 0 else 8.0
		ring.polygon = PackedVector2Array([
			Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0),
		])
		ring.position = Vector2(switch_x, GROUND_Y - 104.0)
		_landmarks.add_child(ring)
	_add_label("门环", switch_x, GROUND_Y - 300.0)

	# 三块桥板：与地面同高（y 940–958），触发前不可见；落下时从上方掉到位
	var span := (gap_to - gap_from) / 3.0
	var i := 0
	while i < 3:
		var x0 := gap_from + span * float(i) + 2.0
		var x1 := gap_from + span * float(i + 1) - 2.0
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
	body.position = Vector2(wall_x, GROUND_Y - 320.0)
	_landmarks.add_child(body)
	_bridge_wall = body


# --- 交互提示与「同意」结算：墓碑交供品、祠堂上供红烛，都必须按 E ---

## 只做提示：三处共用同一个 interact 键，按优先级取文案（位置互不重叠，不会同时成立）
func _update_interact_hint() -> void:
	var key := ""
	if not _finished:
		if not _near_bonfire().is_empty():
			key = "bonfire"
		elif _can_light_altar():
			key = "altar"
		elif _can_offer_candles():
			key = "candle"
		elif _can_pass_gate():
			key = "gate"
		elif _can_send_soul():
			key = "send"
		elif player.lamp.placed and not player.lamp.knocked \
				and absf(player.global_position.x - player.lamp.global_position.x) <= GameConfig.LAMP_PICKUP_R:
			key = "pickup"
		elif _in_dark(player.global_position):
			key = "slow"
	if key == _hint_key:
		return
	_hint_key = key
	match key:
		"bonfire":
			hud.set_interact_hint(true, "按 E 点篝火")
		"altar":
			hud.set_interact_hint(true, "按 E 点灯（站定）")
		"slow":
			hud.set_interact_hint(true, "Ctrl　缓行")
		"candle":
			hud.set_interact_hint(true, "按 E 上供香烛")
		"gate":
			hud.set_interact_hint(true, "按 E 上供")
		"send":
			hud.set_interact_hint(true, "按 E 遣魂")
		"pickup":
			hud.set_interact_hint(true, "按 F 提灯")
		_:
			hud.set_interact_hint(false)


## 当前可交供品的门禁（未开、已到触发线、供品够）；没有则返回空字典
func _gate_ready() -> Dictionary:
	var free := _gate_free.has(_chapter)  # 执念满足：魂自己肯走，这一章的门不再收供品
	for gate in _gates:
		if bool(gate["opened"]):
			continue
		var def: Dictionary = gate["def"]
		if player.global_position.x < float(def["x"]) + 10.0:
			continue
		if not free and _total_offerings() < int(def.get("need", GameConfig.OFFERING_GATE)):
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
		_altar_glow.modulate.a = 0.22 * ease
	if p >= 1.0:
		_altar_light_t = -1.0


## 祠堂：在范围内且身上有红烛
func _can_offer_candles() -> bool:
	if _candles <= 0:
		return false
	if float(_data.get("ancestral_x", 0.0)) <= 0.0:
		return false
	return absf(player.global_position.x - float(_data["ancestral_x"])) <= ANCESTRAL_HALF


## 玩家按 E：篝火 → 烛台 → 祠堂香案 → 墓碑门禁 → 遣魂（位置互不重叠）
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
	if _finished or _respawning:
		return
	var bonfire := _near_bonfire()
	if not bonfire.is_empty():
		_light_bonfire(bonfire)
		return
	if _can_light_altar():
		_start_altar_charge()
		return
	if _can_offer_candles():
		_offer_candles()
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
	var from_offerings := 0
	var from_candles := 0
	if not _gate_free.has(_chapter):
		from_offerings = mini(_offerings, need)
		_offerings -= from_offerings
		from_candles = need - from_offerings
		_candles -= from_candles
	hud.set_offering(_offerings, _candles)
	gate["opened"] = true
	_gates_opened[_gate_key(def)] = true   # 复活后不必重交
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


## 规则句已改场景碑刻（_build_rule_tablets），HUD 不再显示。


func _clear_interact_hint() -> void:
	_hint_key = ""
	hud.set_interact_hint(false)


## 树冠叶团：一颗凸椭圆的叶簇，按绝对坐标落位（纯表现，z=6）
func _add_canopy_blob(px: float, py: float, rx: float, ry: float, color: Color) -> void:
	var blob := Polygon2D.new()
	blob.color = color
	blob.z_index = 6
	blob.position = Vector2(px, py)
	blob.polygon = _make_ellipse(rx, ry, 14)
	_landmarks.add_child(blob)


## 地上的坟包：只画地面线以上的半椭圆（底边就是地面线），读作「隆起的丘」。
## 2026-11-21 按用户反馈改：原来是整颗椭圆且中心比地面低 10 px，下半截沉进地面还
## 盖住地面色，看起来像碑底贴着一块椭圆；同时坟包是暖褐色，被灯笼照亮后成了
## 碑左一团暖光，被读成「香火的光跑偏了」。故不吃 2D 光照，夜里保持暗土剪影。
func _add_mound(px: float, py: float, rx: float, ry: float, color: Color) -> void:
	var blob := Polygon2D.new()
	blob.color = color
	blob.z_index = 6
	blob.position = Vector2(px, py)
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	blob.material = mat
	var pts := PackedVector2Array()
	var seg := 16
	var i := 0
	while i <= seg:
		var a := PI * float(i) / float(seg)
		pts.append(Vector2(cos(a) * rx, -sin(a) * ry))
		i += 1
	blob.polygon = pts
	_landmarks.add_child(blob)


## 槐树：单独画树干 + 树冠，并越过暗区遮罩取值（剪影可见，但本身不被照亮）
func _add_huai_tree() -> void:
	var TRUNK_X := float(_data["huai_x"])
	const TRUNK_H := 300.0
	var cy := GROUND_Y - TRUNK_H   # 树冠锚点：与原实现一致，标签位置不动

	# --- 树根：两条斜撑扎进地面（保留原锚点） ---
	_pl(_landmarks, [
		Vector2(TRUNK_X - 34.0, GROUND_Y - 36.0), Vector2(TRUNK_X - 10.0, GROUND_Y - 104.0),
		Vector2(TRUNK_X - 4.0, GROUND_Y), Vector2(TRUNK_X - 26.0, GROUND_Y),
	], Color(0.30, 0.24, 0.19))
	_pl(_landmarks, [
		Vector2(TRUNK_X + 34.0, GROUND_Y - 36.0), Vector2(TRUNK_X + 10.0, GROUND_Y - 104.0),
		Vector2(TRUNK_X + 4.0, GROUND_Y), Vector2(TRUNK_X + 26.0, GROUND_Y),
	], Color(0.30, 0.24, 0.19))

	# --- 树干：上窄下宽的锥形，代替原矩形 ---
	_pl(_landmarks, [
		Vector2(TRUNK_X - 33.0, GROUND_Y), Vector2(TRUNK_X - 21.0, cy + 6.0),
		Vector2(TRUNK_X + 21.0, cy + 6.0), Vector2(TRUNK_X + 33.0, GROUND_Y),
	], Color(0.40, 0.32, 0.26))
	# 树皮竖纹：沿锥度斜排，深一档
	_pl(_landmarks, [
		Vector2(TRUNK_X - 19.0, GROUND_Y - 12.0), Vector2(TRUNK_X - 12.0, cy + 14.0),
		Vector2(TRUNK_X - 8.0, cy + 14.0), Vector2(TRUNK_X - 13.0, GROUND_Y - 12.0),
	], Color(0.32, 0.25, 0.20))
	_pl(_landmarks, [
		Vector2(TRUNK_X + 9.0, GROUND_Y - 24.0), Vector2(TRUNK_X + 5.0, cy + 30.0),
		Vector2(TRUNK_X + 9.0, cy + 30.0), Vector2(TRUNK_X + 14.0, GROUND_Y - 24.0),
	], Color(0.32, 0.25, 0.20))

	# --- 枝干：从树干上端分四叉伸出，作为树冠的骨架 ---
	# 左大枝 / 右大枝
	_pl(_landmarks, [
		Vector2(TRUNK_X - 16.0, cy + 44.0), Vector2(TRUNK_X - 122.0, cy - 44.0),
		Vector2(TRUNK_X - 116.0, cy - 56.0), Vector2(TRUNK_X - 8.0, cy + 30.0),
	], Color(0.36, 0.28, 0.22))
	_pl(_landmarks, [
		Vector2(TRUNK_X + 16.0, cy + 40.0), Vector2(TRUNK_X + 128.0, cy - 52.0),
		Vector2(TRUNK_X + 121.0, cy - 64.0), Vector2(TRUNK_X + 8.0, cy + 26.0),
	], Color(0.36, 0.28, 0.22))
	# 中上部两小枝
	_pl(_landmarks, [
		Vector2(TRUNK_X - 8.0, cy + 10.0), Vector2(TRUNK_X - 58.0, cy - 122.0),
		Vector2(TRUNK_X - 50.0, cy - 128.0), Vector2(TRUNK_X - 2.0, cy - 6.0),
	], Color(0.36, 0.28, 0.22))
	_pl(_landmarks, [
		Vector2(TRUNK_X + 8.0, cy + 8.0), Vector2(TRUNK_X + 66.0, cy - 116.0),
		Vector2(TRUNK_X + 57.0, cy - 124.0), Vector2(TRUNK_X + 2.0, cy - 8.0),
	], Color(0.36, 0.28, 0.22))

	# --- 树冠：三叠叶团（2026-11-19 重做）---
	# 原来是一整块九边形，边缘是平直的八角硬边，读作「伞盖」。改为三层重叠凸椭圆：
	# 外轮廓 → 中层主色 → 顶层高光，边缘由圆团咬合而成，才有老槐蓬乱的感觉。
	# 表项：[相对树冠锚点 x, y, 半宽, 半高]
	var canopy_outer := [
		[-146.0, -44.0, 48.0, 38.0], [-116.0, -98.0, 52.0, 42.0],
		[-62.0, -152.0, 48.0, 40.0], [-2.0, -172.0, 52.0, 42.0],
		[58.0, -150.0, 50.0, 40.0], [112.0, -98.0, 52.0, 42.0],
		[146.0, -42.0, 46.0, 36.0], [-112.0, -12.0, 52.0, 34.0],
		[-40.0, -34.0, 68.0, 42.0], [44.0, -30.0, 66.0, 42.0],
		[108.0, -8.0, 48.0, 32.0], [4.0, -96.0, 62.0, 44.0],
	]
	for co in canopy_outer:
		_add_canopy_blob(TRUNK_X + float(co[0]), cy + float(co[1]),
			float(co[2]), float(co[3]), Color(0.24, 0.34, 0.26))
	var canopy_mid := [
		[-110.0, -88.0, 38.0, 30.0], [-64.0, -132.0, 40.0, 32.0],
		[-6.0, -150.0, 42.0, 33.0], [52.0, -130.0, 38.0, 30.0],
		[102.0, -80.0, 36.0, 28.0], [-58.0, -46.0, 46.0, 32.0],
		[40.0, -44.0, 44.0, 31.0], [6.0, -84.0, 40.0, 30.0],
	]
	for cm in canopy_mid:
		_add_canopy_blob(TRUNK_X + float(cm[0]), cy + float(cm[1]),
			float(cm[2]), float(cm[3]), Color(0.33, 0.45, 0.33))
	# 顶层高光：只压在受光的上半侧，下半侧留深色，避免整体发亮
	var canopy_top := [
		[-92.0, -104.0, 26.0, 20.0], [-34.0, -146.0, 24.0, 18.0],
		[26.0, -134.0, 25.0, 19.0], [78.0, -92.0, 22.0, 17.0],
		[-14.0, -108.0, 20.0, 15.0],
	]
	for ct in canopy_top:
		_add_canopy_blob(TRUNK_X + float(ct[0]), cy + float(ct[1]),
			float(ct[2]), float(ct[3]), Color(0.41, 0.53, 0.39))

	# --- 垂枝：国槐的标志性下垂细枝，挂在树冠下沿 ---
	var i := -3.0
	while i <= 3.0:
		var bx := TRUNK_X + i * 40.0
		var drop := 22.0 + absf(3.0 - absf(i)) * 5.0
		_pl(_landmarks, [
			Vector2(bx - 2.0, cy + 4.0), Vector2(bx + 2.0, cy + 4.0),
			Vector2(bx + 1.0, cy + drop), Vector2(bx - 1.0, cy + drop),
		], Color(0.30, 0.42, 0.31))
		i += 1.0

	# --- 气根垂须（2026-11-19 增）：老槐标志性长须，从各大枝垂下，末端坠一团叶 ---
	# [相对树冠锚点的 x, y, 须长, 末端横向漂移]
	var beards := [
		[-118.0, -36.0, 132.0, -10.0],
		[-64.0, -120.0, 104.0, 8.0],
		[-20.0, -168.0, 86.0, -6.0],
		[46.0, -152.0, 116.0, 10.0],
		[108.0, -60.0, 140.0, -8.0],
		[152.0, -8.0, 92.0, 6.0],
	]
	for bd in beards:
		var bdx: float = float(bd[0])
		var bdy: float = float(bd[1])
		var bdl: float = float(bd[2])
		var bdw: float = float(bd[3])
		var bsx := TRUNK_X + bdx
		var bsy := cy + bdy
		# 两段折线：先直后飘，须身才不是一根直棍
		var mid_y := bsy + bdl * 0.58
		var mid_x := bsx + bdw * 0.35
		_pl(_landmarks, [
			Vector2(bsx - 1.5, bsy), Vector2(bsx + 1.5, bsy),
			Vector2(mid_x + 1.1, mid_y), Vector2(mid_x - 1.1, mid_y),
		], Color(0.29, 0.39, 0.30))
		_pl(_landmarks, [
			Vector2(mid_x - 1.1, mid_y), Vector2(mid_x + 1.1, mid_y),
			Vector2(bsx + bdw + 0.9, bsy + bdl), Vector2(bsx + bdw - 0.9, bsy + bdl),
		], Color(0.31, 0.41, 0.32))
		# 末端：倒垂的小叶尖（三角，恒凸）
		_pl(_landmarks, [
			Vector2(bsx + bdw - 3.0, bsy + bdl - 2.0),
			Vector2(bsx + bdw + 3.0, bsy + bdl - 2.0),
			Vector2(bsx + bdw + 1.0, bsy + bdl + 9.0),
		], Color(0.36, 0.48, 0.36))

	# --- 穿出树冠的枯枝：主干两段 + 一根分叉，暗示这棵槐已枯了一半 ---
	# [起点 x, 起点 y, 终点 x, 终点 y]（均相对树冠锚点）
	var dead_boughs := [
		[-150.0, -96.0, -206.0, -168.0],
		[36.0, -196.0, 92.0, -268.0],
		[140.0, -104.0, 214.0, -150.0],
	]
	for db in dead_boughs:
		var dax: float = float(db[0])
		var day: float = float(db[1])
		var dbx: float = float(db[2])
		var dby: float = float(db[3])
		var stx := TRUNK_X + dax
		var sty := cy + day
		var edx := TRUNK_X + dbx
		var edy := cy + dby
		var mdx := (stx + edx) * 0.5 - (edy - sty) * 0.06
		var mdy := (sty + edy) * 0.5 + (edx - stx) * 0.06
		# 主干两段：根部粗、梢部细
		_pl(_landmarks, [
			Vector2(stx - 5.0, sty), Vector2(stx + 5.0, sty),
			Vector2(mdx + 3.2, mdy), Vector2(mdx - 3.2, mdy),
		], Color(0.22, 0.26, 0.22))
		_pl(_landmarks, [
			Vector2(mdx - 3.2, mdy), Vector2(mdx + 3.2, mdy), Vector2(edx, edy),
		], Color(0.22, 0.26, 0.22))
		# 中段分叉出一根小枯枝
		var fkx := mdx + (edx - mdx) * 0.45
		var fky := mdy + (edy - mdy) * 0.45
		_pl(_landmarks, [
			Vector2(fkx - 1.6, fky), Vector2(fkx + 1.6, fky),
			Vector2(fkx + (edx - stx) * 0.22, fky - absf(edy - sty) * 0.30 - 18.0),
		], Color(0.22, 0.26, 0.22))

	# --- 树干：树瘤与裂口（树干本体在 GROUND_Y..cy+6 之间） ---
	# 树瘤三处，用凸椭圆画鼓包
	var burls := [
		[-16.0, -168.0, 13.0, 20.0],
		[15.0, -102.0, 10.0, 15.0],
		[-8.0, -58.0, 8.0, 12.0],
	]
	for bu in burls:
		var bux: float = float(bu[0])
		var buy: float = float(bu[1])
		var burx: float = float(bu[2])
		var bury: float = float(bu[3])
		var burl := Polygon2D.new()
		burl.color = Color(0.35, 0.28, 0.22)
		burl.position = Vector2(TRUNK_X + bux, GROUND_Y + buy)
		burl.polygon = _make_ellipse(burx, bury, 12)
		burl.z_index = 6
		_landmarks.add_child(burl)
	# 一道纵向裂口
	_pl(_landmarks, [
		Vector2(TRUNK_X + 4.0, GROUND_Y - 206.0), Vector2(TRUNK_X + 9.0, GROUND_Y - 200.0),
		Vector2(TRUNK_X + 7.0, GROUND_Y - 98.0), Vector2(TRUNK_X + 2.0, GROUND_Y - 104.0),
	], Color(0.21, 0.16, 0.13))

	# --- 地面：外扩根系 + 落叶 + 枯草，把树扎进地里 ---
	_pl(_landmarks, [
		Vector2(TRUNK_X - 88.0, GROUND_Y + 6.0),
		Vector2(TRUNK_X - 26.0, GROUND_Y - 34.0),
		Vector2(TRUNK_X - 14.0, GROUND_Y + 4.0),
	], Color(0.28, 0.22, 0.17))
	_pl(_landmarks, [
		Vector2(TRUNK_X + 88.0, GROUND_Y + 8.0),
		Vector2(TRUNK_X + 30.0, GROUND_Y - 30.0),
		Vector2(TRUNK_X + 16.0, GROUND_Y + 2.0),
	], Color(0.28, 0.22, 0.17))
	# 落叶：几片菱形（凸），散在树根周围
	var litter := [
		[-128.0, 6.0, 6.0], [-98.0, 16.0, 4.0], [-52.0, 9.0, 5.0],
		[58.0, 7.0, 6.0], [98.0, 18.0, 4.0], [136.0, 4.0, 5.0],
	]
	for lt in litter:
		var ltx: float = float(lt[0])
		var lty: float = float(lt[1])
		var lts: float = float(lt[2])
		var leaf := Polygon2D.new()
		leaf.color = Color(0.42, 0.38, 0.24, 0.85)
		leaf.position = Vector2(TRUNK_X + ltx, GROUND_Y + lty)
		leaf.polygon = PackedVector2Array([
			Vector2(0, -lts), Vector2(lts, 0), Vector2(0, lts), Vector2(-lts, 0),
		])
		leaf.z_index = 6
		_landmarks.add_child(leaf)
	# 枯草三簇（三角形，纯剪影）
	var tufts := [[-72.0, 14.0], [24.0, -46.0], [70.0, 12.0]]
	for tf in tufts:
		var tfx: float = float(tf[0])
		var tfh: float = float(tf[1])
		_pl(_landmarks, [
			Vector2(TRUNK_X + tfx - 4.0, GROUND_Y + 8.0),
			Vector2(TRUNK_X + tfx + 4.0, GROUND_Y + 8.0),
			Vector2(TRUNK_X + tfx + 2.0, GROUND_Y + tfh - 10.0),
		], Color(0.24, 0.26, 0.19))

	var label := _add_label("槐树", TRUNK_X, GROUND_Y - TRUNK_H - 258.0)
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
	# 三份：刚好够两处门禁（墓碑 1 + 牌坊 2），第三次出现就没有余量
	var xs: Array = _data.get("offerings", [])
	var i := 0
	while i < xs.size():
		var offering: Offering = OFFERING_SCENE.instantiate()
		offering.position = Vector2(float(xs[i]), table_top)
		offering.picked_up.connect(_on_offering_picked)
		_landmarks.add_child(offering)
		i += 1


func _on_offering_picked(offering: Offering) -> void:
	_offerings += 1
	hud.set_offering(_offerings, _candles)
	_log_event("offering", "count=%d x=%.0f" % [_offerings, offering.position.x])


# ============================================================
# 跳跃与放灯（2026-12-07 按用户指令，D08 §2.2–§2.8）
# 平台全部单向：可以从下方穿过跳上去，横向不挡路，主线不会被堵。
# 魂不会跳：所有高处都是死路，拿完必须回来。
# ============================================================

func _build_platforms() -> void:
	_platforms = []
	for def in _data.get("platforms", []):
		var x0: float = def["x0"]
		var x1: float = def["x1"]
		var h: float = def["h"]
		var kind: String = def["kind"]
		var top_y := GROUND_Y - h
		var body := StaticBody2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(x1 - x0, 16.0)
		var shape := CollisionShape2D.new()
		shape.shape = rect
		shape.one_way_collision = true
		shape.one_way_collision_margin = 10.0
		body.add_child(shape)
		body.position = Vector2((x0 + x1) * 0.5, top_y + 8.0)
		_landmarks.add_child(body)
		_platforms.append({"x0": x0, "x1": x1, "h": h, "kind": kind, "body": body})
		_draw_platform(x0, x1, top_y, kind)


## 平台视觉：草垛（软落点）/ 石阶与矮墙 / 屋檐。全部凸多边形，z=6。
func _draw_platform(x0: float, x1: float, top_y: float, kind: String) -> void:
	var w := x1 - x0
	var cx := (x0 + x1) * 0.5
	var col_h := GROUND_Y - top_y
	match kind:
		"haystack":
			_ellipse_at(_landmarks, cx, GROUND_Y - col_h * 0.5, w * 0.5, col_h * 0.5, Color(0.44, 0.40, 0.25), 6)
			_rect(_landmarks, x0 + 4.0, top_y, w - 8.0, 6.0, Color(0.56, 0.51, 0.32), 6)
		"eave":
			_rect(_landmarks, x0, top_y, w, 14.0, Color(0.30, 0.28, 0.33), 6)
			_rect(_landmarks, x0 - 12.0, top_y - 7.0, w + 24.0, 8.0, Color(0.22, 0.21, 0.26), 6)
			_rect(_landmarks, x0 + 8.0, top_y + 14.0, 10.0, col_h - 14.0, Color(0.26, 0.20, 0.18), 6)
			_rect(_landmarks, x1 - 18.0, top_y + 14.0, 10.0, col_h - 14.0, Color(0.26, 0.20, 0.18), 6)
		_:
			_rect(_landmarks, x0, top_y, w, col_h, Color(0.33, 0.32, 0.36), 6)
			_rect(_landmarks, x0, top_y, w, 8.0, Color(0.45, 0.44, 0.48), 6)


## 补给点：灯芯（+30）与油壶（+15），都放在必须离开魂才拿得到的高处
func _build_wicks() -> void:
	_wicks = []
	for def in _data.get("wicks", []):
		var x: float = def["x"]
		var h: float = def["h"]
		var key := _wick_key(x, h)
		if _wicks_taken.has(key):
			continue
		var node := Node2D.new()
		node.position = Vector2(x, GROUND_Y - h)
		_landmarks.add_child(node)
		if String(def["kind"]) == "flask":
			_pl(node, [Vector2(-9, -20), Vector2(9, -20), Vector2(11, -6), Vector2(7, 0), Vector2(-7, 0), Vector2(-11, -6)], Color(0.48, 0.34, 0.24), 6)
			_pl(node, [Vector2(-4, -27), Vector2(4, -27), Vector2(4, -20), Vector2(-4, -20)], Color(0.36, 0.26, 0.20), 6)
		else:
			_pl(node, [Vector2(0, -30), Vector2(6, -14), Vector2(4, 0), Vector2(-4, 0), Vector2(-6, -14)], Color(0.98, 0.80, 0.42), 6)
			_pl(node, [Vector2(0, -18), Vector2(3, -8), Vector2(0, 0), Vector2(-3, -8)], Color(1.0, 0.96, 0.78), 6)
		_wicks.append({"x": x, "h": h, "oil": float(def["oil"]), "node": node, "key": key})


func _wick_key(x: float, h: float) -> String:
	return "%d_%d_%d" % [_chapter, int(x), int(h)]


func _check_wicks() -> void:
	var px := player.global_position.x
	var py := player.global_position.y
	for w in _wicks:
		if _wicks_taken.has(String(w["key"])):
			continue
		if absf(px - float(w["x"])) > GameConfig.WICK_PICKUP_R:
			continue
		if absf(py - (GROUND_Y - float(w["h"]))) > 40.0:
			continue
		_take_wick(w)
		return


func _take_wick(w: Dictionary) -> void:
	_wicks_taken[String(w["key"])] = true
	var node := w["node"] as Node2D
	if is_instance_valid(node):
		node.queue_free()
	player.lamp.add_oil(float(w["oil"]))
	hud.flash_bell_notice("灯油 +%d" % int(w["oil"]))
	_log_event("wick", "x=%.0f oil_gain=%.0f oil=%.1f" % [
		float(w["x"]), float(w["oil"]), player.lamp.oil,
	])


## 篝火：复活点 + 存档快照 + 一次性油缸
func _build_bonfires() -> void:
	_bonfires = []
	for bx in _data.get("bonfires", []):
		var x := float(bx)
		var key := _bonfire_key(x)
		var root := Node2D.new()
		root.position = Vector2(x, GROUND_Y)
		_landmarks.add_child(root)
		_pl(root, [Vector2(-28, 0), Vector2(-22, -12), Vector2(22, -12), Vector2(28, 0)], Color(0.36, 0.35, 0.38), 6)
		_pl(root, [Vector2(-15, -12), Vector2(15, -12), Vector2(10, -22), Vector2(-10, -22)], Color(0.30, 0.22, 0.16), 6)
		var flame := Polygon2D.new()
		flame.polygon = PackedVector2Array([
			Vector2(0, -60), Vector2(11, -34), Vector2(8, -14), Vector2(-8, -14), Vector2(-11, -34),
		])
		flame.color = Color(0.98, 0.72, 0.34, 0.95)
		flame.z_index = 7
		flame.visible = _bonfire_lit.has(key)
		root.add_child(flame)
		_bonfires.append({"x": x, "key": key, "root": root, "flame": flame})


func _bonfire_key(x: float) -> String:
	return "%d_%d" % [_chapter, int(x)]


func _gate_key(def: Dictionary) -> String:
	return "%d_%d" % [_chapter, int(def["x"])]


## 脚边有篝火（必须站在地面高度）
func _near_bonfire() -> Dictionary:
	if absf(player.global_position.y - GROUND_Y) > 20.0:
		return {}
	for b in _bonfires:
		if absf(player.global_position.x - float(b["x"])) <= GameConfig.BONFIRE_RANGE:
			return b
	return {}


func _light_bonfire(b: Dictionary) -> void:
	var key := String(b["key"])
	var first := not _bonfire_lit.has(key)
	_bonfire_lit[key] = true
	var flame := b["flame"] as Polygon2D
	if is_instance_valid(flame):
		flame.visible = true
	if first and not _bonfire_refilled.has(key):
		_bonfire_refilled[key] = true
		player.lamp.add_oil(GameConfig.BONFIRE_OIL_REFILL)
		hud.flash_bell_notice("篝火　灯油补满")
	else:
		hud.flash_bell_notice("篝火　已燃")
	_save_checkpoint(float(b["x"]))
	_log_event("bonfire", "x=%.0f first=%s oil=%.1f" % [float(b["x"]), str(first), player.lamp.oil])


## 民俗规则句：不再进 HUD，改成场景里的碑刻（D08 §2.9 第 19 条）
func _build_rule_tablets() -> void:
	for zone in _data.get("rules", []):
		var x := float(zone["from"]) + 40.0
		var root := Node2D.new()
		root.position = Vector2(x, GROUND_Y)
		_landmarks.add_child(root)
		_pl(root, [Vector2(-34, 0), Vector2(-30, -78), Vector2(30, -78), Vector2(34, 0)], Color(0.31, 0.30, 0.33), 6)
		_pl(root, [Vector2(-40, 0), Vector2(-40, -10), Vector2(40, -10), Vector2(40, 0)], Color(0.24, 0.23, 0.26), 6)
		var label := Label.new()
		label.text = String(zone["text"])
		label.z_as_relative = false
		label.z_index = 7
		label.size = Vector2(260, 32)
		label.position = Vector2(-130.0, -122.0)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 24)
		label.add_theme_color_override("font_color", Color(0.88, 0.84, 0.74, 0.95))
		root.add_child(label)


# --- 放灯 / 提灯 / 扶灯 ---

func _on_lamp_pressed() -> void:
	if _finished or _respawning or _switching:
		return
	var lamp := player.lamp
	if lamp.placed:
		if absf(player.global_position.x - lamp.global_position.x) > GameConfig.LAMP_PICKUP_R \
				or absf(player.global_position.y - lamp.base_y) > 40.0:
			hud.flash_bell_notice("够不着灯")
			return
		if lamp.knocked:
			# 被撞翻：站定扶起，不是瞬时
			_recover_t = GameConfig.LAMP_RECOVER_TIME
			hud.flash_bell_notice("扶灯……")
			return
		lamp.pickup()
		player.restore_lamp()
		hud.flash_bell_notice("提灯")
		_log_event("lamp_pickup", "x=%.0f oil=%.1f" % [player.global_position.x, lamp.oil])
		return

	# 放灯：必须站在地面、魂已在牵引半径内、不在暗区、不在溪里
	if not player.is_on_floor() or absf(player.global_position.y - GROUND_Y) > 20.0:
		hud.flash_bell_notice("灯只能放在地上")
		return
	if _in_dark(player.global_position):
		hud.flash_bell_notice("暗处　放不住灯")
		return
	if _in_river(player.global_position.x):
		hud.flash_bell_notice("灯不能落水")
		return
	if soul.distance_to_lamp() > soul.current_lead():
		hud.flash_bell_notice("魂不在灯边")
		return
	lamp.place_at(Vector2(player.global_position.x + player.facing_dir * 28.0, GROUND_Y - 86.0), GROUND_Y)
	hud.flash_bell_notice("放灯")
	_log_event("lamp_place", "x=%.0f oil=%.1f" % [player.global_position.x, lamp.oil])


## 扶灯：站定 LAMP_RECOVER_TIME 才扶得起来；中途走开就白按
func _update_recover(delta: float) -> void:
	if _recover_t <= 0.0:
		return
	var lamp := player.lamp
	if not lamp.placed or not lamp.knocked:
		_recover_t = 0.0
		return
	if absf(player.velocity.x) > 8.0 \
			or absf(player.global_position.x - lamp.global_position.x) > GameConfig.LAMP_PICKUP_R:
		_recover_t = 0.0
		hud.flash_bell_notice("手滑了")
		return
	_recover_t -= delta
	if _recover_t <= 0.0:
		lamp.recover()
		hud.flash_bell_notice("灯扶起来了")
		_log_event("lamp_recover", "x=%.0f" % player.global_position.x)


func _on_lamp_knocked() -> void:
	hud.flash_bell_notice("灯被撞翻了")
	_log_event("lamp_knocked", "x=%.0f" % player.lamp.global_position.x)


# --- 落地：凡跳跃落地必出声，软落点除外 ---

func _on_player_landed() -> void:
	if _finished or _respawning or _switching:
		return
	var px := player.global_position.x
	if _on_soft_spot():
		_log_event("land", "soft x=%.0f" % px)
		return
	# 只判落在地面上的那一次：平台上落地不出声（否则「险路」不成立）
	if absf(player.global_position.y - GROUND_Y) > 20.0:
		_log_event("land", "high x=%.0f y=%.0f" % [px, player.global_position.y])
		return
	if _data.get("shards") != null:
		var from_x: float = _data["shards"][0]
		var to_x: float = _data["shards"][1]
		if px >= from_x and px <= to_x:
			_trigger_shard()
	if _in_dark(player.global_position):
		_trigger_huai_taboo("land")
	_log_event("land", "x=%.0f" % px)


func _on_soft_spot() -> bool:
	var px := player.global_position.x
	var py := player.global_position.y
	for p in _platforms:
		if String(p["kind"]) != "haystack":
			continue
		if px < float(p["x0"]) - 8.0 or px > float(p["x1"]) + 8.0:
			continue
		if absf(py - (GROUND_Y - float(p["h"]))) <= 14.0:
			return true
	return false


# ============================================================
# 抓 / 推 / 拉、遗物与执念、险路（2026-12-07 第二轮，D08 切片 B / C）
# ============================================================

## 箱子：可移动的单向平台。横向不挡路（与其它平台一致），作用是垫脚上二级高度。
func _build_crates() -> void:
	_crates = []
	for def in _data.get("crates", []):
		var x := float(def["x"])
		var key := "%d_%d" % [_chapter, int(x)]
		if _crate_x.has(key):
			x = float(_crate_x[key])   # 推过的位置跨复活保留
		var w := GameConfig.CRATE_W
		var h := GameConfig.CRATE_H
		var body := StaticBody2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(w, 16.0)
		var shape := CollisionShape2D.new()
		shape.shape = rect
		shape.one_way_collision = true
		shape.one_way_collision_margin = 10.0
		body.add_child(shape)
		body.position = Vector2(x, GROUND_Y - h + 8.0)
		_landmarks.add_child(body)
		var node := Node2D.new()
		node.position = Vector2(x, GROUND_Y)
		_landmarks.add_child(node)
		_pl(node, [Vector2(-w * 0.5, 0), Vector2(-w * 0.5, -h), Vector2(w * 0.5, -h), Vector2(w * 0.5, 0)], Color(0.42, 0.31, 0.22), 6)
		_pl(node, [Vector2(-w * 0.5, -h), Vector2(w * 0.5, -h), Vector2(w * 0.5, -h + 8.0), Vector2(-w * 0.5, -h + 8.0)], Color(0.54, 0.41, 0.28), 6)
		_pl(node, [Vector2(-w * 0.5 + 8.0, -h + 8.0), Vector2(-w * 0.5 + 14.0, -h + 8.0), Vector2(-w * 0.5 + 14.0, 0), Vector2(-w * 0.5 + 8.0, 0)], Color(0.33, 0.24, 0.17), 6)
		_pl(node, [Vector2(w * 0.5 - 14.0, -h + 8.0), Vector2(w * 0.5 - 8.0, -h + 8.0), Vector2(w * 0.5 - 8.0, 0), Vector2(w * 0.5 - 14.0, 0)], Color(0.33, 0.24, 0.17), 6)
		_crates.append({"x": x, "w": w, "h": h, "body": body, "node": node, "key": key})


## 抓握：按住 K / 鼠标右键，够得到箱子就抓住；松手 / 起跳 / 离太远即放开
func _update_grab() -> void:
	var want := Input.is_action_pressed("grab")
	var px := player.global_position.x
	var on_ground := absf(player.global_position.y - GROUND_Y) <= 20.0
	if not want or not on_ground:
		if not _grabbed.is_empty():
			_grabbed = {}
			_log_event("grab_release", "x=%.0f" % px)
		player.grabbing = false
		return
	if _grabbed.is_empty():
		var best: Dictionary = {}
		var best_d := GameConfig.GRAB_R
		for c in _crates:
			var near_edge := absf(px - float(c["x"])) - float(c["w"]) * 0.5
			if near_edge <= best_d:
				best_d = near_edge
				best = c
		if best.is_empty():
			player.grabbing = false
			return
		_grabbed = best
		_log_event("grab", "crate=%.0f x=%.0f" % [float(best["x"]), px])
	else:
		var near_edge := absf(px - float(_grabbed["x"])) - float(_grabbed["w"]) * 0.5
		if near_edge > GameConfig.GRAB_R * 1.8:
			_grabbed = {}
	player.grabbing = not _grabbed.is_empty()


## 箱子跟着人走：按玩家本帧的实际位移推拉；被挡住就把人拽回去
func _physics_process(_delta: float) -> void:
	var px := player.global_position.x
	if _finished or _respawning or _switching:
		_last_px = px
		return
	if not _grabbed.is_empty():
		var dx := px - _last_px
		if absf(dx) > 0.001 and not _try_move_crate(_grabbed, dx):
			player.global_position.x -= dx
	_last_px = player.global_position.x


func _try_move_crate(crate: Dictionary, dx: float) -> bool:
	var w := float(crate["w"])
	var nx := float(crate["x"]) + dx
	var length := float(_data["length"])
	if nx - w * 0.5 < 20.0 or nx + w * 0.5 > length - 20.0:
		return false
	# 未开的门禁墙与断桥墙挡箱子
	for gate in _gates:
		if bool(gate["opened"]):
			continue
		var gx := float((gate["def"] as Dictionary)["x"]) + 60.0
		if nx + w * 0.5 > gx - 12.0 and nx - w * 0.5 < gx + 12.0:
			return false
	if _bridge_wall != null and is_instance_valid(_bridge_wall):
		var bx := _bridge_wall.global_position.x
		if nx + w * 0.5 > bx - 12.0 and nx - w * 0.5 < bx + 12.0:
			return false
	for other in _crates:
		if other == crate:
			continue
		if absf(nx - float(other["x"])) < (w + float(other["w"])) * 0.5:
			return false
	crate["x"] = nx
	_crate_x[String(crate["key"])] = nx
	var body := crate["body"] as StaticBody2D
	var node := crate["node"] as Node2D
	if is_instance_valid(body):
		body.position.x = nx
	if is_instance_valid(node):
		node.position.x = nx
	return true


## 遗物：都放在必须离开魂才拿得到的地方；拿到后必须带回魂身边才生效
func _build_relics() -> void:
	_relics = []
	for def in _data.get("relics", []):
		var x: float = def["x"]
		var h: float = def["h"]
		var key := _relic_key(x, h)
		if _relics_taken.has(key):
			continue
		var node := Node2D.new()
		node.position = Vector2(x, GROUND_Y - h)
		_landmarks.add_child(node)
		# 一只小布包：颜色与灯芯/油壶区分（冷白），暗处也读得出来
		_pl(node, [Vector2(-10, -18), Vector2(10, -18), Vector2(13, -6), Vector2(8, 0), Vector2(-8, 0), Vector2(-13, -6)], Color(0.86, 0.88, 0.92), 6)
		_pl(node, [Vector2(-4, -24), Vector2(4, -24), Vector2(6, -18), Vector2(-6, -18)], Color(0.70, 0.72, 0.78), 6)
		_relics.append({"x": x, "h": h, "name": String(def["name"]), "node": node, "key": key})


func _relic_key(x: float, h: float) -> String:
	return "%d_%d_%d" % [_chapter, int(x), int(h)]


func _check_relics() -> void:
	var px := player.global_position.x
	var py := player.global_position.y
	for r in _relics:
		if _relics_taken.has(String(r["key"])):
			continue
		if absf(px - float(r["x"])) > GameConfig.RELIC_PICKUP_R:
			continue
		if absf(py - (GROUND_Y - float(r["h"]))) > 40.0:
			continue
		_take_relic(r)
		return


func _take_relic(r: Dictionary) -> void:
	var key := String(r["key"])
	_relics_taken[key] = true
	_relics_carried.append(key)
	var node := r["node"] as Node2D
	if is_instance_valid(node):
		node.queue_free()
	hud.flash_bell_notice("拾得　%s" % String(r["name"]))
	_log_event("relic_pickup", "%s x=%.0f" % [String(r["name"]), float(r["x"])])


## 交付：走到魂身边才生效——「带它去看」而不是「自己去看」
func _check_delivery() -> void:
	if _relics_carried.is_empty():
		return
	if soul.held or soul.captured:
		return
	if absf(player.global_position.x - soul.global_position.x) > GameConfig.RELIC_GIVE_R:
		return
	var n := _relics_carried.size()
	for key in _relics_carried:
		_relics_given[key] = true
	_relics_carried.clear()
	soul.lead_bonus += GameConfig.RELIC_LEAD_BONUS * float(n)
	_lighten_soul()
	hud.flash_bell_notice("魂认下了")
	_log_event("relic_give", "n=%d lead_bonus=%.0f" % [n, soul.lead_bonus])


## 执念点：把魂带进圈里待够时间，它「看够了」——牵引 +40，且本章门禁不再收供品
func _build_obsession() -> void:
	_obsession = {}
	var def: Dictionary = _data.get("obsession", {})
	if def.is_empty():
		return
	var x := float(def["x"])
	var key := "%d_%d" % [_chapter, int(x)]
	_obsession = {"x": x, "name": String(def.get("name", "")), "t": 0.0, "key": key,
		"done": _obsessions_done.has(key)}


func _update_obsession(delta: float) -> void:
	if _obsession.is_empty() or bool(_obsession["done"]):
		return
	if soul.held or soul.captured or soul.state != Soul.State.FOLLOW:
		_obsession["t"] = 0.0
		return
	var ox := float(_obsession["x"])
	if absf(soul.global_position.x - ox) > GameConfig.OBSESSION_RADIUS \
			or absf(player.global_position.x - ox) > GameConfig.OBSESSION_RADIUS:
		_obsession["t"] = 0.0
		return
	var t := float(_obsession["t"]) + delta
	_obsession["t"] = t
	if t < GameConfig.OBSESSION_TIME:
		return
	var key := String(_obsession["key"])
	_obsession["done"] = true
	_obsessions_done[key] = true
	_gate_free[_chapter] = true
	soul.lead_bonus += GameConfig.OBSESSION_LEAD_BONUS
	_lighten_soul()
	hud.flash_bell_notice("魂看够了")
	_log_event("obsession", "%s x=%.0f gate_free=true" % [String(_obsession["name"]), float(_obsession["x"])])


func _lighten_soul() -> void:
	if _lightened:
		return
	_lightened = true
	player.lamp.rate_scale = GameConfig.LIGHTEN_OIL_SCALE


## 隐藏结局：四件遗物全部交付 + 两个执念全部满足
func _hidden_ending_ready() -> bool:
	return _relics_given.size() >= 4 and _obsessions_done.size() >= 2


# --- 篝火快照与复活 ---


func _save_checkpoint(x: float) -> void:
	_checkpoint = {
		"chapter": _chapter,
		"x": x,
		"oil": player.lamp.oil,
		"offerings": _offerings,
		"candles": _candles,
		"resentment": _resentment,
		"bell_mute_seen": _bell_mute_seen,
	}
	_log_event("checkpoint", "x=%.0f oil=%.1f" % [x, player.lamp.oil])


func _respawn() -> void:
	if _respawning or _finished:
		return
	_respawning = true
	hud.set_warning(false, false)
	hud.set_interact_hint(false)
	_log_event("respawn", "x=%.0f" % player.global_position.x)

	var layer := CanvasLayer.new()
	layer.layer = 100
	var fade := ColorRect.new()
	fade.color = Color(0, 0, 0, 1)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(fade)
	add_child(layer)
	fade.modulate.a = 0.0

	var tw := create_tween()
	tw.tween_property(fade, "modulate:a", 1.0, GameConfig.RESPAWN_FADE * 0.5)
	await tw.finished

	_restore_checkpoint()

	var tw2 := create_tween()
	tw2.tween_property(fade, "modulate:a", 0.0, GameConfig.RESPAWN_FADE * 0.5)
	await tw2.finished
	layer.queue_free()
	_respawning = false


## 复活：整章重建（避免残留状态），再把快照里的数值与「已开过的门 / 已拿的补给 / 已点的篝火」套回去
func _restore_checkpoint() -> void:
	var cp := _checkpoint
	var chapter := int(cp.get("chapter", 0))
	var x := float(cp.get("x", 300.0))
	_load_chapter(chapter)
	player.global_position = Vector2(x, GROUND_Y)
	player.velocity = Vector2.ZERO
	soul.global_position = Vector2(x - GameConfig.FOLLOW_STOP, GROUND_Y)
	soul.revive()
	player.lamp.set_oil(float(cp.get("oil", GameConfig.OIL_INIT)))
	_offerings = int(cp.get("offerings", 0))
	_candles = int(cp.get("candles", 0))
	hud.set_offering(_offerings, _candles)
	_resentment = float(cp.get("resentment", 0.0))
	hud.set_resentment(_resentment, GameConfig.RESENTMENT_THRESHOLD)
	_bell_mute_seen = bool(cp.get("bell_mute_seen", false))
	_bell_mute_timer = 0.0
	_log_event("respawn_done", "x=%.0f oil=%.1f" % [x, player.lamp.oil])


## 章内重建后，把已交过供品的门重新打开（否则复活后要再交一次）
func _restore_opened_gates() -> void:
	for gate in _gates:
		var def: Dictionary = gate["def"]
		if not _gates_opened.has(_gate_key(def)):
			continue
		gate["opened"] = true
		var wall: StaticBody2D = gate["wall"]
		if is_instance_valid(wall):
			wall.queue_free()
		gate["wall"] = null


# --- 埋点（FR-10）：0.5s 采样 + 事件行，结算时落盘 ---

func _sample() -> void:
	_log.append('{"t":%.2f,"oil":%.1f,"d":%.1f,"lead":%.1f,"state":%d}' % [
		_elapsed,
		player.lamp.oil,
		soul.distance_to_lamp(),
		soul.current_lead(),
		int(soul.state),
	])


func _log_event(kind: String, detail: String) -> void:
	_log.append('{"t":%.2f,"event":"%s","detail":"%s"}' % [
		_elapsed, kind, detail,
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
