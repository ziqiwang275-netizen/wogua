extends Area2D
class_name Offering
## 素供（供桌上的可拾取物）：玩家路过自动拾取。
##
## 首版只计数、不产生任何数值效果——给油会稀释「摇铃 vs 减速」的取舍（D02 §1.2 O3）。
## 保留 picked_up 信号，后续接祠堂上供 / 墓碑与牌坊门禁时不必改本文件。
## 造型为「瓷盘 + 三枚馒头」，全部凸多边形拼成（凹多边形剖分不可靠，D02 §9.44）。

signal picked_up(offering: Offering)

@export var bob_height := 5.0
@export var bob_speed := 2.2

var _taken := false
var _base_y := 0.0
var _t := 0.0


func _ready() -> void:
	_base_y = position.y
	_t = randf() * TAU  # 起始相位错开，多个素供不同步浮动
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if _taken:
		return
	_t += delta
	position.y = _base_y + sin(_t * bob_speed) * bob_height


func _on_body_entered(body: Node2D) -> void:
	if _taken or not (body is Player):
		return
	_taken = true
	picked_up.emit(self)
	queue_free()
