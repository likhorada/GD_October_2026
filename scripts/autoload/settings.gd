# =============================================================================
# Settings — автозагружаемый одиночка (autoload), хранит настройки игрока.
#
# ДЛЯ НОВИЧКОВ:
# - Autoload = скрипт, который Godot создаёт ДО любой сцены и доступен везде
#   по имени (например, Settings.master_volume). Это удобный общий "ящик".
# - Настройки сохраняются в файл игрового пользователя: user://settings.cfg
#   (на месте Godot сам подставляет папку пользователя/проекта).
# =============================================================================

extends Node

# Сигналы — "события", на которые можно подписаться из любого скрипта.
signal master_volume_changed(value: float)
signal locale_changed(locale: String)

# ТЮНИНГ: язык по умолчанию и громкость по умолчанию (0..1).
const SETTINGS_PATH: String = "user://settings.cfg"
const DEFAULT_MASTER_VOLUME: float = 0.8
const DEFAULT_LOCALE: String = "ru"
const SUPPORTED_LOCALES: PackedStringArray = ["ru", "en"]

# Пути к готовым переводам (их генерирует импортёр lang/translations.csv).
const TRANSLATION_FILES: Dictionary = {
	"ru": "res://lang/translations.ru.translation",
	"en": "res://lang/translations.en.translation",
}

var master_volume: float = DEFAULT_MASTER_VOLUME
var locale: String = DEFAULT_LOCALE


func _ready() -> void:
	# Загружаем переводы RU/EN в TranslationServer, затем читаем настройки.
	_register_translations()
	load_settings()


# Регистрирует все готовые переводы. Можно заменить на автоматическую
# генерацию из CSV, если в проекте станет много языков.
func _register_translations() -> void:
	for lang: String in TRANSLATION_FILES:
		var path: String = TRANSLATION_FILES[lang]
		if not ResourceLoader.exists(path):
			push_warning("Missing translation file: %s" % path)
			continue
		var translation: Translation = load(path) as Translation
		if translation != null:
			TranslationServer.add_translation(translation)


# Чтение настроек из файла (или значения по умолчанию, если файла нет).
func load_settings() -> void:
	var config: ConfigFile = ConfigFile.new()
	var error: Error = config.load(SETTINGS_PATH)

	if error == OK:
		master_volume = clampf(
			float(config.get_value("audio", "master_volume", DEFAULT_MASTER_VOLUME)),
			0.0,
			1.0
		)
		locale = str(config.get_value("general", "locale", DEFAULT_LOCALE))

	# Если в файле лежит неподдерживаемый язык — откатываемся на русский.
	if locale not in SUPPORTED_LOCALES:
		locale = DEFAULT_LOCALE

	apply_master_volume()
	apply_locale()
	master_volume_changed.emit(master_volume)


# Запись настроек в файл (вызывается после каждого изменения).
func save_settings() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("audio", "master_volume", master_volume)
	config.set_value("general", "locale", locale)

	var error: Error = config.save(SETTINGS_PATH)
	if error != OK:
		push_warning("Could not save settings to %s (error %d)." % [SETTINGS_PATH, error])


# Публичные сеттеры: меняют значение, применяют и сохраняют.
func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	apply_master_volume()
	master_volume_changed.emit(master_volume)
	save_settings()


func set_locale(new_locale: String) -> void:
	if new_locale not in SUPPORTED_LOCALES:
		return

	locale = new_locale
	apply_locale()
	locale_changed.emit(locale)
	save_settings()


# Применяет громкость к звуковому мастер-шине (в децибелах).
func apply_master_volume() -> void:
	var master_bus: int = AudioServer.get_bus_index("Master")
	if master_bus < 0:
		return

	AudioServer.set_bus_mute(master_bus, master_volume <= 0.001)
	AudioServer.set_bus_volume_db(master_bus, linear_to_db(maxf(master_volume, 0.001)))


# Сообщает языковому серверу Godot, какой язык перевода использовать.
func apply_locale() -> void:
	TranslationServer.set_locale(locale)
