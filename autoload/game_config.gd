extends Node
## 《窝瓜》MVP v0.0.1 · 参数唯一来源
##
## 依据：docs/design/MVP-v0.0.1-设定基线.md §2.5（P01–P14）
## 约定：
##   1. 逻辑层禁止出现魔数，一律读取本单例（`GameConfig.R_LEAD_MAX`）。
##   2. 占位值仅用于跑通 L1–L5；平衡取值待试玩后回填，改值只改这里。
##   3. 参数之间的硬约束见文件末尾"自检"，改动后必须重算。

# --- 牵引（唯一存活判定量，M3） ---
var R_LEAD_MAX := 220.0        # P01 牵引范围上限（px）
# P14 暗区内牵引压缩：不再是常数，改由油位插值（2026-11-18）
# 油满 → 0.78（光压得住暗，但不至于让暗区失去意义）；油空 → 0.50（暗处容错腰斩）
# 于是「摇铃」的隐性成本从「少 8 点油」变成「后面每个暗区都更难」
var DARK_LEAD_MIN := 0.50
var DARK_LEAD_MAX := 0.78
var DARK_SOUL_SPEED := 80.0    # P16 暗区内魂魄基础速度（< V_WALK 110，正常行走即拉开距离）

# --- 照明（只决定可见范围，不参与判定，M2） ---
# 索引 = flame_step(oil)：0 最暗 → 3 最亮。数组必须升序，否则油量下降时光圈反而变大。
var R_LIGHT_STEPS := PackedFloat32Array([140.0, 180.0, 220.0, 260.0])  # P13 四档半径（暗 → 亮）
var FLAME_STEPS := PackedFloat32Array([0.75, 0.5, 0.25])               # P10 四档阈值（油量比例）

# --- 魂魄与玩家速度 ---
var V_FAST := 200.0            # P12 玩家冲刺速度（px/s）
var V_WALK := 110.0            # P11 玩家常速（px/s）
# P18 玩家慢走（按住 slow_walk）。2026-11-18 由 80 下调到 70。
# 80（= 魂速）时慢走既省油又免罪，是暗区的严格最优解，摇铃没人用；
# 70 让慢走多花 ~2 s + ~2 油，摇铃（8 油 + 20 怨念）这才成为真正的另一条路。
var V_SLOW := 70.0
var V_SOUL := 0.85 * V_FAST    # P03 魂魄速度 = 冲刺速 85% = 170（C03）
var T_WARN := 1.5              # P04a 掉队警告起点（s），仅为表现，不参与判定
var T_LOST := 3.0              # P04b 掉队容忍时长（s），计满即离散
var D_RECALL := 48.0           # P05 摇铃落点（灯身后 px）
var FOLLOW_STOP := 24.0        # P15 魂魄跟随的停靠距离（px）：贴近到此距离即不再前压，避免与玩家重叠

# --- 灯油与时间 ---
var OIL_INIT := 120.0          # P06 初始灯油
var OIL_BELL := 8.0            # P07 每次摇铃扣油（固定值）
## 倒计时已于 2026-12-07 按用户指令删除：灯油是唯一时钟，油耗尽 = 天亮 = 整局失败。
## 旧的 T_LIMIT=72 已移除；任何「已用时间」一律由 Level 自己累加（_elapsed）。
var OIL_RATE := 1.0            # P09 每秒灯油消耗（暗区外）
var DARK_OIL_RATE := 3.9       # P17 暗区内每秒灯油消耗（"磨蹭"的代价）
var FINISH_DELAY := 0.6        # 失败后停画面观察的时长（s），再弹结算面板

# P17 推导（让「摇铃」与「慢牵引」代价相等）：
#   慢牵引 = 玩家降到魂速 80 陪走，穿越 600 px 用 7.51 s、0 次摇铃
#   摇铃   = 玩家 110 走，穿 5.46 s、区内摇 1 次（8 油）
#   令 t1 × R + 8 = t2 × R → R = 8 / (7.51 − 5.46) = 3.90 /s
#   该值下两条路在暗区各耗 29.3 油；全程总耗约 96.6 / 120，仍有余量

# --- 供品经济（按用户指令追加，D01 O3 范围外） ---
var OFFERING_GATE := 1         # 石敢当放行所需素供份数（A01：点心 1 份可过所有上供处）
var CANDLE_OIL := 20.0         # 每支红烛在祠堂上供补的灯油（补油上限仍为 OIL_INIT）

# --- 亮灯的屋子（按用户指令追加） ---
var HOUSE_CAPTURE_OIL := 30.0  # 魂魄从屋内出来时强制扣除的灯油（不足则扣到 0）

# --- 槐树禁忌（按用户指令追加）：槐下摇铃 → 铃声闷响、灯焰转青、怨念增加、魂幡显现 ---
var RESENTMENT_BELL := 20.0    # 每次槐下摇铃增加的怨念：3 次即满 60
                               # 2026-11-17 由 15 上调：15 时 3 次只有 45，必须再挨 2 次抓才触发，
                               # 等于"主动违规"不如"技术差"划算；20 让三次槐下摇铃恰好触发
