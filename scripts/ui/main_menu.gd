# =============================================================================
# MainMenu — экран главного меню (Control — контейнер интерфейса).
#
# ДЛЯ НОВИЧКОВ:
# - Control — базовый тип UI-узлов (кнопки, подписи, панели). Здесь мы
#   подписываемся на нажатия кнопок и переводим игру в нужную сцену.
# - %Имя — это "уникальные имена" (unique name): быстрый способ сослаться на
#   узел из сцены без знания его полного пути.
# =============================================================================

extends Control

@onready var start_button: Button = %StartButton
@onready var settings_button: Button = %SettingsButton
@onready var exit_button: Button = %ExitButton
@onready var status_label: Label = %StatusLabel


func _ready() -> void:
	# Подключаем обработчики кнопок (сигнал pressed стреляет при нажатии).
	start_button.pressed.connect(_on_start_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	exit_button.pressed.connect(_on_exit_pressed)

	# В Web-версии кнопка "Выход" не нужна (браузер сам закрывает вкладку).
	exit_button.visible = not OS.has_feature("web")
	status_label.text = ""

	# Фокус на Start, чтобы Enter запускал игру сразу.
	start_button.grab_focus()


func _on_start_pressed() -> void:
	# Новый забег (жизни 3/3) и переход в тестовую сцену.
	GameState.reset_run()
	SceneRouter.change_scene("res://scenes/dev/HairTest.tscn")


func _on_settings_pressed() -> void:
	status_label.text = "Настройки будут добавлены в итерации M3."


func _on_exit_pressed() -> void:
	if OS.has_feature("web"):
		SceneRouter.go_to_menu()
	else:
		get_tree().quit()
