# =============================================================================
# SettingsMenu — экран настроек (громкость + язык).
#
# ДЛЯ НОВИЧКОВ:
# - HSlider — ползунок от 0 до 1. Значение сразу пишется в Settings, который
#   сам сохраняет его в user://settings.cfg (переживает перезапуск).
# - disabled на кнопке языка = "текущий язык" (заблокирована).
# =============================================================================

extends Control

@onready var title_label: Label = %TitleLabel
@onready var volume_label: Label = %VolumeLabel
@onready var volume_slider: HSlider = %VolumeSlider
@onready var language_label: Label = %LanguageLabel
@onready var ru_button: Button = %RuButton
@onready var en_button: Button = %EnButton
@onready var back_button: Button = %BackButton


func _ready() -> void:
	# Ползунок показывает текущую громкость и сразу её меняет при движении.
	volume_slider.value = Settings.master_volume
	volume_slider.value_changed.connect(_on_volume_changed)
	ru_button.pressed.connect(func() -> void: Settings.set_locale("ru"))
	en_button.pressed.connect(func() -> void: Settings.set_locale("en"))
	back_button.pressed.connect(_on_back_pressed)

	Settings.locale_changed.connect(func(_locale: String) -> void: _refresh())
	_refresh()
	back_button.grab_focus()


# Обновляем все подписи и состояние кнопок языка.
func _refresh() -> void:
	title_label.text = tr("SETTINGS_TITLE")
	volume_label.text = tr("SETTINGS_VOLUME")
	language_label.text = tr("SETTINGS_LANGUAGE")
	ru_button.text = tr("LANG_RU")
	en_button.text = tr("LANG_EN")
	back_button.text = tr("SETTINGS_BACK")

	# Активный язык не нажимается (кнопка "выключена").
	ru_button.disabled = Settings.locale == "ru"
	en_button.disabled = Settings.locale == "en"


func _on_volume_changed(value: float) -> void:
	Settings.set_master_volume(value)


func _on_back_pressed() -> void:
	SceneRouter.go_to_menu()
