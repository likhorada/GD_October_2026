# =============================================================================
# SceneRouter — автозагружаемый одиночка (autoload) для переходов между сценами.
#
# ДЛЯ НОВИЧКОВ:
# - В Godot "сцена" = объединённый набор узлов из файла .tscn. Переходом
#   называется замена текущего дерева узлов на другое.
# - Все "переходы" и управление паузой живут здесь, в одном месте.
# =============================================================================

extends Node

# Константы-пути: поменяете сцену — поправите только здесь.
const MAIN_MENU_PATH: String = "res://scenes/ui/MainMenu.tscn"
const INTRO_PATH: String = "res://scenes/ui/Intro.tscn"
const SETTINGS_PATH: String = "res://scenes/ui/SettingsMenu.tscn"
const LEVEL_PATH: String = "res://scenes/level/Level01.tscn"
const GAME_OVER_PATH: String = "res://scenes/ui/GameOver.tscn"
const VICTORY_PATH: String = "res://scenes/ui/Victory.tscn"


# Переход на сцену по пути (с проверкой, что файл существует).
func change_scene(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_error("Scene does not exist: %s" % path)
		return

	get_tree().paused = false
	var error: Error = get_tree().change_scene_to_file(path)
	if error != OK:
		push_error("Could not change scene to %s (error %d)." % [path, error])


# Пауза/возобновление всей игры. Пауза замораживает физику и обработку ввода,
# поэтому меню паузы должно иметь process_mode = ALWAYS.
func set_paused(paused: bool) -> void:
	get_tree().paused = paused


# Перезапуск текущей сцены (кнопка R на тестовом уровне).
func reload_current_scene() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func go_to_menu() -> void:
	change_scene(MAIN_MENU_PATH)


func go_to_intro() -> void:
	change_scene(INTRO_PATH)


func go_to_settings() -> void:
	change_scene(SETTINGS_PATH)


func go_to_level() -> void:
	change_scene(LEVEL_PATH)


func go_to_game_over() -> void:
	change_scene(GAME_OVER_PATH)


func go_to_victory() -> void:
	change_scene(VICTORY_PATH)
