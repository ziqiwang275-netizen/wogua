extends Node2D
## 《窝瓜》入口场景（规格 §7 · 关卡装载层）
##
## 阶段 1 只负责三件事：装载 Level、接收 run_finished、按 restart 重开。
## 胜负判定、状态机、HUD 刷新都不在这一层，避免入口场景长成"上帝对象"。

const LEVEL_SCENE := "res://scenes/level/level.tscn"

var _level: Node = null


func _ready() -> void:
	_load_level()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		restart()


## 重开：整局重置等价于重新装载 Level，保证"只有一个重置入口"
func restart() -> void:
	if is_instance_valid(_level):
		_level.queue_free()
		_level = null
	_load_level()


func _load_level() -> void:
	if not ResourceLoader.exists(LEVEL_SCENE):
		push_warning("关卡场景尚未创建：%s（阶段 1 待实现）" % LEVEL_SCENE)
		return
	_level = (load(LEVEL_SCENE) as PackedScene).instantiate()
	add_child(_level)
	if _level.has_signal("run_finished"):
		_level.connect("run_finished", _on_run_finished)


func _on_run_finished(result: String) -> void:
	print("[wogua] 本局结算：%s" % result)
