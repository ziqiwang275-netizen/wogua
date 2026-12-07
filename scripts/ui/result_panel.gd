extends CanvasLayer
class_name ResultPanel
## 结算面板（FR-09）：2026-12-07 起只剩两种出口 —— 天亮（灯油耗尽）与抵达。
## 魂散不再进结算：改为回最近一座已点亮的篝火（D08 §2.7）。

@onready var _root: Control = $Root
@onready var _title: Label = $Root/Title
@onready var _reason: Label = $Root/Reason
@onready var _hint: Label = $Root/Hint


func _ready() -> void:
	_root.visible = false


func show_result(result: String, reason: String) -> void:
	match result:
		"WIN":
			_title.text = "已 抵 土 地 庙"
			_title.modulate = Color(0.96, 0.88, 0.66, 1)
			_reason.text = "魂归其所"
		"WIN_HIDDEN":
			_title.text = "它 回 头 看 了 你 一 眼"
			_title.modulate = Color(0.86, 0.94, 1.0, 1)
			_reason.text = "四件遗物都认了，两处执念都看够了"
		_:
			_title.text = "天 已 亮"
			_title.modulate = Color(0.74, 0.8, 0.92, 1)
			_reason.text = reason
	_hint.text = "按 R 重开"
	_root.visible = true
	_root.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_root, "modulate:a", 1.0, 0.4)
