# =============================================================================
# SceneRouter — автозагружаемый одиночка (autoload) для переходов между сценами.
#
# ДЛЯ НОВИЧКОВ:
# - В Godot "сцена" = объединённый набор узлов из файла .tscn. Переходом
#   называется замена текущего дерева узлов на другое.
# - Плюс единого места: все "переходы" живут здесь, в одном файле.
# =============================================================================

extends Node

const MAIN_MENU_PATH: String = "res://scenes/ui/MainMenu.tscn"


# Переход на сцену по пути (с проверкой, что файл существует).
func change_scene(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_error("Scene does not exist: %s" % path)
		return

	get_tree().paused = false
	var error: Error = get_tree().change_scene_to_file(path)
	if error != OK:
		push_error("Could not change scene to %s (error %d)." % [path, error])


# Перезапуск текущей сцены (кнопка R на тестовом уровне).
func reload_current_scene() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func go_to_menu() -> void:
	change_scene(MAIN_MENU_PATH)
