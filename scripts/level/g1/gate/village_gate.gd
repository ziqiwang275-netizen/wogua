extends Node2D
## D06-A02 · G1 村口。开场先见空钩，本批按审图要求预演挂铃。
## 挂铃段和还灯段不写入正式剧情状态，末镜不自动重播。
const OPENING := "res://scenes/level/g1/gate/ch01_sc01_village_depart.tscn"
const ENDING := "res://scenes/level/g1/gate/ch05_sc06_village_return.tscn"
const WIDE := Vector2(768,648)
const WIDE_ZOOM := 1.25
const HOOK := Vector2(386,279)
const BELL := Vector2(371,279)
const FLOOR_Y := 467.0
const LIFT_START := 88
const SEATED := 119
const FREE := 128
const DEPART := 156
const EMPTY := 211
const LAST := 255
const SHOTS := [88,93,96,99,102,105,108,111,114,117,119,125,128,131,134,137,140,143,147]
# F 批 19 格前后手共用脚点。坐标均在村门局部空间，不能单独缩放手、灯或门钩。
const HANDLES := [
	Vector2(379,363), Vector2(378,359), Vector2(378,350), Vector2(377,338),
	Vector2(377,323), Vector2(378,310), Vector2(380,297), Vector2(387,285),
	Vector2(387,275), Vector2(386,277), HOOK, HOOK, HOOK, HOOK, HOOK, HOOK, HOOK, HOOK, HOOK,
]
const PALMS := [
	Vector2(384,409),Vector2(382,405),Vector2(382,397),Vector2(382,385),
	Vector2(382,369),Vector2(382,357),Vector2(384,343),Vector2(392,331),
	Vector2(392,321),Vector2(390,323),Vector2(390,325),Vector2(392,329),
	Vector2(390,337),Vector2(386,351),Vector2(384,369),Vector2(388,389),
	Vector2(398,405),Vector2(402,417),Vector2(406,421),
]

@export var finale := false
@onready var wood: Node2D = $Carpentry
@onready var keeper: Node2D = $Carpentry/Keeper
@onready var bell: Node2D = $Carpentry/Bell
@onready var cracked: Node2D = $Carpentry/Cracked
@onready var fork: Node2D = $Carpentry/Fork
@onready var hook: Sprite2D = $Carpentry/Hook
@onready var lens: Camera2D = $Lens
@onready var player: Player = $Player
@onready var sister: Soul = $Sister
@onready var shot_center: Vector2 = wood.to_global(Vector2(390,358))
var started := false
var marker := -1
var elapsed := 0.0
var clock := 0.0
var pose := -1
var walking := false
var after_pin := false
var hand_clear := false
var from_x := 0.0
var end_of_path := 0.0
var arrival_time := 0.0
var _walk_time := 0.0
var _lead_x := 0.0

func _ready() -> void:
	process_priority = 30
	$Player/Camera.enabled = false
	lens.make_current()
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	$Player/Bell.hide()
	player.position = wood.to_global(Vector2(403,FLOOR_Y))
	sister.setup(player.lamp)
	sister.set_physics_process(false)
	sister.set_process(false)
	$Sister/Visual.position = Vector2.ZERO
	$Sister/Visual/Halo.scale = Vector2(1.10,0.96)
	$Sister/Visual/Halo.color = Color(0.73,0.84,0.80,0.13)
	_lead_x = wood.to_global(Vector2(250,FLOOR_Y)).x
	for prop in [$Fields, $Carpentry/Gate, $Carpentry/Wall]:
		prop.material.set_shader_parameter("dawn",finale)
	for prop in [$Carpentry/Box, $Carpentry/CaseShadow, $Carpentry/Stamp]:
		prop.visible = finale
	$Mist.modulate.a = 0.40 if finale else 0.12
	$NearMist.modulate.a = 0.29 if finale else 0.09
	from_x = 606.0 if finale else 403.0
	end_of_path = 418.0 if finale else 403.0
	keeper.position.x = from_x
	_show_actor("Stand" if finale else "Lift",0)
	_update_view(0.0)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_1,KEY_2]:
		get_tree().change_scene_to_file(OPENING if event.keycode == KEY_1 else ENDING)
	elif event.is_action_pressed("interact") and not started:
		started = true
		from_x = keeper.position.x
		# 终章按十格每秒跟随 F 批曝光。开场沿用同一拍号，跳过印盒切镜。
		arrival_time = absf(from_x-end_of_path) / 60.0
		if finale:
			arrival_time = maxf(arrival_time,3.2)