var BLUE_FLAME_TIME := 12.0    # 灯焰转青的持续时长（s）

# --- 铃的两种用法（2026-11-17 按用户指令新增，借鉴 Ico 的「按住 R1 牵手」） ---
# 短按 = 急召（瞬移归位，扣 OIL_BELL）；按住 = 收铃（绳子收紧，把魂拽向灯，持续耗油）
var BELL_HOLD_TIME := 0.25    # 按住多久算「收铃」（短于此算摇铃）
var BELL_PULL_SPEED := 260.0  # 收铃时魂靠拢的速度（> V_SOUL 170，才是"拽"不是"跟"）
var BELL_HOLD_OIL := 4.0      # 收铃时的持续耗油（点/s），约为暗区流逝的 1.03 倍
# 收铃在暗处同样犯忌，但节流成「每 8 点油一次声」——与短按摇铃（8 油/次）等价：
#   OIL_BELL / BELL_HOLD_OIL = 8 / 4 = 2.0 s。避免断续按住把怨念瞬间刷满。
var RESENTMENT_HOLD_COOLDOWN := 2.0

# --- 怨念与铃哑（2026-11-17 纳入本版；2026-11-21 按用户指令「删除来时路」改惩罚） ---
# 怨念是风险值不是资源：四条来源都在"做错事"，满了就让铃暂时哑掉。
var RESENTMENT_THRESHOLD := 60.0  # 怨念满此值 → 铃哑（与原案「怨念 > 60」一致）
var RESENTMENT_GHOST := 10.0      # 被拦路鬼抓住魂一次
var RESENTMENT_PAPER := 10.0      # 被纸人抱住魂一次
var BELL_MUTE_TIME := 8.0         # 铃哑持续（s）：短按与收铃都失效，且不扣油

# --- 暗区碎瓦（2026-11-17 按用户指令新增）：重步踩响 → 出声 → 怨念 ---
var RESENTMENT_SHARD := 20.0      # 踩响一次碎瓦的怨念（与一次槐下摇铃同价）

# --- 村口小溪与河童（2026-11-21 按用户指令新增，D02 §9.49） ---
# 浅溪不挡路：涉水强制 V_SLOW（70），鬼在水中追击打折（150 × 0.4 = 60 < 70），
# 于是「过溪」本身是一段距离窗口；代价由河童承担——只有在溪里摇铃才会招它。
var WATER_GHOST_SCALE := 0.4      # 鬼在水中追击速度倍率（0.4 → 60 px/s）
var KAPPA_EMERGE_TIME := 0.45     # 冒头时长（s）：必须够长，晚于同一次摇铃的归位
var KAPPA_HOLD_TIME := 2.0        # 抱住魂的时长（s），期间掉队计时照走
var KAPPA_SINK_TIME := 0.6        # 沉回水里的时长（s，纯表现）
var KAPPA_COOLDOWN := 3.0         # 两次现身之间的冷却（s）
var RESENTMENT_KAPPA := 10.0      # 被河童抱住一次

# --- 遣魂（2026-11-18 按用户指令新增）：断桥对岸的机括只有魂够得着 ---
# 全程魂离灯，掉队计时照走（T_LOST = 3.0），所以这是一次「拿 3 秒容错换一座桥」的赌注。
var SOUL_SEND_SPEED := 250.0      # P30 被遣的魂飘向机括的速度（> V_SOUL 170：读作「它急着过去」）
var SOUL_SEND_DWELL := 0.25       # P31 魂在机括前停留多久才算「认下门环」（s）。
# 取值理由：飞行 1.0 s + 停留 0.5 s = 1.5 s 离灯，正好烧掉 T_LOST(3.0) 的一半容错。
# 不能更长：桥前的停立会让拦路鬼/纸人追上来，实测 1.0 s 时老手局多花 4.75 s、20 油（雪崩）
var BRIDGE_FALL_TIME := 0.35      # P32 桥板落下的时长（s，纯表现，判定在落完那刻）

# --- 跳跃（2026-12-07 按用户指令新增，D08 §2.4）---
# 沉重型：低跳、重落地、落地必出声。跳跃期间灯离地 → 牵引失效 → 魂冻结，
# 所以跳跃天然是「离开魂」的动作，不能用来赶路。
var GRAVITY := 2400.0            # 重力（px/s²）
var JUMP_V := -820.0              # 起跳初速：最高 140 px，一级平台 120 留 20 px 余量
var JUMP_CUT := 0.45              # 松手时上升速度乘此系数 → 可变跳高
var COYOTE := 0.10                # 土狼时间（s）：离开地面后仍可起跳
var JUMP_BUFFER := 0.12           # 跳跃缓冲（s）：落地前提前按跳也算
var LAND_STUN_WALK := 0.10        # 走速落地硬直（s）
var LAND_STUN_SPRINT := 0.14      # 冲刺落地硬直（s）
var AIR_SPEED_SCALE := 0.9        # 空中水平速度系数：空中不能加速到冲刺

