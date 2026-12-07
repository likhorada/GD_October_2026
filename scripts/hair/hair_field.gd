# =============================================================================
# HairField — контейнер всех прядей и их "база знаний".
#
# ДЛЯ НОВИЧКОВ:
# - Это просто Node2D, внутри которого лежат все HairStrand. Он следит, чтобы
#   каждая прядь качалась с одинаковым мировым временем, и умеет отвечать на
#   геометрические вопросы: "где ближайшая прядь?", "что там в стороне?".
# - Группы Godot ("hair_strand") — способ найти все узлы определённого вида.
# =============================================================================

class_name HairField
extends Node2D

# ---------------------------------------------------------------------------
# ТЮНИНГ: гравитация общего падения для вши (пиксели/сек^2).
# ---------------------------------------------------------------------------
@export var gravity: Vector2 = Vector2(0.0, 520.0)

var _sway_time: float = 0.0


func _ready() -> void:
	# Регистрируем себя в группе, чтобы вошь могла нас найти.
	add_to_group("hair_field")


func _process(delta: float) -> void:
	# Прокручиваем часы покачивания и говорим всем прядям, который сейчас час.
	# delta передаём для затухания раскачки, оставленной игроком.
	_sway_time += delta
	for strand in _get_strands():
		strand.set_sway_time(_sway_time, delta)


# Сколько всего прядей (для отладки).
func get_strand_count() -> int:
	return _get_strands().size()


# Ближайшая прядь к точке и её ближайшая точка на пряди.
# max_distance — радиус поиска. Возвращает словарь {strand, point, t, distance}.
func find_nearest(world_position: Vector2, max_distance: float = INF) -> Dictionary:
	var best: Dictionary = {}

	for strand in _get_strands():
		var candidate: Dictionary = strand.get_closest_point(world_position)
		if candidate.is_empty():
			continue
		if candidate["distance"] > max_distance:
			continue
		if best.is_empty() or candidate["distance"] < best["distance"]:
			best = candidate

	return best


# Кандидат для Space-переключения на пересечении.
# Среди соседних прядей, в радиусе radius от current_strand, выбираем такую,
# что: (1) близка к воше, (2) максимально ПЕРПЕНДИКУЛЯРНА текущей пряди
# (штраф за параллельность через модуль скалярного произведения касательных —
# параллельные пряди рядом это не пересечение, и переключаться на них не нужно).
# Возвращает словарь {strand, point, t, distance} или {} если кандидатов нет.
func find_switch_candidate(
	world_position: Vector2,
	current_strand: HairStrand,
	radius: float
) -> Dictionary:
	var own: Dictionary = current_strand.get_closest_point(world_position)
	var own_tangent: Vector2 = Vector2.DOWN
	if not own.is_empty():
		own_tangent = current_strand.get_tangent_at(own["t"])

	var best: Dictionary = {}

	for strand in _get_strands():
		if strand == current_strand:
			continue

		var candidate: Dictionary = strand.get_closest_point(world_position)
		if candidate.is_empty():
			continue

		var distance: float = candidate["distance"]
		if distance > radius:
			continue

		# parallelism = 1 для параллельных прядей, 0 для пересечения под 90°.
		var parallelism: float = absf(own_tangent.normalized().dot(strand.get_tangent_at(candidate["t"])))
		var score: float = distance + parallelism * 30.0

		if best.is_empty() or score < best["score"]:
			candidate["score"] = score
			best = candidate

	return best


# Все пряди (для внешних систем, например, расстановки событий).
func get_all_strands() -> Array[HairStrand]:
	return _get_strands()


# Список всех живых прядей из группы "hair_strand".
func _get_strands() -> Array[HairStrand]:
	var strands: Array[HairStrand] = []
	for node in get_tree().get_nodes_in_group("hair_strand"):
		if node is HairStrand and is_instance_valid(node):
			strands.append(node)
	return strands
