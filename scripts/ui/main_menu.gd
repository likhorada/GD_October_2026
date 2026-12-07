# =============================================================================
# MainMenu — экран главного меню (Control — контейнер интерфейса).
#
# ДЛЯ НОВИЧКОВ:
# - %Имя — "уникальные имена" узлов из сцены: быстрый доступ без полного пути.
# - "Начать игру" ведёт на интро, а не сразу в уровень (по ГДД).
# - Все подписи берутся из tr() — переводятся RU/EN через Settings.
# =============================================================================

extends Control

@onready var subtitle_label: Label = %Subtitle
@onready var start_button: Button = %StartButton
@onready var settings_button: Button = %SettingsButton
@onready var exit_button: Button = %ExitButton
@onready var controls_label: Label = %ControlsLabel
@onready var status_label: Label = %StatusLabel


func _ready() -> void:
	start_button.pressed.connect(_on_start_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	exit_button.pressed.connect(_on_exit_pressed)

	# В Web-версии кнопка "Выход" не нужна (браузер сам закрывает вкладку).
	exit_button.visible = not OS.has_feature("web")
	status_label.text = ""

	# При смене языка перерисовываем подписи.
	Settings.locale_changed.connect(func(_locale: String) -> void: _refresh_texts())
	_refresh_texts()

	# Фокус на Start, чтобы Enter запускал игру сразу.
	start_button.grab_focus()


# Все подписи по текущему языку.
func _refresh_texts() -> void:
	subtitle_label.text = tr("MENU_SUBTITLE")
	start_button.text = tr("MENU_START")
	settings_button.text = tr("MENU_SETTINGS")
	exit_button.text = tr("MENU_EXIT")
	controls_label.text = tr("MENU_CONTROLS")


func _on_start_pressed() -> void:
	# Новый забег (3 жизни) и путь: меню -> интро -> уровень.
	GameState.reset_run()
	SceneRouter.go_to_intro()


func _on_settings_pressed() -> void:
	SceneRouter.go_to_settings()


func _on_exit_pressed() -> void:
	if OS.has_feature("web"):
		SceneRouter.go_to_menu()
	else:
		get_tree().quit()
