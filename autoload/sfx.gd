extends Node
## 音效（2026-11-22 用户指令「给游戏添加音效」）。
##
## 不引入外部音频文件：本项目美术全是程序化 Polygon2D，仓库里没有任何二进制素材。
## 音效在启动时用「正弦 + 噪声 + 包络」合成成 AudioStreamWAV，因此
## ① 没有 import 依赖（新克隆的仓库直接能跑，不用先开编辑器扫资源）；
## ② Web 导出包体不增加。
## 要换成真实素材，只需把 _build() 里对应的一行改成
##   _streams["bell"] = load("res://assets/audio/bell.wav")
##
## 全部 16 bit 单声道 22.05 kHz——像素复古，采样率低一点反而更贴。

const RATE := 22050
const VOICE_COUNT := 10   ## 同时发声上限；脚步与铃声会叠，给 10 个够用
const ATTACK := 0.004     ## 起音淡入（s）。不做的话每个波形都从 0 跳到峰值，会「啪」一声

var _streams: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _cursor := 0


func _ready() -> void:
	for i in VOICE_COUNT:
		var p := AudioStreamPlayer.new()
		p.name = "Voice%d" % i
		add_child(p)
		_voices.append(p)
	_build()


## 播一个音效。db 相对音轨峰值（负数=更轻），pitch 用来让同一素材听起来不一样（脚步/水花）
func play(sound: String, db: float = 0.0, pitch: float = 1.0) -> void:
	var stream: AudioStream = _streams.get(sound, null) as AudioStream
	if stream == null:
		return
	var p := _pick()
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


func _pick() -> AudioStreamPlayer:
	for p in _voices:
		if not p.playing:
			return p
	var v := _voices[_cursor]
	_cursor = (_cursor + 1) % _voices.size()
	return v


# --- 合成素材表 ---

func _build() -> void:
	# 铃（签名音）
	_add("bell", _sfx_bell(), 0.62)
	_add("bell_mute", _sfx_bell_mute(), 0.55)
	_add("bell_empty", _sfx_bell_empty(), 0.50)
	_add("bell_water", _sfx_bell_water(), 0.45)
	# 脚步
	_add("step", _sfx_step(), 0.32)
	_add("step_water", _sfx_step_water(), 0.38)
	# 场景与道具
	_add("shard", _sfx_shard(), 0.55)
	_add("offering", _sfx_offering(), 0.45)
	_add("gate", _sfx_gate(), 0.60)
	_add("candle", _sfx_candle(), 0.40)
	_add("altar", _sfx_altar(), 0.60)
	_add("bridge", _sfx_bridge(), 0.65)
	_add("chapter", _sfx_chapter(), 0.45)
	_add("hint", _sfx_hint(), 0.30)
	# 威胁
	_add("ghost", _sfx_ghost(), 0.55)
	_add("ghost_catch", _sfx_ghost_catch(), 0.60)
	_add("paper", _sfx_paper(), 0.45)
	_add("water_in", _sfx_water_in(), 0.50)
	_add("water_out", _sfx_water_out(), 0.45)
	_add("kappa", _sfx_kappa(), 0.50)
	_add("kappa_grab", _sfx_kappa_grab(), 0.55)
	_add("lure", _sfx_lure(), 0.32)
	# 魂与结局
	_add("warn", _sfx_warn(), 0.42)
	_add("lost", _sfx_lost(), 0.60)
	_add("recall", _sfx_recall(), 0.35)
	_add("win", _sfx_win(), 0.70)
	_add("lose", _sfx_lose(), 0.60)


func _add(sound: String, b: PackedFloat32Array, peak: float) -> void:
	_streams[sound] = _to_stream(b, peak)


# --- 合成基础件 ---

