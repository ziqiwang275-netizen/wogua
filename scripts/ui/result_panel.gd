extends CanvasLayer
class_name ResultPanel
## 结算面板（FR-09 / C04 裁决）：判定只有 DISPERSED / TIMEOUT / WIN 三种，
## 文案保留"灯油耗尽"作为副归因，保证 UR-03 的可归因性。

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
		"TIMEOUT":
			_title.text = "天 已 亮"
			_title.modulate = Color(0.74, 0.8, 0.92, 1)
			_reason.text = "未在鸡鸣前抵达土地庙"
		_:
			_title.text = "魂 魄 离 散"
			_title.modulate = Color(0.92, 0.44, 0.4, 1)
			_reason.text = reason
	_hint.text = "按 R 重开"
	_root.visible = true
	_root.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_root, "modulate:a", 1.0, 0.4)
