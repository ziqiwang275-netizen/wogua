extends Area2D
class_name RedCandle
## 神龛香案上的红烛：玩家路过自动拾取。
##
## 只实现「可拾取」本身——不补灯油、不计入素供、不参与任何判定。

signal picked_up(candle: RedCandle)

var _taken := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if _taken or not (body is Player):
		return
	_taken = true
	picked_up.emit(self)
	queue_free()
