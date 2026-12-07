# =============================================================================
# GameOver — экран поражения (жизни закончились).
#
# ДЛЯ НОВИЧКОВ:
# - Приходит сюда уровень через GameState.run_finished(false) -> SceneRouter.
# - "Попробовать снова" сбрасывает забег (3 жизни) и заходит в уровень.
# =============================================================================

extends Control

@onready var title_label: Label = %TitleLabel
@onready var sub_label: Label = %SubLabel
@onready var retry_button: Button = %RetryButton
@onready var menu_button: Button = %MenuButton


func _ready() -> void:
	retry_button.pressed.connect(_on_retry_pressed)
	menu_button.pressed.connect(func() -> void: SceneRouter.go_to_menu())
	Settings.locale_changed.connect(func(_locale: String) -> void: _refresh())
	_refresh()
	retry_button.grab_focus()


func _refresh() -> void:
	title_label.text = tr("GAMEOVER_TITLE")
	sub_label.text = tr("GAMEOVER_SUB")
	retry_button.text = tr("GAMEOVER_RETRY")
	menu_button.text = tr("PAUSE_MENU")


func _on_retry_pressed() -> void:
	GameState.reset_run()
	SceneRouter.go_to_level()
