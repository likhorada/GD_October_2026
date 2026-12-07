# =============================================================================
# PauseMenu — оверлей паузы поверх уровня (с встроенными настройками).
#
# ДЛЯ НОВИЧКОВ:
# - CanvasLayer — слой интерфейса, который рисуется поверх всего уровня.
# - process_mode = ALWAYS: узел работает даже когда игра на паузе (иначе пауза
#   заморозила бы и кнопки, и Esc).
# - Пауза ставится через SceneRouter.set_paused(true) — она замораживает
#   физику и обычный ввод, но не этот слой.
# =============================================================================

extends CanvasLayer

@onready var main_panel: VBoxContainer = %MainPanel
@onready var settings_panel: VBoxContainer = %SettingsPanel
@onready var title_label: Label = %PauseTitle
@onready var resume_button: Button = %ResumeButton
@onready var restart_button: Button = %RestartButton
@onready var settings_button: Button = %PauseSettingsButton
@onready var menu_button: Button = %PauseMenuButton
@onready var settings_title: Label = %SettingsTitle
@onready var volume_label: Label = %PauseVolumeLabel
@onready var volume_slider: HSlider = %PauseVolumeSlider
@onready var language_label: Label = %PauseLanguageLabel
@onready var ru_button: Button = %PauseRuButton
@onready var en_button: Button = %PauseEnButton
@onready var settings_back: Button = %SettingsBack

var _overlay_visible: bool = false


func _ready() -> void:
	# Работаем, даже когда игра на паузе.
	process_mode = Node.PROCESS_MODE_ALWAYS

	resume_button.pressed.connect(_on_resume)
	restart_button.pressed.connect(_on_restart)
	settings_button.pressed.connect(_on_show_settings)
	menu_button.pressed.connect(_on_menu)
	settings_back.pressed.connect(_on_hide_settings)

	volume_slider.value = Settings.master_volume
	volume_slider.value_changed.connect(func(value: float) -> void: Settings.set_master_volume(value))
	ru_button.pressed.connect(func() -> void: Settings.set_locale("ru"))
	en_button.pressed.connect(func() -> void: Settings.set_locale("en"))

	Settings.locale_changed.connect(func(_locale: String) -> void: _refresh())
	_refresh()
	visible = false


# Показать/спрятать оверлей (зовёт уровень при нажатии Esc).
func set_pause_overlay(enabled: bool) -> void:
	_overlay_visible = enabled
	visible = enabled
	if enabled:
		_on_hide_settings()  # всегда открываемся на основном меню
		_refresh()


# Все подписи по текущему языку + состояние кнопок языка.
func _refresh() -> void:
	title_label.text = tr("PAUSE_TITLE")
	resume_button.text = tr("PAUSE_RESUME")
	restart_button.text = tr("PAUSE_RESTART")
	settings_button.text = tr("PAUSE_SETTINGS")
	menu_button.text = tr("PAUSE_MENU")
	settings_title.text = tr("SETTINGS_TITLE")
	volume_label.text = tr("SETTINGS_VOLUME")
	language_label.text = tr("SETTINGS_LANGUAGE")
	ru_button.text = tr("LANG_RU")
	en_button.text = tr("LANG_EN")
	settings_back.text = tr("SETTINGS_BACK")

	ru_button.disabled = Settings.locale == "ru"
	en_button.disabled = Settings.locale == "en"


# Esc в паузе: если открыты настройки — возвращаемся к кнопкам, иначе возобновляем.
func _unhandled_input(event: InputEvent) -> void:
	if not _overlay_visible:
		return
	if event.is_action_pressed("pause"):
		if settings_panel.visible:
			_on_hide_settings()
		else:
			_on_resume()


func _on_resume() -> void:
	set_pause_overlay(false)
	SceneRouter.set_paused(false)


func _on_restart() -> void:
	set_pause_overlay(false)
	SceneRouter.set_paused(false)
	GameState.reset_run()
	SceneRouter.reload_current_scene()


func _on_menu() -> void:
	set_pause_overlay(false)
	SceneRouter.set_paused(false)
	SceneRouter.go_to_menu()


func _on_show_settings() -> void:
	main_panel.visible = false
	settings_panel.visible = true
	settings_back.grab_focus()


func _on_hide_settings() -> void:
	settings_panel.visible = false
	main_panel.visible = true
	settings_button.grab_focus()
