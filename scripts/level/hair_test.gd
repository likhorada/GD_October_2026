# =============================================================================
# HairTest — отладочная сцена M2: поле волос + вошь + граница скальпа.
#
# ДЛЯ НОВИЧКОВ:
# - Этот скрипт стоит на корневом узле сцены scenes/dev/HairTest.tscn и
#   занимается только "сборкой теста" кодом: раскидывает пряди, края кожи,
#   ловит клавиши рестарта и обновляет подсказки.
# - Сами пряди и вша тут не нарисованы вручную — они создаются из отдельных
#   сцен: HairStrand.tscn (прядь) и Louse.tscn (вошь).
# =============================================================================

extends Node2D

# Заранее загруженные сцены: HairStrand и (по желанию) препятствие.
const HAIR_SCENE: PackedScene = preload("res://scenes/game/HairStrand.tscn")
# TODO(M4): препятствия отключены — смотрите docs/Как-расставить-препятствия.md
# const HAZARD_SCENE: PackedScene = preload("res://scenes/game/TestHazard.tscn")

@onready var _hair_field: HairField = $HairField
@onready var _louse: Louse = $Louse
@onready var _debug_label: Label = %DebugLabel
@onready var _status_label: Label = %StatusLabel
@onready var _pause_menu = $PauseMenu

var _debug_visible: bool = true


func _ready() -> void:
	# Цвет фона без настоящей текстуры (пустой canvas заливается им).
	RenderingServer.set_default_clear_color(Color(0.93, 0.81, 0.7))

	_spawn_strands()
	_spawn_scalp()
	# ПРЕПЯТСТВИЯ ВРЕМЕННО ОТКЛЮЧЕНЫ (плейсхолдеры делали уровень непроходимым).
	# Как вернуть — см. docs/Как-расставить-препятствия.md.
	# _spawn_hazards()

	_louse.set_spawn_position(Vector2(455.0, 125.0))
	# Вошь с самого начала прикреплена к волосу (не падает со старта).
	_louse.spawn_attached()
	_louse.set_debug_draw(_debug_visible)
	_louse.attached.connect(_on_louse_attached)
	_louse.detached.connect(_on_louse_detached)
	_louse.hurt.connect(_on_louse_hurt)
	_louse.died.connect(_on_louse_died)
	_louse.respawned.connect(_on_louse_respawned)

	# Конец забега (победа/поражение) ведёт на соответствующий экран.
	GameState.run_finished.connect(_on_run_finished)

	_debug_label.visible = _debug_visible
	_status_label.text = "Вошь на волосе. Вертикальный волос: W/S — ползти, A/D — раскачка. Горизонтальный: A/D — ползти. Space на пересечении — переключение, в пике — разлёт."
	_update_debug()


func _process(_delta: float) -> void:
	_update_debug()


# Клавиши на уровне: R — рестарт, F1 — отладка, F2 — победа (для проверки),
# Esc — пауза (а не выход в меню, как раньше).
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		GameState.reset_run()
		SceneRouter.reload_current_scene()
	elif event.is_action_pressed("debug_toggle"):
		_debug_visible = not _debug_visible
		_debug_label.visible = _debug_visible
		_louse.set_debug_draw(_debug_visible)
	elif event.is_action_pressed("debug_finish"):
		# Отладочная победа: в M5 её заменит настоящий GoalArea.
		GameState.finish_run(true)
	elif event.is_action_pressed("pause"):
		_toggle_pause()


# Пауза/возобновление: замораживаем игру и показываем оверлей PauseMenu.
func _toggle_pause() -> void:
	var to_pause: bool = not get_tree().paused
	SceneRouter.set_paused(to_pause)
	_pause_menu.set_pause_overlay(to_pause)


# Конец забега: показываем Victory (победа) или GameOver (поражение).
func _on_run_finished(won: bool) -> void:
	_pause_menu.set_pause_overlay(false)
	if won:
		SceneRouter.go_to_victory()
	else:
		SceneRouter.go_to_game_over()


