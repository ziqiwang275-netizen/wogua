extends Node
## 《窝瓜》阶段 1 · 单一倒计时（规格 §7 时钟模块 / M5 / M6）
##
## 设计口径（D5 / D7）：单局只保留一个时间口径。
##   - 灯油耗尽不直接判负，而是让 R_lead → 0 自然走掉队流程（M5）。
##   - 时间归零是唯一的"时间出口"，结算写「天亮鸡鸣」（M6）。
## 时钟本身不判断胜负，只发信号；成败由 Level 汇总后交给 ResultPanel。

signal time_up                ## 倒计时归零（一次性）
signal time_changed(left: float)  ## 每帧剩余秒数，供 HUD 订阅

var duration := 0.0
var time_left := 0.0
var running := false


func start(seconds: float) -> void:
	duration = seconds
	time_left = seconds
	running = true
	time_changed.emit(time_left)


func stop() -> void:
	running = false


func reset() -> void:
	time_left = duration
	running = false
	time_changed.emit(time_left)


func _process(delta: float) -> void:
	if not running:
		return
	time_left = maxf(time_left - delta, 0.0)
	time_changed.emit(time_left)
	if time_left <= 0.0:
		running = false
		time_up.emit()
