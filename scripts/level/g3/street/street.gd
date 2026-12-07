extends Node2D
## E / 1 按原稿进街，2 对换前两队起点，R 重开。入队顺序由越过街口的事件决定。
const APPROACH := 900.0
@onready var lens: Camera2D = $Lens
@onready var teams := [$Art/Elder, $Art/Young, $Art/Keeper]
var queue: Array = []
var cleared_at := {}
var route := ""
var age := 0.0
var left := 429.0

func _ready() -> void:
	for layer in $Art/Street.get_children():
		layer.set_meta("origin", layer.position.x)
	for team in teams:
		team.draw_team(0.0)
	compose()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
		return
	if not route.is_empty():
		return
	if event.is_action_pressed("interact"):
		route = "elder"
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			route = "elder"
		elif event.keycode == KEY_2:
			route = "young"
			$Art/Elder.position.x = 853
			$Art/Young.position.x = 1072

func _physics_process(dt: float) -> void:
	if route.is_empty():
		return
	age += dt
	for team in teams:
		if team.rank < 0 and team.position.x >= APPROACH:
			team.rank = queue.size()
			queue.append(team)
		var prior_time := -1.0
		var moved := false
		if team.rank > 0:
			var prior = queue[team.rank - 1]
			moved = prior.entering
			if cleared_at.has(prior.identity):
				prior_time = age - float(cleared_at[prior.identity])
		team.advance(dt, age, prior_time, moved)
		if team.cleared and not cleared_at.has(team.identity):
			cleared_at[team.identity] = age
	compose()

func compose() -> void:
	var x: float = $Art/Keeper.position.x
	left = 429 + (x - 632) * 311 / 305 if x < 937 else 740 + (minf(x,1376) - 937) * 0.56
	lens.position = Vector2((left + 384) * 2, 620)
	lens.force_update_scroll()
	for layer in $Art/Street.get_children():
		layer.position.x = float(layer.get_meta("origin")) + (1.0 - float(layer.get_meta("parallax",1.0))) * left
		if layer.name.ends_with("eave_lamp"):
			layer.frame = int(age * 3 + layer.get_index()) % 2
