extends Node2D
## Road-level effects in world coordinates. The ground and lamp supply the moving reference points.
@onready var player: Node2D = $"../Player"
@onready var lamp: Node2D = $"../Player/Lamp"
var elapsed := 0.0

func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()

func _draw() -> void:
	var floor_y := player.position.y
	var lamp_pos := to_local(lamp.get_node("Body").global_position)
	var flame := float(lamp.get_node("Light").energy) if lamp.get_node("Light").visible else 0.0
	# Flatten the warm pool and cast a small contact shadow away from the hand.
	var ground := Vector2(lamp_pos.x, floor_y - 2.0)
	draw_set_transform(ground, 0.0, Vector2(1.0, 0.13))
	for i in range(6,0,-1):
		draw_circle(Vector2.ZERO, 13.0*i, Color(.90,.59,.30,.033*flame))
	draw_set_transform(player.position - Vector2(signf(lamp_pos.x-player.position.x)*11.0,0),0.0,Vector2(1,.21))
	draw_circle(Vector2.ZERO,31.0,Color(.035,.048,.067,.55))
	draw_set_transform(Vector2.ZERO)
	# Each patch belongs to a fixed stretch of verge. Travel reveals new clusters.
	var center := floori(player.position.x / 320.0)
	for patch in range(center-3,center+5):
		var seed_phase := patch * 2.39996
		for i in 4:
			var a := elapsed*(1.45+i*.18)+seed_phase+i*1.71
			var pos := Vector2(patch*320.0+90.0+i*7.0+sin(a)*15.0+sin(a*1.7)*6.0,
				floor_y-42.0-i*9.0+cos(a*1.21)*11.0)
			var lit := clampf(1.0-pos.distance_to(lamp_pos)/150.0,0.,1.)*flame
			draw_rect(Rect2(pos.round(),Vector2(2.5,1.8)),Color(.46,.53,.58,.33).lerp(Color(.94,.78,.50,.88),lit))
		var cycle := fposmod(elapsed*.105+seed_phase,1.0)
		var leaf := Vector2(patch*320.0+cycle*85.+sin(cycle*TAU*2.0)*16.,
			floor_y-235.+cycle*230.)
		var axis := Vector2(cos(cycle*TAU*2.3)*5.,sin(cycle*TAU*1.7)*3.)
		var alpha := smoothstep(0.,.12,cycle)*(1.-smoothstep(.85,1.,cycle))
		draw_line(leaf-axis,leaf+axis,Color(.48,.39,.33,.76*alpha),2.4)
		draw_line(leaf-axis,leaf,Color(.60,.48,.36,.60*alpha),1.0)