func _process(delta: float) -> void:
	clock += delta
	if started:
		elapsed += delta
		var t := elapsed - arrival_time
		if t < 0.0:
			if finale:
				marker = mini(31,floori(elapsed*10.0))
			keeper.position.x = move_toward(from_x,end_of_path,60.0*elapsed)
			_walk_to_mark()
		else:
			var frame := (32.0 if finale else 76.0) + t*10.0
			marker = mini(287,floori(frame+0.0001))
			_advance(frame)
	else:
		var dir := Input.get_axis("move_left","move_right")
		var speed := GameConfig.V_FAST if Input.is_action_pressed("sprint") else GameConfig.V_WALK
		var old := keeper.position.x
		keeper.position.x = clampf(old+dir*speed*delta/wood.scale.x,140.0,1100.0)
		if not is_equal_approx(old,keeper.position.x):
			_walk_time += delta
			_show_actor("Walk",int(_walk_time*10.0)%8,dir>0)
		else:
			if not finale and is_equal_approx(keeper.position.x,end_of_path):
				_show_actor("Lift",0)
			else:
				_show_actor("Stand",int(clock*3.0)%4,keeper.position.x<end_of_path)
	_update_view(delta)

func _walk_to_mark() -> void:
	if is_equal_approx(keeper.position.x,end_of_path):
		_show_actor("Stand",0)
	else:
		_show_actor("Walk",int(elapsed*10.0)%8,from_x<end_of_path)

func _advance(frame: float) -> void:
	if not walking:
		keeper.position.x = end_of_path
	if marker < 39:
		_show_actor("Stand",0)
	elif marker < 48:
		_show_actor("Gaze",[0,0,2,2,3,3,5,5,5][marker-39])
	elif marker < LIFT_START:
		_show_actor("Stand" if finale else "Lift",0)
	elif marker < 152:
		pose = SHOTS.bsearch(marker,false)-1
		_show_actor("Lift",pose)
	elif marker < DEPART:
		_show_actor("Stand",0)
	elif finale:
		# 人沿地线继续走到远镜外才退场。镜头拉远不把人重新带回来。
		keeper.position.x = maxf(-190.0,418.0 - (frame-155.0)*7.0)
		_show_actor("Walk",(marker-DEPART)%8)
	elif not walking:
		walking = true
		player.position = wood.to_global(Vector2(403,FLOOR_Y))
		player.show()
		player.set_physics_process(true)

func _show_actor(action: String, cell: int, turn := false) -> void:
	for node in [$Carpentry/Keeper/Stand,$Carpentry/Keeper/Walk,$Carpentry/Keeper/Gaze,$Carpentry/Keeper/Lift,$Carpentry/Keeper/Sleeve]:
		node.visible = node.name == action or (action=="Lift" and node.name==&"Sleeve")
		if node.visible:
			node.frame = cell
			node.flip_h = turn