# ---------------------------------------------------------------------------
# Расстановка прядей тестовой сцены.
# ТЮНИНГ: правьте этот массив, чтобы менять уровень без редактора.
# key      — что значит
# position — точка крепления пряди (к коже головы)
# length   — длина волоса, px
# bend     — изгиб (положительный вправо), px
# lean     — наклон у корня, px
# rotation — поворот всего волоса, градусы
# thickness — толщина линии (необязательно, по умолчанию 9)
# ---------------------------------------------------------------------------
func _spawn_strands() -> void:
	var strands: Array[Dictionary] = [
		{"position": Vector2(180, 95), "length": 540.0, "bend": 60.0, "lean": -30.0, "rotation": -3.0},
		{"position": Vector2(280, 70), "length": 610.0, "bend": -90.0, "lean": 20.0, "rotation": 2.0},
		{"position": Vector2(380, 105), "length": 500.0, "bend": 110.0, "lean": -10.0, "rotation": -2.0},
		{"position": Vector2(480, 85), "length": 620.0, "bend": -70.0, "lean": 30.0, "rotation": 3.0},
		{"position": Vector2(580, 120), "length": 470.0, "bend": 80.0, "lean": -20.0, "rotation": -1.0},
		{"position": Vector2(680, 75), "length": 590.0, "bend": -110.0, "lean": 15.0, "rotation": 2.0},
		{"position": Vector2(780, 100), "length": 530.0, "bend": 95.0, "lean": -25.0, "rotation": -2.0},
		{"position": Vector2(880, 80), "length": 630.0, "bend": -60.0, "lean": 25.0, "rotation": 3.0},
		{"position": Vector2(980, 115), "length": 480.0, "bend": 120.0, "lean": -15.0, "rotation": -2.0},
		{"position": Vector2(1080, 90), "length": 560.0, "bend": -85.0, "lean": 20.0, "rotation": 2.0},
		{"position": Vector2(1180, 110), "length": 510.0, "bend": 75.0, "lean": -20.0, "rotation": -1.0},
		{"position": Vector2(240, 300), "length": 840.0, "bend": 25.0, "lean": 0.0, "rotation": -80.0, "thickness": 12.0},
		{"position": Vector2(340, 470), "length": 760.0, "bend": -20.0, "lean": 0.0, "rotation": -100.0, "thickness": 12.0},
	]

	for index in range(strands.size()):
		var data: Dictionary = strands[index]
		var strand: HairStrand = HAIR_SCENE.instantiate() as HairStrand
		strand.name = "Strand_%02d" % index
		strand.position = data["position"]
		strand.strand_length = data["length"]
		strand.bend = data["bend"]
		strand.lean = data["lean"]
		strand.rotation = deg_to_rad(data["rotation"])
		strand.thickness = data.get("thickness", 9.0)
		strand.sway_amplitude = 7.0 + float(index % 4) * 2.5
		strand.sway_phase = float(index) * 0.7
		strand.sway_waves = 1.0 + float(index % 2) * 0.35
		_hair_field.add_child(strand)


# Граница кожи головы: тёмная полоса сверху + светлая кромка, из которой
# растут волосы. Чисто визуальный placeholder для M2.
func _spawn_scalp() -> void:
	var band: Polygon2D = Polygon2D.new()
	band.name = "ScalpBand"
	band.z_index = -6
	# Прямоугольник: от x=-200 до x=1480 (шире экрана), от y=-200 до y=120
	# (все корни прядей оказываются на "коже", граница — на кромке).
	band.polygon = PackedVector2Array([
		Vector2(-200, -200), Vector2(1480, -200),
		Vector2(1480, 120), Vector2(-200, 120),
	])
	band.color = Color(0.44, 0.26, 0.17, 1.0)
	add_child(band)

	var edge: Line2D = Line2D.new()
	edge.name = "ScalpEdge"
	edge.z_index = -6
	edge.width = 3.0
	edge.default_color = Color(0.2, 0.1, 0.07, 1.0)
	edge.points = PackedVector2Array([Vector2(-200, 122), Vector2(1480, 122)])
	add_child(edge)


# ---------------------------------------------------------------------------
# Плейсхолдеры препятствий ОТКЛЮЧЕНЫ, код сохранён для M4.
# ПРИМЕР РАССТАНОВКИ (вручную и кодом) — в docs/Как-расставить-препятствия.md.
# ---------------------------------------------------------------------------
# func _spawn_hazards() -> void:
# 	var hazards: Array[Dictionary] = [
# 		{"position": Vector2(360, 430), "rotation": 0.0},
# 		{"position": Vector2(880, 505), "rotation": 8.0},
# 		{"position": Vector2(1080, 380), "rotation": -6.0},
# 		{"position": Vector2(700, 370), "rotation": -80.0},
# 		{"position": Vector2(620, 430), "rotation": -99.0},
# 	]
#
# 	for data in hazards:
# 		var hazard: Area2D = HAZARD_SCENE.instantiate() as Area2D
# 		hazard.position = data["position"]
# 		hazard.rotation = deg_to_rad(data["rotation"])
# 		add_child(hazard)


func _update_debug() -> void:
	if not _debug_visible:
		return
	_debug_label.text = "M2: HAIR TEST\n%s\nF1 — отладка, R — рестарт, Esc — меню" % _louse.get_debug_text()


func _on_louse_attached(strand: HairStrand, strand_t: float) -> void:
	_status_label.text = "Захват: %s, t=%.2f. Space на пересечении — переключение, в пике раскачки — разлёт." % [strand.name, strand_t]


func _on_louse_detached() -> void:
	_status_label.text = "В полёте. Space рядом с волосом — снова зацепиться."


func _on_louse_hurt() -> void:
	_status_label.text = "Урон! Жизней осталось: %d/%d." % [GameState.lives, GameState.MAX_LIVES]


func _on_louse_died() -> void:
	_status_label.text = "Вошь погибла. R — начать тест заново."


func _on_louse_respawned() -> void:
	_status_label.text = "Возрождение на последнем безопасном волосе. Жизни: %d/%d." % [
		GameState.lives,
		GameState.MAX_LIVES,
	]
