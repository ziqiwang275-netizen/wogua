extends CanvasLayer
class_name HUD
## HUD（I7 / D02 §2.6）：灯油、倒计时、掉队警告。只订阅信号，不改任何状态。
## 数值 HUD 是原型脚手架（D02 C14）：正式版应改为只看灯焰与天色。

var _warn_active := false
var _warn_urgent := false
var _pulse := 0.0

@onready var _oil_bar: ProgressBar = $OilBar
@onready var _oil_text: Label = $OilText
@onready var _offering_text: Label = $OfferingText
@onready var _timer: Label = $Timer
@onready var _warn: Label = $Warn
@onready var _bell_hint: Label = $BellHint
@onready var _resentment_text: Label = $ResentmentText
@onready var _interact_hint: Label = $InteractHint
@onready var _rule_hint: Label = $RuleHint
@onready var _edges: Array = [$EdgeTop, $EdgeBottom, $EdgeLeft, $EdgeRight]


func _ready() -> void:
	set_oil(GameConfig.OIL_INIT, GameConfig.flame_step(GameConfig.OIL_INIT))
	set_time(GameConfig.T_LIMIT)
	set_offering(0)
	set_resentment(0.0, GameConfig.RESENTMENT_THRESHOLD)
	set_warning(false, false)
	_bell_hint.visible = false


func set_oil(oil: float, step: int) -> void:
	_oil_bar.max_value = GameConfig.OIL_INIT
	_oil_bar.value = oil
	_oil_text.text = "灯油 %d / %d　·　灯焰 %d 档" % [
		int(round(oil)), int(GameConfig.OIL_INIT), step + 1,
	]


func set_time(left: float) -> void:
	var total := int(ceilf(maxf(left, 0.0)))
	_timer.text = "%02d:%02d" % [total / 60, total % 60]


## 供品计数：红烛隶属供品（用户指令），两类分开显示，便于判断门禁够不够与祠堂能补多少
func set_offering(offerings: int, candles: int = 0) -> void:
	_offering_text.text = "素供 × %d　红烛 × %d" % [offerings, candles]


## 交互提示（同意提交供品）：只表达「能按什么」，不解释后果
func set_interact_hint(show_hint: bool, text: String = "") -> void:
	if not text.is_empty():
		_interact_hint.text = text
	_interact_hint.visible = show_hint


## 怨念：风险值不是资源，平时不显示，第一次累加后才出现
func set_resentment(value: float, threshold: float) -> void:
	_resentment_text.text = "怨念 %d / %d" % [int(round(value)), int(threshold)]
	_resentment_text.visible = value > 0.0


## 民俗规则提示位：地标前给「忌/宜」，是规则不是按键，所以不含操作动词
func set_rule_hint(show_hint: bool, text: String = "") -> void:
	if not text.is_empty():
		_rule_hint.text = text
	_rule_hint.visible = show_hint


func set_warning(active: bool, urgent: bool) -> void:
	_warn_active = active
	_warn_urgent = urgent
	_warn.visible = active
	_warn.text = "魂 将 散" if urgent else "魂魄掉队"
	if not active:
		_set_edge_alpha(0.0)


## 灯焰文字随灯焰转青（槐下摇铃后），暗区里光本身看不见，文字是唯一提示
func set_flame_blue(blue: bool) -> void:
	_oil_text.add_theme_color_override("font_color",
		Color(0.55, 0.92, 0.88, 1) if blue else Color(0.93, 0.88, 0.76, 1))


## 铃的短提示（已哑 / 闷响）复用同一处文字位：只表达状态，不解释原因
func flash_bell_notice(text: String) -> void:
	_bell_hint.text = text
	_bell_hint.visible = true
	_bell_hint.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_property(_bell_hint, "modulate:a", 0.0, 0.9).set_delay(0.9)
	tween.tween_callback(_hide_bell_hint)


## 灯油不足时摇铃：只表达"不可用"，不解释用途（C12 裁决）
func flash_bell_empty() -> void:
	flash_bell_notice("铃已哑")


func _hide_bell_hint() -> void:
	_bell_hint.visible = false


func _process(delta: float) -> void:
	if not _warn_active:
		return
	_pulse += delta * (12.0 if _warn_urgent else 6.0)
	var wave := absf(sin(_pulse))
	_set_edge_alpha(wave * (0.55 if _warn_urgent else 0.25))
	_warn.modulate.a = 0.45 + 0.55 * wave


func _set_edge_alpha(a: float) -> void:
	for edge in _edges:
		var rect := edge as ColorRect
		var c := rect.color
		c.a = a
		rect.color = c