# --- 灯可离手（2026-12-07 按用户指令新增，D08 §2.2 / §2.3）---
# 牵引目标从「人」改为「灯」。放灯零额外代价：灯油照常随时间流逝。
var LEAD_GROUND_TOL := 60.0       # 灯的落脚高度与魂所在地面相差超过此值 → 牵引失效
var LAMP_PICKUP_R := 70.0         # 提灯距离（px）
var LAMP_RECOVER_TIME := 0.5      # 扶起被撞翻的灯所需时间（s）
var LAMP_KNOCK_R := 50.0          # 鬼贴到灯这么近就把灯撞翻（px）
var LIGHT_Y_TOL := 240.0         # 灯与目标的高度差超过此值即照不到（一级平台 206 仍照得到，二级 326 照不到）

# --- 平台三级高度（2026-12-07，D08 §2.5）---
var STEP_H1 := 120.0              # 一级：单跳可达
var STEP_H2 := 240.0              # 二级：需一级平台垫脚
var STEP_H3 := 360.0              # 三级：屋檐 / 牌坊横梁

# --- 抓 / 推 / 拉（2026-12-07 第二轮，D08 切片 B）---
var PUSH_SPEED := 70.0           # 抓着箱子时的移动速度（= 慢走档）
var GRAB_R := 44.0               # 手够得到箱子的水平距离（px，从玩家中心到箱子近边）
var CRATE_W := 60.0              # 箱子宽
var CRATE_H := 110.0             # 箱子高：垫一级（120）差一点，必须再垫平台才能上二级

# --- 遗物与执念（2026-12-07 第二轮，D08 §2.8 收益侧）---
var RELIC_PICKUP_R := 56.0       # 拾取遗物的距离（px）
var RELIC_GIVE_R := 60.0         # 把遗物交到魂身边的距离（px）
var RELIC_LEAD_BONUS := 20.0     # 每件遗物交付后牵引半径 +20
var OBSESSION_RADIUS := 80.0     # 执念点的圈半径（px）：走穿只要 1.5 s，必须停下等魂才凑得满 2 s
var OBSESSION_TIME := 3.0        # 魂要在圈里待多久才算「看够了」（s）：慢走穿圈只要 2.3 s，必须真的停下
var OBSESSION_LEAD_BONUS := 40.0 # 执念满足后牵引半径 +40
var LIGHTEN_OIL_SCALE := 0.85    # 任一交付后灯油耗速 ×0.85（魂变轻）

# --- 篝火与补给（2026-12-07，D08 §2.6 / §2.8）---
var BONFIRE_OIL_REFILL := 120.0   # 篝火油缸补满量（每座一次性）
var BONFIRE_RANGE := 80.0         # 点亮 / 补油的距离（px）
var RESPAWN_FADE := 1.2           # 复活黑场时长（s）
var LAMP_WICK_OIL := 30.0         # 屋檐灯芯补油
var OIL_FLASK_OIL := 15.0         # 井底油壶补油
var WICK_PICKUP_R := 60.0         # 拾取灯芯 / 油壶的距离（px）


## 暗区内的牵引压缩比例：随油位插值（P14）
func dark_lead_scale(oil: float) -> float:
	return lerpf(DARK_LEAD_MIN, DARK_LEAD_MAX, clampf(oil / OIL_INIT, 0.0, 1.0))


## 当前灯油对应的牵引半径：R_lead = R_LEAD_MAX × (oil / OIL_INIT)（M5）
func lead_radius(oil: float) -> float:
	return R_LEAD_MAX * clampf(oil / OIL_INIT, 0.0, 1.0)


## 当前灯油对应的灯焰档位：0 最暗，3 最亮（P10）
func flame_step(oil: float) -> int:
	var ratio := clampf(oil / OIL_INIT, 0.0, 1.0)
	var step := 3
	for threshold in FLAME_STEPS:
		if ratio < threshold:
			step -= 1
	return step


## 当前灯油对应的照明半径（px），只喂给灯光遮罩，不参与判定（M2）
func light_radius(oil: float) -> float:
	return R_LIGHT_STEPS[flame_step(oil)]


## 一局可安全摇铃的次数（向下取整）；再多一次即灯油归零 → 离散
## 倒计时删除后不再有「时间预留」，这里按「满油全用来摇铃」计，只作参考。
func bell_budget() -> int:
	return int(floor(OIL_INIT / OIL_BELL))


# --- 自检（改值后必须同时成立） ---
# 1. V_SOUL > V_WALK → 正常走不掉队        170 > 110  ✓
# 2. V_SOUL < V_FAST → 冲刺必然拉开距离    170 < 200  ✓
# 3. V_SLOW < DARK_SOUL_SPEED → 暗区内慢走时距离会缓慢缩小  70 < 80  ✓
# 4. V_SLOW < V_WALK → 慢走是降速档  70 < 110  ✓
# 5. JUMP_V² / (2·GRAVITY) = 140 → 一级平台 120 留 20 px 余量；二级 240 不可达（必须垫脚）  ✓
# 6. LEAD_GROUND_TOL(60) < STEP_H1(120) → 站上一级平台即牵引失效  ✓
