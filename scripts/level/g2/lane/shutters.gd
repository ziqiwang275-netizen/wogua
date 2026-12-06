extends Node2D
## 八扇折门，原画空间 496×229。门扇在左右门轴上收拢，内折面露出背枋。
## 所有木料、透光与铜扣取自夜路 32 色。画在角色层与铺内净底之间。
const INK := Color8(13, 17, 23)
const DEEP := Color8(23, 30, 39)
const COOL := Color8(29, 37, 46)
const RIDGE := Color8(30, 46, 67)
const WOOD := Color8(47, 38, 42)
const GRAIN := Color8(71, 57, 60)
const RIM := Color8(109, 83, 73)
const LIT := Color8(182, 124, 84)
const PIN := Color8(228, 182, 119)
var aperture := 0.0

func set_open(value: float) -> void:
	if value != aperture:
		aperture = value
		queue_redraw()

func slat(x: int, y: int, w: int, h: int, shade: Color) -> void:
	if w > 0 and h > 0:
		draw_rect(Rect2(x, y, w, h), shade)

func _draw() -> void:
	for half in 2:
		var f := clampf(aperture * 1.08 - half * 0.08, 0, 1)
		var angle := f * 1.46
		var width := 62.0 * cos(angle)
		for n in 4:
			var a := roundi(n * width)
			var b := roundi((n + 1) * width)
			var x := a if half == 0 else 496 - b
			leaf(x, b - a, n + 4 * half, sin(angle))
	if aperture < 0.02:
		slat(247, 88, 1, 137, RIM)
		slat(247, 164, 1, 48, LIT)

func leaf(x: int, w: int, index: int, turn: float) -> void:
	var inside := index % 2 == 0 and turn > 0.31
	var rail := GRAIN if not inside else COOL
	var wood := WOOD if not inside else DEEP
	var end := x + w - 1
	var lower := 228 - roundi(turn * (7 if inside else 4))
	slat(x, 0, w, lower, INK)
	slat(x + 1, 3, w - 2, lower - 6, wood)
	slat(x + 1, 5, 1, lower - 9, rail)
	slat(end - 2, 12, 1, lower - 19, INK)
	# 门板上半格细棂，左侧近烛处漏光，背面露出两道木枋。
	var edge := maxi(2, roundi(w * 0.105))
	var lo := x + edge
	var span := w - 2 * edge
	if span >= 3:
		slat(lo - 1, 23, span + 2, 91, INK)
		slat(lo, 25, span, 87, DEEP if index != 1 else GRAIN)
		for j in 6:
			var col := lo + roundi(span * j / 6.0)
			var length := roundi(span * (j + 1) / 6.0) + lo - col
			for r in 4:
				var y := 25 + r * 22
				var tone := COOL if (j * 7 + r * 31 + index) % 5 != 0 else RIDGE
				if index < 3 and not inside:
					tone = GRAIN if (index == 1 or r > 1) else WOOD
				slat(col, y, length - 2, 19, tone)
				slat(col, y, length - 2, 2, DEEP if index > 2 else WOOD)
				if index == 1 and r > 1:
					slat(col, y + 15, length - 2, 3, RIM)
				slat(col - 1, y, 1, 21, INK)
		for r in [23, 46, 68, 90, 112]:
			slat(lo, r, span, 2, INK)
			slat(lo, r + 2, span, 1, rail)
		slat(lo - 1, 130, span + 2, lower - 147, INK)
		slat(lo, 132, span, lower - 150, wood)
		for j in 16:
			var gx := lo + (j * 17 + index * 11) % span
			var gy := 135 + ((j * 13 + index * 9) % 52)
			slat(gx, gy, 1, 3 + j % 19, rail if j % 3 else DEEP)
		for j in [1, 2]:
			slat(lo + roundi(span * j / 3.0), 133, 1, lower - 151, DEEP)
	for y in [6, 117, lower - 15]:
		slat(x + 2, y, w - 5, 7, rail)
		slat(x + 2, y + 7, w - 5, 2, INK)
		if not inside:
			slat(x + 2, y + 1, maxi(1, w / 3), 1, RIM)
	if inside:
		for y in [40, 165]:
			slat(x + 1, y, w - 2, 7, GRAIN)
			slat(x + 1, y + 7, w - 2, 2, INK)
	if index % 4 == 3 and w >= 15:
		var cx := end - 10 if index == 3 else x + 9
		slat(cx - 5, 179, 11, 13, INK)
		slat(cx - 4, 180, 9, 10, GRAIN)
		slat(cx - 2, 182, 5, 4, LIT)
		slat(cx - 1, 182, 3, 1, PIN)
		for dir in [-1, 1]:
			slat(cx + 4 * dir, 186, 2, 7, RIM)
		slat(cx - 2, 193, 7, 2, LIT)

