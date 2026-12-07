# =============================================================================
# ShampooEvent — событие "шампунь поднимается снизу".
#
# По ГДД: шампунь растекается снизу вверх как уровень воды, и вошь должна
# уходить по кончикам волос вперёд/вверх. Делаем так: широкая опасная полоса
# плавно поднимается с низа поля до верха; пока она ниже вши — безопасно.
#
# ДЛЯ НОВИЧКОВ:
# - Одно препятствие-полоса, позиция.Y интерполируется от 820 (низ) до 60 (верх).
# =============================================================================

extends Node

signal finished

const HAZARD_SCENE: PackedScene = preload("res://scenes/game/TestHazard.tscn")

# ТЮНИНГ: сколько секунд поднимается шампунь.
const RISE_TIME: float = 11.0

var _shampoo: Area2D = null
var _time: float = 0.0
var _level: Node = null


func setup(level: Node) -> void:
	_level = level
	var director: EventDirector = level.event_director
	director.set_warning(tr("EVENT_SHAMPOO_WARN"))

	# Широкая полоса на всю ширину поля, стартует у самого низа.
	_shampoo = HAZARD_SCENE.instantiate()
	_shampoo.scale = Vector2(9.0, 1.0)
	_shampoo.position = Vector2(640, 820)
	_shampoo.z_index = 3
	level.add_child(_shampoo)


func _process(delta: float) -> void:
	if _shampoo == null:
		return

	_time += delta
	if _time >= RISE_TIME:
		_finish()
		return

	# Плавно поднимаем "уровень шампуня" вверх.
	_shampoo.position.y = lerpf(820.0, 60.0, _time / RISE_TIME)

	# После первых секунд меняем предупреждение на "поднимайся".
	if _time > 2.0:
		var director: EventDirector = _level.event_director
		director.set_warning(tr("EVENT_SHAMPOO_ACTIVE"))


func _finish() -> void:
	if is_instance_valid(_shampoo):
		_shampoo.queue_free()
	finished.emit()
