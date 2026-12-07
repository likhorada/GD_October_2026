# =============================================================================
# CombEvent — событие "гребень вычёсывает волосы".
#
# По ГДД: гребень опускается к коже, собирает волосы в пучок, а вошь должна
# закрепиться в середине пучка или спуститься ниже. Мы делаем это так:
#   1) широкая опасная полоса (гребень) спускается сверху;
#   2) затем пряди "стягиваются" к центру (пучок), а по краям пучка появляются
#      две опасные зоны — безопасно только в середине.
#
# ДЛЯ НОВИЧКОВ:
# - Меняем bend/lean у прядей и зовём regenerate_shape(), чтобы форма обновилась.
# - Запоминаем исходные изгибы, чтобы после события вернуть волосы на место.
# =============================================================================

extends Node

signal finished

const HAZARD_SCENE: PackedScene = preload("res://scenes/game/TestHazard.tscn")

# ТЮНИНГ: тайминги фаз и скорость гребня.
const DESCEND_TIME: float = 4.0
const BUNCH_TIME: float = 6.0
const COMB_DROP_SPEED: float = 130.0

var _level: Node = null
var _comb: Area2D = null
var _edge_bars: Array[Area2D] = []
var _phase: String = "descend"
var _phase_time: float = 0.0
var _original_shape: Dictionary = {}


func setup(level: Node) -> void:
	_level = level
	var director: EventDirector = level.event_director
	director.set_warning(tr("EVENT_COMB_WARN"))

	# Широкая полоса гребня, спускается сверху (масштаб X растягивает зону).
	_comb = HAZARD_SCENE.instantiate()
	_comb.scale = Vector2(4.0, 1.0)
	_comb.position = Vector2(640, -60)
	_comb.z_index = 3
	level.add_child(_comb)

	# Запоминаем исходные изгибы прядей, чтобы вернуть их после события.
	for strand: HairStrand in level.hair_field.get_all_strands():
		_original_shape[strand] = {"bend": strand.bend, "lean": strand.lean}


func _process(delta: float) -> void:
	_phase_time += delta

	match _phase:
		"descend":
			# Гребень опускается до середины поля.
			_comb.position.y = move_toward(_comb.position.y, 460.0, COMB_DROP_SPEED * delta)
			if _phase_time >= DESCEND_TIME:
				_phase = "bunch"
				_phase_time = 0.0
				_make_bunch()
				var director: EventDirector = _level.event_director
				director.set_warning(tr("EVENT_COMB_ACTIVE"))

		"bunch":
			# Прядя стягиваются к центру (пучок).
			for strand: HairStrand in _original_shape:
				var target_lean: float = (640.0 - strand.position.x) * 0.08
				strand.lean = lerpf(strand.lean, target_lean, 4.0 * delta)
				strand.regenerate_shape()
			if _phase_time >= BUNCH_TIME:
				_finish()


# Две вертикальные опасные зоны по краям пучка; середина — безопасна.
func _make_bunch() -> void:
	for x in [560.0, 720.0]:
		var bar: Area2D = HAZARD_SCENE.instantiate()
		bar.rotation = PI / 2.0
		bar.scale = Vector2(2.6, 1.0)
		bar.position = Vector2(x, 330)
		_level.add_child(bar)
		_edge_bars.append(bar)


func _finish() -> void:
	if is_instance_valid(_comb):
		_comb.queue_free()
	for bar in _edge_bars:
		bar.queue_free()
	_edge_bars.clear()

	# Возвращаем волосам исходную форму.
	for strand: HairStrand in _original_shape:
		strand.bend = _original_shape[strand]["bend"]
		strand.lean = _original_shape[strand]["lean"]
		strand.regenerate_shape()

	finished.emit()
