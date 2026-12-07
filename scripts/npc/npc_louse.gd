# =============================================================================
# NpcLouse — NPC-вошь: беспорядочно ползает по волосам.
#
# По ГДД: NPC-вши бегают, суетятся и попадают под ловушки. Здесь — простая
# заглушка: вошь выбирает случайную прядь, ползёт к случайной точке, ждёт,
# берёт новую прядь. Если её задел гребень/рука/шампунь — прячется на 3 с
# и появляется снова (имитация "попал в ловушку").
#
# ДЛЯ НОВИЧКОВ:
# - StaticBody2D с коллизией, чтобы зоны препятствий (Area2D) замечали NPC
#   через сигнал body_entered.
# =============================================================================

extends StaticBody2D

@onready var _sprite: Sprite2D = $Sprite2D

# ТЮНИНГ: скорость ползания NPC.
const CRAWL_SPEED: float = 70.0

var _field: HairField = null
var _strand: HairStrand = null
var _t: float = 0.0
var _target_t: float = 0.0
var _wait_timer: float = 0.0
var _respawn_timer: float = 0.0
var _hidden: bool = false


func setup(field: HairField) -> void:
	_field = field
	_pick_new_strand()
	rotation = PI / 2.0


func _process(delta: float) -> void:
	if _hidden:
		# Спряталась после "ловушки" — ждём и появляемся на другой пряди.
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_hidden = false
			_sprite.visible = true
			_pick_new_strand()
		return

	if _strand == null or not is_instance_valid(_strand):
		_pick_new_strand()
		return

	if _wait_timer > 0.0:
		_wait_timer -= delta
		return

	# Ползём к целевой точке (t растёт/убывает к _target_t).
	var direction: float = signf(_target_t - _t)
	_t += direction * (CRAWL_SPEED / maxf(_strand.strand_length, 1.0)) * delta
	_t = clampf(_t, 0.05, 0.95)

	if absf(_target_t - _t) < 0.01:
		_wait_timer = randf_range(0.4, 1.4)
		_pick_new_strand()

	global_position = _strand.get_point_at(_t)
	rotation = _strand.get_tangent_at(_t).angle()


# Выбор новой случайной пряди и цели движения.
func _pick_new_strand() -> void:
	if _field == null:
		return

	var strands: Array[HairStrand] = _field.get_all_strands()
	if strands.is_empty():
		return

	var choice: HairStrand = strands[randi() % strands.size()]
	# Не стоять на месте: если выпала та же прядь, берём соседнюю.
	if _strand != null and choice == _strand and strands.size() > 1:
		choice = strands[(strands.find(_strand) + 1) % strands.size()]

	_strand = choice
	var closest: Dictionary = _strand.get_closest_point(global_position)
	_t = clampf(closest.get("t", 0.5), 0.05, 0.95)
	_target_t = randf_range(0.1, 0.9)
	if absf(_target_t - _t) < 0.05:
		_target_t = 0.9 if _t < 0.5 else 0.1


# Зовёт TestHazard, когда NPC попала в зону препятствия.
func on_hazard_hit() -> void:
	_hidden = true
	_sprite.visible = false
	_respawn_timer = 3.0
