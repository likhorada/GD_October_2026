# =============================================================================
# EventDirector — дирижёр игровых событий уровня.
#
# ДЛЯ НОВИЧКОВ:
# - Просто ждёт по расписанию и "включает" события одно за другим (рука,
#   гребень, шампунь). События сами показывают предупреждение, бегают и
#   наносят урон, а потом сигналом сообщают о завершении.
# - warning / warning_clear — сигналы для большой подписи-предупреждения на HUD.
# =============================================================================

class_name EventDirector
extends Node

signal warning(text: String)
signal warning_clear
signal event_started(type: String)

# ТЮНИНГ: расписание событий. delay — время от старта уровня до начала события.
var schedule: Array[Dictionary] = [
	{"type": "hand", "delay": 6.0},
	{"type": "comb", "delay": 24.0},
	{"type": "shampoo", "delay": 42.0},
]

var _level: Node = null
var _current_index: int = -1
var _elapsed: float = 0.0
var _active: Node = null


func setup(level: Node) -> void:
	_level = level


func start() -> void:
	_current_index = -1
	_elapsed = 0.0
	_active = null


# Показать предупреждение (уровень вешает его на WarningLabel).
func set_warning(text: String) -> void:
	warning.emit(text)


func _process(delta: float) -> void:
	if _level == null or _active != null:
		return

	_elapsed += delta
	if _current_index + 1 < schedule.size() and _elapsed >= schedule[_current_index + 1]["delay"]:
		_current_index += 1
		_launch(schedule[_current_index]["type"])


func _launch(type: String) -> void:
	match type:
		"hand":
			_active = load("res://scripts/events/hand_event.gd").new()
		"comb":
			_active = load("res://scripts/events/comb_event.gd").new()
		"shampoo":
			_active = load("res://scripts/events/shampoo_event.gd").new()
		_:
			return

	add_child(_active)
	_active.finished.connect(_on_event_finished)
	_active.setup(_level)
	event_started.emit(type)


func _on_event_finished() -> void:
	_active = null
	warning_clear.emit()
