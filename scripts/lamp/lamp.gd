extends Node2D
class_name Lamp
## 灯（D02 M2 / M5）：灯油 → 灯焰四档 → 照明半径。
##
## 只回答"看得见什么"，不参与掉队判定——掉队只看 Soul 与灯的距离。
## 灰盒阶段用两件内建节点表现：PointLight2D（实际照亮范围）+ Polygon2D（前向光锥）。

signal oil_changed(oil: float, step: int)
signal oil_depleted

const CONE_HALF_DEG := 32.0  ## 光锥半角，仅表现层，不影响判定

## 灯焰两套配色：暖黄（常态）/ 青（槐下摇铃后的禁忌表现）
const FLAME_WARM_LIGHT := Color(1, 0.88, 0.62, 1)
const FLAME_WARM_CONE := Color(1, 0.85, 0.42, 0.2)
const FLAME_BLUE_LIGHT := Color(0.45, 0.92, 0.86, 1)
const FLAME_BLUE_CONE := Color(0.36, 0.86, 0.80, 0.2)

## 灯体配色（2026-11-19）：纸罩窗芯与火苗随暖/青两态切换，纯表现
const FLAME_WARM_SHADE := Color(0.96, 0.62, 0.32, 1)
const FLAME_BLUE_SHADE := Color(0.38, 0.80, 0.78, 1)
const FLAME_WARM_TIP := Color(1, 0.95, 0.70, 1)
const FLAME_BLUE_TIP := Color(0.55, 0.98, 0.92, 1)
const FLAME_WARM_CORE := Color(1, 1, 0.92, 1)
const FLAME_BLUE_CORE := Color(0.82, 1, 0.98, 1)
## 四档火苗尺寸：油量越少火苗越小（step 0..3 → 0.55..1.0）
const FLAME_SCALES := [0.55, 0.72, 0.87, 1.0]

var oil := 0.0
var in_dark := false  ## 暗区内灯油流逝加快，由 Level 每帧写入（P17）
var flame_blue := false  ## 灯焰是否转青

@onready var _light: PointLight2D = $Light
@onready var _cone: Polygon2D = $Cone
@onready var _shade_core: Polygon2D = $Body/ShadeCore
@onready var _flame: Polygon2D = $Body/Flame
@onready var _flame_core: Polygon2D = $Body/FlameCore


func _ready() -> void:
	oil = GameConfig.OIL_INIT
	_light.texture = _make_radial_texture()
	_refresh()
	oil_changed.emit(oil, GameConfig.flame_step(oil))


func _process(delta: float) -> void:
	if oil <= 0.0:
		return
	var rate := GameConfig.DARK_OIL_RATE if in_dark else GameConfig.OIL_RATE
	_set_oil(oil - rate * delta)


## 扣油；油不足返回 false 且不改变任何状态（FR-06 的"不可触发"）
func consume(amount: float) -> bool:
	if oil < amount:
		return false
	_set_oil(oil - amount)
	return true


## 补油（祠堂上供红烛）：由 _set_oil 统一 clamp 到 OIL_INIT，不会溢出
func add_oil(amount: float) -> void:
	if amount <= 0.0:
		return
	_set_oil(oil + amount)


## 强制扣油（魂魄从屋里出来的代价）：油不足也照扣，扣到 0 为止
func drain(amount: float) -> void:
	if amount <= 0.0:
		return
	_set_oil(oil - amount)


## 光锥朝向（1 = 右，-1 = 左）；只翻转锥体，不移动灯位
func set_facing(dir: float) -> void:
	_cone.scale.x = -1.0 if dir < 0.0 else 1.0


## 灯焰转青（槐下摇铃的禁忌表现）：只换光色，不改半径、不影响任何判定
func set_flame_blue(blue: bool) -> void:
	if blue == flame_blue:
		return
	flame_blue = blue
	_light.color = FLAME_BLUE_LIGHT if blue else FLAME_WARM_LIGHT
	_cone.color = FLAME_BLUE_CONE if blue else FLAME_WARM_CONE
	_shade_core.color = FLAME_BLUE_SHADE if blue else FLAME_WARM_SHADE
	_flame.color = FLAME_BLUE_TIP if blue else FLAME_WARM_TIP
	_flame_core.color = FLAME_BLUE_CORE if blue else FLAME_WARM_CORE


func _set_oil(value: float) -> void:
	var prev := oil
	oil = clampf(value, 0.0, GameConfig.OIL_INIT)
	_refresh()
	oil_changed.emit(oil, GameConfig.flame_step(oil))
	if prev > 0.0 and oil <= 0.0:
		oil_depleted.emit()


func _refresh() -> void:
	var r := GameConfig.light_radius(oil)
	var step := GameConfig.flame_step(oil)
	# 可见火苗随油量四档缩放（纯表现；半径/档位判定仍由 GameConfig 唯一决定）
	var fs := float(FLAME_SCALES[clampi(step, 0, 3)])
	_flame.scale = Vector2(fs, fs)
	_flame_core.scale = Vector2(fs, fs)
	_light.texture_scale = r / 128.0
	_light.energy = 0.85 + 0.22 * float(step)
	var half := deg_to_rad(CONE_HALF_DEG)
	_cone.polygon = PackedVector2Array([
		Vector2.ZERO,
		Vector2(r * cos(-half), r * sin(-half)),
		Vector2(r * cos(half), r * sin(half)),
	])
	_light.visible = oil > 0.0
	_cone.visible = oil > 0.0


## 用内建 GradientTexture2D 生成径向光斑，不依赖任何外部贴图
func _make_radial_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	gradient.colors = PackedColorArray([
		Color(1, 1, 1, 1.0),
		Color(1, 1, 1, 0.45),
		Color(1, 1, 1, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.width = 256
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex
