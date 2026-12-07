# =============================================================================
# HUD — интерфейс поверх уровня: жизни и подсказка паузы.
#
# ДЛЯ НОВИЧКОВ:
# - Подписываемся на сигнал GameState.lives_changed — так HUD всегда показывает
#   актуальные жизни, независимо от того, кто их изменил.
# =============================================================================

extends CanvasLayer

@onready var lives_label: Label = %LivesLabel
@onready var hint_label: Label = %HintLabel


func _ready() -> void:
	GameState.lives_changed.connect(_on_lives_changed)
	Settings.locale_changed.connect(func(_locale: String) -> void: _refresh())
	_refresh()


# Перерисовка при смене языка.
func _refresh() -> void:
	hint_label.text = tr("HUD_HINT")
	_on_lives_changed(GameState.lives, GameState.MAX_LIVES)


func _on_lives_changed(lives: int, max_lives: int) -> void:
	lives_label.text = tr("HUD_LIVES") % [lives, max_lives]
