extends "res://scripts/level/g2/child/guide.gd"
## 水里叫名不改幼魂走向。旧伸手、托抱后身、幼魂与近袖沿用各自原锚。
const DRY := 210.0
const WATER := 333.0
const REACH := 446.0
const CRADLE := Vector2(21.6,-19.2)
const PALM := Vector2(12,-34.8)
const SURFACE := 403.0
var start_x := 0.0
var soaked := true
var carrying := false
var rock_lit := false
var landed := false
var hold_x := 0.0
var walked := 0.0
var previous := 0.0
var hand_target := Vector2.ZERO
var shore_x := 0.0
@onready var carry: Node2D = $Art/Carry
@onready var held: Sprite2D = $Art/Carry/Held
@onready var reach: Sprite2D = $Art/Reach
@onready var wake: Sprite2D = $Art/Wake
@onready var ripple: Sprite2D = $Art/Ripple

func _ready() -> void:
	setup(Vector2(190,417))
	# 孩子的窄水纹保留全高，不能让脚像素从下缘漏出。
	ripple.scale.y = 1.0
	$Art/Wake.scale.y = 1.0
	set_beat("lure")
	aim(768,583)

func attempt_call() -> void:
	if beat=="lure":
		call_name(1,not rock_lit)
		set_beat("ignored")
	elif beat=="shore":
		call_name(signf(child.position.x-player.position.x*0.5) if absf(child.position.x-player.position.x*0.5)>0.5 else -1.0,false)
		set_beat("answer")

func interact() -> void:
	if beat!="lure" or player.position.x<REACH*2.0:return
	lock_pose(1)
	start_x = player.position.x/2.0
	hold_x = child.position.x
	player.hide()
	reach.show()
	reach.position = Vector2(start_x,417)
	set_beat("reach")

func _carry_pose(cell: int, side: float, foot: Vector2) -> void:
	# 只镜像整套托抱。后身、近袖共用足锚，孩子的骨盆和掌心在同一局部坐标。
	carry.position = foot
	carry.scale.x = side
	$Art/Carry/Back.frame = cell
	$Art/Carry/Sleeve.frame = cell
	held.position = CRADLE if cell==0 else PALM
	hand_target = foot+held.position*Vector2(side,1)

func ground(x: float) -> float:
	# 灯石顶面高于岸脚 12 A。只在石头两缘逐像素升降，托举组与足锚一起移动。
	var top := smoothstep(291,315,x)*(1.0-smoothstep(392,413,x))
	return 417.0-roundf(12.0*top)

func advance(dt: float) -> void:
	var x := player.position.x*0.5
	var cx := child.position.x
	player.in_water = x>=WATER
	if not rock_lit and x>=WATER:
		rock_lit = true
		$Art/Rock.show()
		player.lamp.hide()
	if beat=="ignored" and elapsed>=CALL_SECONDS:
		end_call()
		player.set_physics_process(true)
		set_beat("lure")
	if beat in ["lure","ignored"]:
		# 叫名时河灯仍在右边，孩子不回头，也不会瞬移。
		cx = move_toward(cx,518.0,dt*12.0)
		take_step(cx,418,1)
		player.position.y = ground(x)*2.0
	elif beat=="reach":
		var knee := hold_x-45.0+12.0*smoothstep(0.56,0.80,elapsed)
		x = lerpf(start_x,knee,smoothstep(0,0.35,elapsed))
		reach.position = Vector2(x,417)
		player.position = reach.position*2
		take_step(cx,418,-1,elapsed>0.3)
		if elapsed>=0.80:
			soaked = false
			carrying = true
			reach.hide()
			child.hide()
			carry.show()
			set_beat("lift")
			_carry_pose(0,1,Vector2(x,417))
	elif beat=="lift":
		x = lerpf(hold_x-33.0,hold_x-23.0,smoothstep(0.0,0.42,elapsed))
		var foot := Vector2(x,417.0-11.0*smoothstep(0,0.48,elapsed))
		player.position = foot*2.0
		_carry_pose(0,1,foot)
		if elapsed>=1.05:
			# 重新交还方向键前退回水边碰撞范围。
			player.position.x = minf(player.position.x,972.0)
			player.position.y = 834
			previous = player.position.x*0.5
			_carry_pose(1,-1,Vector2(previous,417))
			player.set_physics_process(true)
			set_beat("carry")
	elif beat=="carry":
		walked += absf(x-previous)
		previous = x
		player.position.y = ground(x)*2.0
		var side := 1.0 if player.velocity.x>0.0 else -1.0
		_carry_pose(1+int(walked/8.5)%2,side,Vector2(x,ground(x)))
		if x<=DRY:
			lock_pose(-1)
			shore_x = x
			set_beat("lower")
	elif beat=="lower":
		if elapsed>=0.36:
			_carry_pose(0,-1,Vector2(shore_x,417))
		if elapsed>=1.00:
			landed = true
			$Stops/Right.position.x = 290.0*2.0+42.0
			carrying = false
			carry.hide()
			child.show()
			player.show()
			take_step(shore_x-35,417,1)
			player.set_physics_process(true)
			set_beat("shore")
	elif beat=="shore":
		take_step(cx,417,signf(x-cx))
	elif beat=="answer":
		if elapsed>=CALL_SECONDS:
			end_call()
			player.set_physics_process(true)
			set_beat("follow")
		take_step(cx,417,signf(x-cx),elapsed>0.35)
	elif beat=="follow":
		if absf(x-cx)>29.0:
			cx = move_toward(cx,x-signf(x-cx)*29.0,dt*96.0)
		take_step(cx,417,signf(x-cx))
	# 只有脚踝在水下时使用水线。相机与托抱主体统一读物理步之后的位置。
	ripple.visible = soaked
	ripple.position = Vector2(child.position.x,SURFACE)
	# 石顶在浅水上方，水纹在靠近石缘时收窄、下移，避免水片盖住整块石头。
	var depth := smoothstep(388,423,x)
	wake.visible = depth>0.01
	wake.scale.x = lerpf(0.38,0.82,depth)
	wake.scale.y = 1.0-0.42*(1.0-depth)
	wake.position = Vector2(x,lerpf(418,SURFACE,depth))
	wake.frame = 1 if carrying else 0

func _process(_dt: float) -> void:
	aim(768+smoothstep(272,481,player.position.x*0.5)*258,583)
	for i in 3:
		var lotus: Node2D = [$Art/Near,$Art/Mid,$Art/Far][i]
		lotus.position.y = roundf(sin(age*2.1+i*1.6)*(1.4-i*0.25))
		lotus.get_node("Halo").modulate.a = 0.74+sin(age*3.3+i)*0.16
		lotus.get_node("Reflection").modulate.a = 0.72+sin(age*3.8+i)*0.22
