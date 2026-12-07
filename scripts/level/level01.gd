# =============================================================================
# Level01 — первый длинный уровень с тремя событиями (M4).
#
# По ГДД уровень проходит: затылок -> рука (чешет) -> гребень -> шампунь ->
# линия роста волос. Здесь это одно поле волос, по которому вша идёт слева
# направо до финиша (GoalArea). По пути:
#   - EventDirector запускает три события (рука / гребень / шампунь);
#   - чекпоинты восстанавливают жизни и точку возрождения;
#   - аптечки лежат вне основного пути;
#   - NPC-вши суетятся и попадают под ловушки.
#
# ДЛЯ НОВИЧКОВ:
# - Всё "собирается" кодом в _ready из маленьких сцен-заготовок. Это удобно
#   для балансировки: массивы внизу файла — ваш "редактор уровня".
# =============================================================================

extends Node2D

const HAIR_SCENE: PackedScene = preload("res://scenes/game/HairStrand.tscn")
const HAZARD_SCENE: PackedScene = preload("res://scenes/game/TestHazard.tscn")
const MEDKIT_SCENE: PackedScene = preload("res://scenes/game/Medkit.tscn")
const CHECKPOINT_SCENE: PackedScene = preload("res://scenes/game/Checkpoint.tscn")
const GOAL_SCENE: PackedScene = preload("res://scenes/game/GoalArea.tscn")
const NPC_SCENE: PackedScene = preload("res://scenes/game/NpcLouse.tscn")

@onready var hair_field: HairField = $HairField
@onready var _louse: Louse = $Louse
@onready var _debug_label: Label = %DebugLabel
@onready var _status_label: Label = %StatusLabel
@onready var _warning_label: Label = %WarningLabel
@onready var _pause_menu = $PauseMenu
@onready var event_director: EventDirector = $EventDirector

var _debug_visible: bool = true


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.93, 0.81, 0.7))

	_spawn_strands()
	_spawn_scalp()
	_spawn_hazards()
	_spawn_checkpoints()
	_spawn_medkits()
	_spawn_goal()
	_spawn_npcs()

	_louse.set_spawn_position(Vector2(140.0, 125.0))
	_louse.spawn_attached()
	_louse.set_debug_draw(_debug_visible)
	_louse.attached.connect(_on_louse_attached)
	_louse.detached.connect(_on_louse_detached)
	_louse.hurt.connect(_on_louse_hurt)
	_louse.respawned.connect(_on_louse_respawned)

	GameState.run_finished.connect(_on_run_finished)

	# Дирижёр событий: предупреждения на HUD, запуск рука/гребень/шампунь.
	event_director.setup(self)
	event_director.warning.connect(_on_event_warning)
	event_director.warning_clear.connect(_on_event_warning_clear)
	event_director.start()

	_debug_label.visible = _debug_visible
	_status_label.text = "Доберись до линии роста волос (флажок GOAL справа). Space на пересечении — переключение, в пике раскачки — разлёт."
	_update_debug()


func _process(_delta: float) -> void:
	_update_debug()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		GameState.reset_run()
		SceneRouter.reload_current_scene()
	elif event.is_action_pressed("debug_toggle"):
		_debug_visible = not _debug_visible
		_debug_label.visible = _debug_visible
		_louse.set_debug_draw(_debug_visible)
	elif event.is_action_pressed("pause"):
		_toggle_pause()


func _toggle_pause() -> void:
	var to_pause: bool = not get_tree().paused
	SceneRouter.set_paused(to_pause)
	_pause_menu.set_pause_overlay(to_pause)


func _on_run_finished(won: bool) -> void:
	_pause_menu.set_pause_overlay(false)
	if won:
		SceneRouter.go_to_victory()
	else:
		SceneRouter.go_to_game_over()


# --- Предупреждения событий (большая надпись на HUD) ---
func _on_event_warning(text: String) -> void:
	_warning_label.text = text
	_warning_label.visible = true


func _on_event_warning_clear() -> void:
	_warning_label.text = ""
	_warning_label.visible = false


