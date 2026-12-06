extends "res://scripts/level/g1/passage/road.gd"
## 一份素供夹具。先把碟交给桌面，后撤手，栏木抬到末格才开碰撞。
const REST := Vector2(166,349)
const BEND := Vector2(185,375)
const BASE := Vector2(220,375)
const PIN := 1.10
const RELEASE := 1.72
const RISE := 2.04
const PASS := 2.72
var stock := 1
var elapsed := -1.0
var start_hand := Vector2.ZERO
var placed := false
var clear := false
var free := false
var payments := 0
@onready var offer: Sprite2D = $Art/Offer
@onready var dish: Sprite2D = $Art/Dish
@onready var arm: Sprite2D = $Art/Arm
@onready var boat: Node2D = $Art/Boat

func _ready() -> void:
	start_at(BASE,77)
	aim(860,529)
	_draw_exchange()

func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if event.is_action_pressed("interact") and elapsed < 0.0 and can_offer():
		elapsed = 0.0
		start_hand = player.position/2.0
		player.set_physics_process(false)
		player.velocity = Vector2.ZERO
		_walk_facing(BEND.x-start_hand.x)

func _walk_facing(dx: float) -> void:
	var side := -1.0 if dx < 0.0 else 1.0
	player.facing_dir = side
	body.flip_h = side < 0.0
	player.lamp.set_facing(side)
	player.lamp.position.x = side*absf(player.lamp.position.x)
	body.speed_scale = 1.0
	body.play("walk" if absf(dx)>2.0 else "idle")

func can_offer() -> bool:
	return stock >= GameConfig.OFFERING_GATE and player.position.x >= 334.0 and player.position.x <= 516.0

func _ground(x: float) -> float:
	# 同一条水线。石阶在岸上递降，登舟后足底落在近舷后方。
	if x < 290: return lerpf(375.0,388.0,smoothstep(245.0,281.0,x))
	if x < 330: return 389.0
	if x < 360: return 395.0
	if x < 394: return 401.0
	return 407.0

func _physics_process(dt: float) -> void:
	age += dt
	if elapsed >= 0.0:
		elapsed += dt
		if not placed and elapsed >= PIN:
			placed = true
			stock -= GameConfig.OFFERING_GATE
			payments += 1
		if placed and not clear and elapsed >= RELEASE:
			clear = true
			_walk_facing(20.0)
		if clear and not free and elapsed >= PASS:
			free = true
			$Stops/Barrier.set_deferred("disabled",true)
			player.set_physics_process(true)
		if not free:
			if not clear:
				player.position = start_hand.lerp(BEND,minf(1.0,elapsed/0.68))*2.0
			else:
				player.position = BEND.lerp(Vector2(205,375),smoothstep(RELEASE,RISE,elapsed))*2.0
				if elapsed >= RISE:
					body.play("idle")
	if elapsed < 0.0 or free:
		player.position.y = 2.0*_ground(player.position.x*0.5)
	var target := maxf(154.0,player.position.x-122.0) if free else 154.0
	follow_soul(dt,target,_ground(sister.position.x*0.5)*2.0)

func _draw_exchange() -> void:
	var carrying := elapsed >= 0.68 and not clear
	player.visible = not carrying
	offer.visible = carrying
	$Art/Glow.visible = carrying
	$Art/WaistLamp.visible = carrying
	offer.position = player.position * 0.5
	offer.frame = 1 if elapsed>=0.96 else 0
	$Art/WaistLamp.position = offer.position+Vector2(8,-27)
	$Art/WaistLamp.frame = int(age/0.22)%2
	$Art/Glow.position = $Art/WaistLamp.position
	dish.visible = carrying or placed
	dish.position = REST if placed else offer.position+Vector2(-18,-38.5).lerp(Vector2(-19,-26),smoothstep(0.88,PIN,elapsed))
	arm.frame = 0 if elapsed < RISE else (1 if elapsed < 2.36 else (2 if elapsed < PASS else 3))
	boat.position.x = roundf(141.0*(1.0-smoothstep(RISE,5.60,elapsed)))
	beat = "blocked" if elapsed < 0.0 else "offer"
	if placed:beat = "dish"
	if clear:beat = "release"
	if elapsed>=RISE:beat = "raising"
	if free:beat = "open" if player.position.x<595 else ("steps" if player.position.x<800 else "aboard")

func _process(_dt: float) -> void:
	_draw_exchange()
	aim(maxf(860.0,player.position.x+198.0),529.0)
