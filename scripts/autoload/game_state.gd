# =============================================================================
# GameState — автозагружаемый одиночка (autoload), "протокол" одного забега.
#
# ДЛЯ НОВИЧКОВ:
# - Хранит то, что переживает смену сцен: жизни, чекпоинт, пакет уровня.
#   Например, когда вошь умирает и сцена перезагружается, жизни уже здесь.
# - MAX_LIVES — сколько жизней даётся на старт (и после чекпоинта, см. M4).
# =============================================================================

extends Node

# Сигналы для UI (HUD нарисует по ним полоску жизни и т.д.).
signal lives_changed(lives: int, max_lives: int)
signal run_started()
signal run_finished(won: bool)
signal checkpoint_changed(checkpoint_id: String)

# ТЮНИНГ: количество жизней в забеге.
const MAX_LIVES: int = 3

var lives: int = MAX_LIVES
var checkpoint_id: String = ""
var checkpoint_position: Vector2 = Vector2.ZERO
var current_level: PackedScene = null
var medkits_collected: int = 0


# Старт нового забега / рестарт: сбрасываем всё.
func reset_run() -> void:
	lives = MAX_LIVES
	checkpoint_id = ""
	checkpoint_position = Vector2.ZERO
	medkits_collected = 0
	lives_changed.emit(lives, MAX_LIVES)
	run_started.emit()


# Установка чекпоинта (в M4 события будут ставить их перед опасностями).
func set_checkpoint(id: String, position: Vector2) -> void:
	checkpoint_id = id
	checkpoint_position = position
	checkpoint_changed.emit(checkpoint_id)


# Урон. Возвращает true, если жизни закончились (смерть забега).
func damage(amount: int = 1) -> bool:
	if lives <= 0:
		return true

	lives = clampi(lives - amount, 0, MAX_LIVES)
	lives_changed.emit(lives, MAX_LIVES)

	if lives == 0:
		run_finished.emit(false)
		return true

	return false


# Полное восстановление жизней (по ГДД: после смерти — откат к чекпоинту,
# жизни восстанавливаются до 3).
func restore_lives() -> void:
	lives = MAX_LIVES
	lives_changed.emit(lives, MAX_LIVES)


# Аптечка: лечение + счётчик собранных (для статистики).
func heal(amount: int = 1) -> bool:
	if lives >= MAX_LIVES:
		return false

	lives = clampi(lives + amount, 0, MAX_LIVES)
	medkits_collected += 1
	lives_changed.emit(lives, MAX_LIVES)
	return true


# Принудительное завершение забега с результатом (победа/поражение).
func finish_run(won: bool) -> void:
	run_finished.emit(won)