func _update_view(delta: float) -> void:
	var insert := finale and marker >= 48 and marker < LIFT_START
	var lifting := marker >= LIFT_START and marker < 152
	$Seal.visible = insert
	wood.visible = not insert
	keeper.visible = not walking and (not finale or marker < EMPTY)
	after_pin = marker >= SEATED
	hand_clear = marker >= FREE
	cracked.visible = finale and marker >= LIFT_START
	if cracked.visible:
		cracked.position = HOOK if after_pin else HANDLES[pose]
		$Carpentry/Cracked/Ember.frame = 0 if marker%18<6 else (1 if marker%18<10 else 2)
		$Carpentry/Cracked/Light.modulate.a = 0.85 + 0.09*sin(clock*3.4)
	_hang_bell(lifting)
	$Carpentry/NightLamp.visible = not finale and not walking
	if not finale:
		var pick_up := smoothstep(149.0,156.0,(elapsed-arrival_time)*10.0+76.0 if started else 0.0)
		$Carpentry/NightLamp.position = Vector2(448,442).lerp(Vector2(413,415),pick_up)
		$Carpentry/GroundGlow.position = $Carpentry/NightLamp.position + Vector2(0,8)
	$Carpentry/NightLamp.frame = int(clock/0.22)%2
	$Carpentry/GroundGlow.visible = $Carpentry/NightLamp.visible
	$Carpentry/GroundGlow.modulate.a = 0.8+0.09*sin(clock*4.4)
	sister.visible = not finale
	if sister.visible:
		if walking:
			var dest := player.position.x-108.0*player.facing_dir
			_lead_x = move_toward(_lead_x,dest,delta*GameConfig.V_SOUL)
		sister.position = Vector2(_lead_x,player.position.y-35.0+sin(clock*2.7)*3.2)
	$Player/Bell.hide()
	_frame_camera(insert)
	$Mist.position.x = 1260.0 + roundf(29.0*sin(clock*0.095)) + (lens.position.x-WIDE.x)*0.14
	$NearMist.position.x = 188.0 + roundf(14.0*sin(clock*0.14))

func _hang_bell(lifting: bool) -> void:
	# 开场使用木叉挑檐绳，独立于游戏内的摇铃输入。终章仅保留挂好的同一枚铃。
	var waiting := not finale and marker < LIFT_START
	bell.visible = true
	bell.position = BELL
	fork.visible = not finale and (waiting or lifting or after_pin)
	if not fork.visible:
		return
	var cell := maxi(0,pose)
	if waiting:
		# 离开预备位时把叉和铃留在柱旁，靠近时才由手托起。
		var reach := smoothstep(0.0,28.0,absf(keeper.position.x-end_of_path))
		fork.position = Vector2(368,409).lerp(Vector2(373,457),reach)
		fork.rotation = -reach*0.66
		bell.position = fork.position + Vector2(-4,-65).rotated(fork.rotation) + Vector2(0,19)
		return
	if not after_pin:
		fork.rotation = 0.0
		bell.position = HANDLES[cell] + BELL-HOOK
		fork.position = bell.position + Vector2(4,46)
		return
	# 先松开绳套，再把木叉沿右柱放下，木叉长度不变。
	var lower := smoothstep(11.0,16.0,cell)
	var rest := smoothstep(15.0,18.0,cell)
	fork.position = (PALMS[cell]+Vector2(-15,0)).lerp(Vector2(373,457),rest)
	fork.rotation = -lower*0.66
	fork.z_index = 1 if cell >= 16 else 6

func _frame_camera(insert: bool) -> void:
	var closeup := 0.0
	if insert:
		var push := smoothstep(48.0,74.0,marker)
		lens.position = Vector2(960,540)
		lens.zoom = Vector2.ONE*lerpf(1.0,1.111111,push)
	else:
		if finale and marker >= LIFT_START:
			closeup = 1.0 - smoothstep(210.0,255.0,(elapsed-arrival_time)*10.0+32.0)
		elif not finale and started:
			var f := (elapsed-arrival_time)*10.0+76.0
			closeup = smoothstep(76.0,88.0,f)*(1.0-smoothstep(145.0,156.0,f))
		var center := WIDE
		if walking:
			center.x = clampf(player.position.x+128.0,768.0,1152.0)
		elif not started or elapsed < arrival_time:
			center.x = clampf(keeper.global_position.x-246.0,768.0,1152.0)
		lens.position = center.lerp(shot_center,closeup)
		lens.zoom = Vector2.ONE*lerpf(WIDE_ZOOM,1920.0/(480.0*wood.scale.x),closeup)
	lens.force_update_scroll()