# ---------------------------------------------------------------------------
# Расстановка прядей уровня.
# ТЮНИНГ: правьте массив, чтобы менять уровень без редактора. Поля те же,
# что и в HairTest: position, length, bend, lean, rotation, thickness.
# ---------------------------------------------------------------------------
func _spawn_strands() -> void:
	var strands: Array[Dictionary] = []

	# Вертикальные пряди слева направо (основная "дорога").
	for index in 10:
		var x: float = 120.0 + index * 104.0
		strands.append({
			"position": Vector2(x, 95.0 + float(index % 3) * 15.0),
			"length": 520.0 + float(index % 3) * 60.0,
			"bend": 80.0 * (1.0 if index % 2 == 0 else -1.0),
			"lean": 20.0 * (1.0 if index % 2 == 1 else -1.0),
			"rotation": 2.0 if index % 2 == 0 else -2.0,
		})

	# Две "горизонтальные" перекладины-мосты между вертикальными прядями.
	strands.append({"position": Vector2(200, 300), "length": 760.0, "bend": 25.0, "lean": 0.0, "rotation": -80.0, "thickness": 12.0})
	strands.append({"position": Vector2(300, 470), "length": 700.0, "bend": -20.0, "lean": 0.0, "rotation": -100.0, "thickness": 12.0})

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
		hair_field.add_child(strand)


# Граница скальпа (как в HairTest): полоса-кожа + кромка у корней.
func _spawn_scalp() -> void:
	var band: Polygon2D = Polygon2D.new()
	band.name = "ScalpBand"
	band.z_index = -6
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


# Статические препятствия (события добавляют свои динамически).
# ТЮНИНГ: массив позиций и поворотов.
func _spawn_hazards() -> void:
	var hazards: Array[Dictionary] = [
		{"position": Vector2(500, 430), "rotation": 0.0},
		{"position": Vector2(760, 470), "rotation": -80.0},
		{"position": Vector2(1000, 420), "rotation": 6.0},
	]
	for data in hazards:
		var hazard: Area2D = HAZARD_SCENE.instantiate() as Area2D
		hazard.position = data["position"]
		hazard.rotation = deg_to_rad(data["rotation"])
		add_child(hazard)


# Чекпоинты: при касании — новая точка возрождения с полными жизнями.
func _spawn_checkpoints() -> void:
	for x in [400.0, 780.0]:
		var checkpoint: Area2D = CHECKPOINT_SCENE.instantiate() as Area2D
		checkpoint.position = Vector2(x, 300)
		add_child(checkpoint)


# Аптечки вне основного пути (высоко у корней).
func _spawn_medkits() -> void:
	for pos in [Vector2(300, 170), Vector2(640, 190), Vector2(980, 160)]:
		var medkit: Area2D = MEDKIT_SCENE.instantiate() as Area2D
		medkit.position = pos
		add_child(medkit)


# Финиш справа — линия роста волос.
func _spawn_goal() -> void:
	var goal: Area2D = GOAL_SCENE.instantiate() as Area2D
	goal.position = Vector2(1180, 300)
	add_child(goal)


# NPC-вши: суетятся по полю, попадают под ловушки.
func _spawn_npcs() -> void:
	for pos in [Vector2(320, 420), Vector2(820, 470)]:
		var npc = NPC_SCENE.instantiate()
		npc.position = pos
		add_child(npc)
		npc.setup(hair_field)


# Отладка: состояние вши и событий.
func _update_debug() -> void:
	if not _debug_visible:
		return
	_debug_label.text = "M4: LEVEL 01\n%s\nF1 — отладка, R — рестарт, Esc — пауза" % _louse.get_debug_text()


func _on_louse_attached(strand: HairStrand, strand_t: float) -> void:
	_status_label.text = "Захват: %s, t=%.2f. Держись за волосы и доберись до GOAL." % [strand.name, strand_t]


func _on_louse_detached() -> void:
	_status_label.text = "В полёте. Space рядом с волосом — снова зацепиться."


func _on_louse_hurt() -> void:
	_status_label.text = "Урон! Жизней осталось: %d/%d." % [GameState.lives, GameState.MAX_LIVES]


func _on_louse_respawned() -> void:
	_status_label.text = "Возрождение. Жизни: %d/%d." % [GameState.lives, GameState.MAX_LIVES]
