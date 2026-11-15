extends Node
## 《窝瓜》阶段 1 · 参数唯一来源（规格 §6，P01–P10）
##
## 约定：
##   1. 逻辑层禁止出现魔数，一律读取本单例（`GameConfig.R_LEAD_MAX`）。
##   2. 全部为占位值，仅用于跑通 L1–L5 闭环；平衡取值待试玩迭代后回填。
##   3. 本文件是"给参数留位置，不是配数值"——改值只改这里，不动逻辑。

# --- 牵引与照明（M2 / M3 拆分：照明只管看不见，牵引只管掉队） ---
var R_LEAD_MAX := 220.0   # P01 牵引范围上限（px）
var R_LIGHT_MAX := 260.0  # P02 照明范围上限（px），不参与生死判定

# --- 魂魄 ---
var V_SOUL := 90.0        # P03 魂魄移动速度（px/s；原案"85%"缺基准，待定）
var T_LOST := 1.2         # P04 掉队容忍时长（s），计满即离散
var D_RECALL := 48.0      # P05 摇铃落点距离（px，落在灯身后）

# --- 灯油与时间 ---
var OIL_INIT := 100.0     # P06 初始灯油
var OIL_BELL := 8.0       # P07 每次摇铃扣油（原案唯一确定值：8）
var T_LIMIT := 90.0       # P08 单局时间上限（s），全篇唯一时间口径
var OIL_RATE := 1.0       # P09 每秒灯油消耗（占位：与 T_LIMIT 同步归零）
var FLAME_STEPS := PackedFloat32Array([0.75, 0.5, 0.25])  # P10 灯焰四档阈值（油量比例）

# --- 规格 §6 未覆盖，暂用临时命名，编号待回填 ---
var V_WALK := 110.0       ## 玩家正常步速（px/s）
var V_FAST := 200.0       ## 玩家快走（需 > V_SOUL 才能触发掉队）
var RESTART_DELAY := 1.5  ## 结算后可重开的延迟（s）


## 当前灯油对应的牵引半径——M5：R_lead = R_LEAD_MAX × (oil / OIL_INIT)
func lead_radius(oil: float) -> float:
	return R_LEAD_MAX * clampf(oil / OIL_INIT, 0.0, 1.0)


## 当前灯油对应的灯焰档位（0 最暗，3 最亮），供 HUD 与灯光半径使用
func flame_step(oil: float) -> int:
	var ratio := clampf(oil / OIL_INIT, 0.0, 1.0)
	var step := 3
	for threshold in FLAME_STEPS:
		if ratio < threshold:
			step -= 1
	return step