func _buf(dur: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(maxi(1, int(dur * float(RATE))))
	return b


## 加一段正弦。p2/p3 是 2.76× 与 5.40× 两个非谐泛音——手铃的泛音不是整数倍，
## 用整数倍会听成风琴而不是铃。
func _tone(b: PackedFloat32Array, t0: float, dur: float, f0: float, amp: float,
		decay: float, p2: float = 0.0, p3: float = 0.0) -> PackedFloat32Array:
	var i0 := int(t0 * float(RATE))
	var n := int(dur * float(RATE))
	for i in n:
		var k := i0 + i
		if k < 0 or k >= b.size():
			continue
		var t := float(i) / float(RATE)
		var env := exp(-t * decay) * minf(1.0, t / ATTACK)
		var v := sin(TAU * f0 * t)
		if p2 != 0.0:
			v += p2 * sin(TAU * f0 * 2.76 * t)
		if p3 != 0.0:
			v += p3 * sin(TAU * f0 * 5.40 * t)
		b[k] += v * env * amp
	return b


## 滑音：相位逐样本积分，频率按指数从 f0 走到 f1（听感比线性自然）
func _glide(b: PackedFloat32Array, t0: float, dur: float, f0: float, f1: float,
		amp: float, decay: float) -> PackedFloat32Array:
	var i0 := int(t0 * float(RATE))
	var n := int(dur * float(RATE))
	var phase := 0.0
	for i in n:
		var k := i0 + i
		if k < 0 or k >= b.size():
			continue
		var u := float(i) / float(maxi(1, n))
		var f := f0 * pow(f1 / f0, u)
		phase += TAU * f / float(RATE)
		var t := float(i) / float(RATE)
		var env := exp(-t * decay) * minf(1.0, t / ATTACK)
		b[k] += sin(phase) * env * amp
	return b


## 噪声（一阶低通）。cutoff + sweep 决定「沙/水/风」，sweep < 1 = 越来越闷。
## trem 给纸片与水花加抖动，否则一片白噪听起来像收音机调频。
func _noise(b: PackedFloat32Array, t0: float, dur: float, amp: float, cutoff: float,
		sweep: float = 1.0, decay: float = 0.0, trem: float = 0.0) -> PackedFloat32Array:
	var i0 := int(t0 * float(RATE))
	var n := int(dur * float(RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261122   # 固定种子：每次启动的音效完全一致
	var y := 0.0
	for i in n:
		var k := i0 + i
		if k < 0 or k >= b.size():
			continue
		var u := float(i) / float(maxi(1, n))
		var t := float(i) / float(RATE)
		var c := cutoff * pow(sweep, u)
		var a := clampf(TAU * c / float(RATE), 0.0, 1.0)
		y += a * (rng.randf_range(-1.0, 1.0) - y)
		var env := minf(1.0, t / ATTACK)
		if decay > 0.0:
			env *= exp(-t * decay)
		if trem > 0.0:
			env *= 0.5 + 0.5 * sin(TAU * trem * t)
		b[k] += y * env * amp * 2.2
	return b


## 首尾淡入淡出：长音（钟、结局、风声）不淡出会在结尾「咔」一下
func _fade(b: PackedFloat32Array, fin: float, fout: float) -> PackedFloat32Array:
	var n := b.size()
	var ni := int(fin * float(RATE))
	var no := int(fout * float(RATE))
	for i in n:
		var g := 1.0
		if ni > 0 and i < ni:
			g = float(i) / float(ni)
		if no > 0 and i >= n - no:
			g = minf(g, float(n - 1 - i) / float(no))
		b[i] *= g
	return b


func _to_stream(b: PackedFloat32Array, peak: float) -> AudioStreamWAV:
	var mx := 0.0
	for i in b.size():
		mx = maxf(mx, absf(b[i]))
	var g := 1.0
	if mx > 0.00001:
		g = peak / mx
	var bytes := PackedByteArray()
	bytes.resize(b.size() * 2)
	for i in b.size():
		bytes.encode_s16(i * 2, int(clampf(b[i] * g, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w


# --- 各个音效 ---

## 摇铃：两下轻摇，非谐泛音 + 铃舌触壁的一下脆响
func _sfx_bell() -> PackedFloat32Array:
	var b := _buf(0.95)
	b = _tone(b, 0.00, 0.95, 1180.0, 0.50, 5.0, 0.34, 0.12)
	b = _tone(b, 0.00, 0.35, 2360.0, 0.18, 11.0)
	b = _noise(b, 0.00, 0.020, 0.30, 5200.0, 1.0, 0.0)
	b = _tone(b, 0.13, 0.80, 1180.0, 0.32, 5.6, 0.28, 0.10)
	b = _noise(b, 0.13, 0.018, 0.20, 5200.0, 1.0, 0.0)
	return _fade(b, 0.0, 0.10)


## 铃哑（怨念满）：同一颗铃被捂住——低频 + 快衰减 + 闷噪声，没有泛音环
func _sfx_bell_mute() -> PackedFloat32Array:
	var b := _buf(0.50)
	b = _tone(b, 0.0, 0.50, 320.0, 0.55, 9.0, 0.20)
	b = _tone(b, 0.0, 0.16, 160.0, 0.30, 16.0)
	b = _noise(b, 0.0, 0.14, 0.26, 720.0, 0.6, 22.0)
	return _fade(b, 0.0, 0.08)


## 油尽摇铃：铃还能动，但没有声音——一声干瘪的木头响
func _sfx_bell_empty() -> PackedFloat32Array:
	var b := _buf(0.32)
	b = _tone(b, 0.0, 0.32, 190.0, 0.50, 16.0)
	b = _noise(b, 0.0, 0.08, 0.22, 600.0, 0.7, 40.0)
	return _fade(b, 0.0, 0.05)


## 溪中冷却期摇铃：水下闷响 + 一个气泡
func _sfx_bell_water() -> PackedFloat32Array:
	var b := _buf(0.55)
	b = _tone(b, 0.0, 0.55, 150.0, 0.45, 7.0, 0.15)
	b = _noise(b, 0.0, 0.40, 0.30, 620.0, 0.45, 9.0, 9.0)
	b = _glide(b, 0.05, 0.18, 300.0, 520.0, 0.12, 14.0)
	return _fade(b, 0.0, 0.10)


## 脚步：一记闷噪 + 极低的鞋底落地
func _sfx_step() -> PackedFloat32Array:
	var b := _buf(0.10)
	b = _noise(b, 0.0, 0.09, 0.55, 1500.0, 0.55, 55.0)
	b = _tone(b, 0.0, 0.07, 120.0, 0.20, 55.0)
	return _fade(b, 0.0, 0.02)


## 涉水脚步：更亮、更湿，带一点抖动
func _sfx_step_water() -> PackedFloat32Array:
	var b := _buf(0.18)
	b = _noise(b, 0.0, 0.16, 0.55, 2400.0, 0.40, 22.0, 14.0)
	b = _tone(b, 0.0, 0.09, 220.0, 0.14, 30.0)
	return _fade(b, 0.0, 0.04)


## 碎瓦：三片碎瓷依次裂开，高频尖响
func _sfx_shard() -> PackedFloat32Array:
	var b := _buf(0.26)
	b = _noise(b, 0.000, 0.030, 0.40, 7000.0, 1.0, 80.0)
	b = _noise(b, 0.035, 0.025, 0.32, 6400.0, 1.0, 90.0)
	b = _noise(b, 0.075, 0.020, 0.24, 6000.0, 1.0, 90.0)
	b = _tone(b, 0.000, 0.16, 3400.0, 0.22, 26.0)
	b = _tone(b, 0.045, 0.14, 2900.0, 0.18, 30.0)
	b = _tone(b, 0.090, 0.12, 4100.0, 0.14, 34.0)
	return _fade(b, 0.0, 0.05)


## 拾素供：木盘上的一声轻响
func _sfx_offering() -> PackedFloat32Array:
	var b := _buf(0.22)
	b = _tone(b, 0.0, 0.22, 640.0, 0.50, 24.0, 0.30)
	b = _tone(b, 0.02, 0.18, 980.0, 0.22, 30.0)
	b = _noise(b, 0.0, 0.02, 0.18, 3000.0, 1.0, 0.0)
	return _fade(b, 0.0, 0.06)


## 门禁交供：石头挪开的摩擦 + 一记低频
func _sfx_gate() -> PackedFloat32Array:
	var b := _buf(0.60)
	b = _noise(b, 0.0, 0.06, 0.35, 2200.0, 1.0, 30.0)
	b = _noise(b, 0.02, 0.55, 0.40, 340.0, 0.8, 6.0)
	b = _tone(b, 0.0, 0.45, 84.0, 0.50, 7.0, 0.20)
	return _fade(b, 0.0, 0.12)


## 拾红烛：一声清亮的小铃（比摇铃高、比摇铃轻）
func _sfx_candle() -> PackedFloat32Array:
	var b := _buf(0.28)
	b = _tone(b, 0.0, 0.28, 1480.0, 0.32, 16.0, 0.25)
	b = _tone(b, 0.0, 0.20, 2220.0, 0.14, 24.0)
	return _fade(b, 0.0, 0.08)


## 烛台点灯：火窜起来的气声（上扫）+ 三个上行的音
func _sfx_altar() -> PackedFloat32Array:
	var b := _buf(1.00)
	b = _noise(b, 0.0, 0.90, 0.32, 420.0, 5.0, 2.0)
	b = _tone(b, 0.10, 0.80, 523.0, 0.26, 4.0, 0.25)
	b = _tone(b, 0.28, 0.70, 784.0, 0.22, 5.0)
	b = _tone(b, 0.52, 0.46, 1046.0, 0.14, 7.0)
	return _fade(b, 0.010, 0.20)


## 桥板落下：木头砸地的重击
func _sfx_bridge() -> PackedFloat32Array:
	var b := _buf(0.70)
	b = _noise(b, 0.0, 0.03, 0.35, 2600.0, 1.0, 0.0)
	b = _noise(b, 0.0, 0.66, 0.45, 240.0, 0.7, 8.0)
	b = _tone(b, 0.0, 0.55, 62.0, 0.55, 8.0, 0.25)
	return _fade(b, 0.0, 0.15)


## 切章：一阵过路的风
func _sfx_chapter() -> PackedFloat32Array:
	var b := _buf(0.90)
	b = _noise(b, 0.0, 0.85, 0.40, 700.0, 0.3, 2.0)
	b = _tone(b, 0.0, 0.80, 74.0, 0.20, 2.2)
	return _fade(b, 0.12, 0.30)


## 规则句出现：木鱼似的一记轻点
func _sfx_hint() -> PackedFloat32Array:
	var b := _buf(0.32)
	b = _tone(b, 0.0, 0.32, 1080.0, 0.35, 26.0, 0.20)
	b = _noise(b, 0.0, 0.015, 0.20, 6000.0, 1.0, 0.0)
	return _fade(b, 0.0, 0.05)


## 拦路鬼现身：两条相差 3.5 Hz 的低频叠在一起，拍频成「呜咽」
func _sfx_ghost() -> PackedFloat32Array:
	var b := _buf(1.00)
	b = _tone(b, 0.0, 0.95, 58.0, 0.40, 3.0, 0.30)
	b = _tone(b, 0.0, 0.95, 61.5, 0.34, 3.0, 0.30)
	b = _noise(b, 0.05, 0.90, 0.30, 300.0, 0.5, 2.2)
	return _fade(b, 0.05, 0.25)


## 鬼抓住魂：一声刮擦 + 低频撞击
func _sfx_ghost_catch() -> PackedFloat32Array:
	var b := _buf(0.45)
	b = _noise(b, 0.0, 0.40, 0.45, 1400.0, 0.6, 16.0)
	b = _tone(b, 0.0, 0.32, 96.0, 0.45, 13.0, 0.30)
	b = _glide(b, 0.0, 0.30, 420.0, 180.0, 0.18, 9.0)
	return _fade(b, 0.0, 0.10)


## 纸人：干纸摩擦，两层错开的高频抖动
func _sfx_paper() -> PackedFloat32Array:
	var b := _buf(0.55)
	b = _noise(b, 0.0, 0.50, 0.45, 4200.0, 1.0, 2.5, 22.0)
	b = _noise(b, 0.12, 0.35, 0.30, 3000.0, 1.0, 4.0, 31.0)
	b = _tone(b, 0.0, 0.20, 140.0, 0.12, 12.0)
	return _fade(b, 0.010, 0.12)


## 入水：水花炸开再闷下去
func _sfx_water_in() -> PackedFloat32Array:
	var b := _buf(0.40)
	b = _noise(b, 0.0, 0.36, 0.55, 2000.0, 0.35, 11.0, 6.0)
	b = _glide(b, 0.0, 0.22, 320.0, 140.0, 0.22, 12.0)
	return _fade(b, 0.0, 0.10)


## 出水：更短、更亮
func _sfx_water_out() -> PackedFloat32Array:
	var b := _buf(0.28)
	b = _noise(b, 0.0, 0.24, 0.50, 2600.0, 0.45, 15.0, 8.0)
	return _fade(b, 0.0, 0.08)


## 河童冒头：一串上行的气泡
func _sfx_kappa() -> PackedFloat32Array:
	var b := _buf(0.65)
	b = _noise(b, 0.0, 0.30, 0.35, 1600.0, 0.4, 9.0, 7.0)
	b = _glide(b, 0.02, 0.14, 180.0, 420.0, 0.30, 16.0)
	b = _glide(b, 0.17, 0.12, 220.0, 560.0, 0.26, 18.0)
	b = _glide(b, 0.31, 0.10, 300.0, 700.0, 0.22, 20.0)
	return _fade(b, 0.0, 0.10)


## 河童抱住魂：水花 + 湿闷的一记
func _sfx_kappa_grab() -> PackedFloat32Array:
	var b := _buf(0.50)
	b = _noise(b, 0.0, 0.42, 0.50, 2200.0, 0.35, 10.0, 10.0)
	b = _tone(b, 0.0, 0.30, 110.0, 0.45, 14.0, 0.30)
	b = _glide(b, 0.04, 0.18, 380.0, 200.0, 0.16, 12.0)
	return _fade(b, 0.0, 0.10)


## 门缝光吸魂：两条极近的低音互相拍，冷而不响（提示用，不能抢戏）
func _sfx_lure() -> PackedFloat32Array:
	var b := _buf(1.10)
	b = _tone(b, 0.0, 1.05, 336.0, 0.30, 1.4, 0.18)
	b = _tone(b, 0.0, 1.05, 341.5, 0.26, 1.4, 0.18)
	b = _noise(b, 0.0, 0.90, 0.10, 800.0, 0.6, 1.5)
	return _fade(b, 0.15, 0.35)


## 掉队警告：两声低而短的同音，不刺耳
func _sfx_warn() -> PackedFloat32Array:
	var b := _buf(0.55)
	b = _tone(b, 0.00, 0.20, 300.0, 0.40, 14.0, 0.20)
	b = _tone(b, 0.24, 0.24, 300.0, 0.34, 12.0, 0.20)
	return _fade(b, 0.0, 0.06)


## 魂离散：一路下坠
func _sfx_lost() -> PackedFloat32Array:
	var b := _buf(1.00)
	b = _glide(b, 0.0, 0.95, 330.0, 110.0, 0.50, 3.2)
	b = _noise(b, 0.0, 0.90, 0.18, 500.0, 0.35, 3.0)
	return _fade(b, 0.02, 0.25)


## 魂归位：一记上扬的微光
func _sfx_recall() -> PackedFloat32Array:
	var b := _buf(0.45)
	b = _glide(b, 0.0, 0.42, 780.0, 1440.0, 0.35, 8.0)
	b = _tone(b, 0.0, 0.35, 1560.0, 0.12, 14.0)
	return _fade(b, 0.005, 0.12)


## 通关：C–E–G–高 C（与「暖光＝安全」同一套读法：越往上越亮）
func _sfx_win() -> PackedFloat32Array:
	var b := _buf(1.80)
	b = _tone(b, 0.00, 0.55, 523.25, 0.34, 3.0, 0.25, 0.08)
	b = _tone(b, 0.26, 0.55, 659.25, 0.34, 3.0, 0.25, 0.08)
	b = _tone(b, 0.52, 1.10, 783.99, 0.32, 2.2, 0.28, 0.10)
	b = _tone(b, 0.78, 1.00, 1046.50, 0.20, 2.6, 0.20)
	return _fade(b, 0.005, 0.30)


## 失败：三音下行，尾巴带一点风
func _sfx_lose() -> PackedFloat32Array:
	var b := _buf(1.50)
	b = _tone(b, 0.00, 0.60, 392.00, 0.32, 2.6, 0.22)
	b = _tone(b, 0.30, 0.60, 349.23, 0.32, 2.4, 0.22)
	b = _tone(b, 0.64, 0.80, 261.63, 0.34, 1.8, 0.25)
	b = _noise(b, 0.64, 0.80, 0.10, 400.0, 0.6, 2.0)
	return _fade(b, 0.005, 0.30)
