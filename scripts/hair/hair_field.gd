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


# Прядь в боковом направлении от текущей (для переползания A/D на пересечении).
# Сравнивает с углом max_angle_degrees: насколько направление на соседнюю
# прядь совпадает с нажатой боковой клавишей. Если прядь проходит прямо
# через точку (расстояние <= 5 px) — угол не проверяем, пересечение очевидно.
func find_next_strand(
	anchor: Vector2,
	current_strand: HairStrand,
	direction: Vector2,
	max_distance: float,
	max_angle_degrees: float
) -> Dictionary:
	var best: Dictionary = {}
	var normalized_direction: Vector2 = direction.normalized()
	var minimum_dot: float = cos(deg_to_rad(max_angle_degrees))

	for strand in _get_strands():
		if strand == current_strand:
			continue

		var candidate: Dictionary = strand.get_closest_point(anchor)
		if candidate.is_empty():
			continue

		var delta: Vector2 = candidate["point"] - anchor
		var distance: float = delta.length()
		if distance > max_distance:
			continue

		var alignment: float = 1.0
		if distance > 5.0:
			alignment = normalized_direction.dot(delta / distance)
			if alignment < minimum_dot:
				continue

		# Оценка = дистанция + штраф за угол; выбираем наименьшую.
		candidate["approach"] = distance
		candidate["alignment"] = alignment
		var score: float = distance + (1.0 - alignment) * 24.0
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
