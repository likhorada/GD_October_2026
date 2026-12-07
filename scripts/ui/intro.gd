# =============================================================================
# Intro — чёрный экран с цитатой из ГДД и пропуском.
#
# ДЛЯ НОВИЧКОВ:
# - Control — UI-узел; VBoxContainer раскладывает детей в столбик.
# - tr("КЛЮЧ") — перевод строки по текущему языку (см. lang/translations.csv).
# - Сигнал Settings.locale_changed позволяет перерисовать текст при смене языка.
# =============================================================================

extends Control

@onready var quote_label: Label = %QuoteLabel
@onready var skip_button: Button = %SkipButton

# Защита от двойного срабатывания (Enter + кнопка одновременно).
var _skipped: bool = false


func _ready() -> void:
	skip_button.pressed.connect(_skip)
	# При смене языка перерисовываем текст.
	Settings.locale_changed.connect(func(_locale: String) -> void: _refresh())
	_refresh()
	skip_button.grab_focus()


# Обновляем видимые надписи по текущему языку.
func _refresh() -> void:
	quote_label.text = tr("INTRO_QUOTE")
	skip_button.text = tr("INTRO_SKIP")


# Пропуск интро клавишами (Enter / Space / Esc).
func _unhandled_input(event: InputEvent) -> void:
	if _skipped:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("grab") or event.is_action_pressed("pause"):
		_skip()


# Переход на уровень. Результаты забега уже сброшены в главном меню.
func _skip() -> void:
	if _skipped:
		return
	_skipped = true
	SceneRouter.go_to_level()
