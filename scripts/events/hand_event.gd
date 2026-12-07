# =============================================================================
# HandEvent — событие "рука чешет голову".
#
# По ГДД: вошь должна остановиться и задержаться на волосе. Мы делаем это так:
# по полю плавают несколько опасных "пальцев" (красные полосы-препятствия),
# поэтому бегать вперёд опасно — лучше закрепиться и переждать.
#
# ДЛЯ НОВИЧКОВ:
# - Это не Scene, а чистый Node со скриптом: он сам создаёт препятствия из
#   TestHazard.tscn и двигает их в _process.
# - По завершении эмитит finished, чтобы EventDirector перешёл к следующему.
# =============================================================================

extends Node

signal finished

const HAZARD_SCENE: PackedScene = preload("res://scenes/game/TestHazard.tscn")

# ТЮНИНГ: время активной фазы и скорость "пальцев".
const ACTIVE_TIME: float = 9.0
const BAR_SPEED: float = 260.0

var _bars: Array[Area2D] = []
var _time_left: float = ACTIVE_TIME


func setup(level: Node) -> void:
	# Предупреждение о начале события.
	var director: EventDirector = level.event_director
	director.set_warning(tr("EVENT_HAND_WARN"))

	# Три "пальца" на разных высотах, двигаются влево-вправо.
	for index in 3:
		var bar: Area2D = HAZARD_SCENE.instantiate()
		bar.position = Vector2(randf_range(0.0, 1280.0), 220.0 + index * 150.0)
		bar.z_index = 3
		level.add_child(bar)
		_bars.append(bar)


func _process(delta: float) -> void:
	if _bars.is_empty():
		return

	_time_left -= delta
	if _time_left <= 0.0:
		_finish()
		return

	# "Пальцы" плавают туда-сюда по горизонтали, заставляя игрока прятаться.
	for index in _bars.size():
		var direction: float = 1.0 if index % 2 == 0 else -1.0
		var bar: Area2D = _bars[index]
		bar.position.x += direction * BAR_SPEED * delta
		if bar.position.x > 1340.0:
			bar.position.x = -60.0
		elif bar.position.x < -60.0:
			bar.position.x = 1340.0


func _finish() -> void:
	for bar in _bars:
		bar.queue_free()
	_bars.clear()
	finished.emit()
