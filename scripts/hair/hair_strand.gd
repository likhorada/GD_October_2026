# =============================================================================
# HairStrand (прядь волоса) — одна волосинка.
#
# ДЛЯ НОВИЧКОВ:
# - Узел Node2D — точка со склонением/поворотом на сцене. Прядь строится из
#   точек Line2D (линия) внутри этого узла.
# - Прядь параметризована t от 0..1: t=0 — корень (крепится к коже головы),
#   t=1 — кончик. Всё, что возвращает "точку на пряди", принимает t.
# - Покачивание (sway) — просто синусоида, прибавляемая к координате X точек.
#   Чем ближе к кончику, тем больше размах: множитель t*t.
# - Игрок может РАСКАЧИВАТЬ прядь нажатием A/D в такт: сила раскачки из Louse
#   приходит сюда через set_player_swing() и добавляется к обычному покачиванию.
# =============================================================================

class_name HairStrand
extends Node2D

# ---------------------------------------------------------------------------
# ТЮНИНГ: меняйте в Inspector, не трогая код.
# ---------------------------------------------------------------------------

@export_group("Shape")
# Длина пряди в пикселях (по оси Y локальных координат).
@export var strand_length: float = 480.0
# Толщина линии волоса.
@export var thickness: float = 10.0
# Изгиб пряди (отклонение X на кончике, больше = сильнее гнута).
@export var bend: float = 50.0
# Наклон в основании (линейное смещение X).
@export var lean: float = 0.0
# Сколько сегментов у линии (больше = плавнее, дороже).
@export var segments: int = 24
# Лёгкая "волна" вдоль пряди (заглушка для живости).
@export var wiggle: float = 6.0
@export var wiggle_waves: float = 2.0

@export_group("Sway")
# Амплитуда фонового (автоматического) покачивания, пиксели.
@export var sway_amplitude: float = 14.0
# Скорость фонового покачивания.
@export var sway_speed: float = 1.1
# Сдвиг фазы (чтобы соседние пряди качались не в такт).
@export var sway_phase: float = 0.0
# Сколько "волн" укладывается по пряди.
@export var sway_waves: float = 1.0

@export_group("Player Swing")
# МАКСИМАЛЬНЫЙ РАЗМАХ РАСКАЧКИ ИГРОКОМ у кончика, пиксели.
# Раскачка A/D — это сюда: вошь накачивает силу в Louse, прядь отклоняется.
# Множитель t*t делает так, что у корня отклонения почти нет, а у кончика —
# максимум (физически: конец волоса подвижнее, его раскачать проще).
@export var player_swing_amplitude: float = 120.0
# Скорость затухания раскачки после того, как вошь отпустила прядь (сек^-1).
@export var player_swing_decay: float = 0.6

@export_group("Visuals")
@export var main_color: Color = Color(0.27, 0.15, 0.1, 1.0)
@export var highlight_color: Color = Color(0.47, 0.29, 0.19, 1.0)
@export var show_highlight: bool = true
# Цвет маркера-кончика (где волос заканчивается).
@export var tip_color: Color = Color(0.36, 0.2, 0.13, 1.0)

# Текущее время покачивания (обновляет HairField каждый кадр).
var sway_time: float = 0.0

# Текущая сила игроцкой раскачки 0..1 и фаза волны.
var _player_swing_strength: float = 0.0
var _player_swing_time: float = 0.0

var _base_points: PackedVector2Array = PackedVector2Array()
var _main_line: Line2D
var _highlight_line: Line2D
var _tip_cap: Polygon2D


func _ready() -> void:
	add_to_group("hair_strand")
	_generate_base_points()
	_build_lines()
	_build_tip_cap()
	_update_visuals()


# Точка на пряди по t (0 — корень, 1 — кончик), с учётом покачивания и раскачки.
func get_point_at(t: float) -> Vector2:
	var clamped_t: float = clampf(t, 0.0, 1.0)
	var local_point: Vector2 = _sample_base_point(clamped_t)
	local_point.x += _sway_offset(clamped_t)
	return to_global(local_point)


# Направление вдоль пряди в точке t (нужно вше для поворота и полёта).
func get_tangent_at(t: float) -> Vector2:
	var before: Vector2 = get_point_at(t - 0.015)
	var after: Vector2 = get_point_at(t + 0.015)
	var tangent: Vector2 = after - before

	if tangent.length_squared() < 0.0001:
		return Vector2.DOWN

	return tangent.normalized()


func get_root_global() -> Vector2:
	return to_global(Vector2.ZERO)


# Ближайшая точка пряди к заданной мировой позиции.
# Возвращает словарь {strand, point, t, distance} или {} если точек мало.
# Используется для захвата Space и переползания A/D.
func get_closest_point(global_position_to_check: Vector2) -> Dictionary:
	if _base_points.size() < 2:
		return {}

	var local_position: Vector2 = to_local(global_position_to_check)
	var closest_distance: float = INF
	var closest_t: float = 0.0
	var closest_local_point: Vector2 = Vector2.ZERO

	for index in range(_base_points.size() - 1):
		var t0: float = float(index) / float(_base_points.size() - 1)
		var t1: float = float(index + 1) / float(_base_points.size() - 1)
		var a: Vector2 = _base_points[index]
		var b: Vector2 = _base_points[index + 1]
		a.x += _sway_offset(t0)
		b.x += _sway_offset(t1)

		var candidate: Vector2 = Geometry2D.get_closest_point_to_segment(local_position, a, b)
		var distance: float = local_position.distance_squared_to(candidate)

		if distance < closest_distance:
			closest_distance = distance
			var segment_length_squared: float = a.distance_squared_to(b)
			var segment_t: float = 0.0
			if segment_length_squared > 0.0001:
				segment_t = clampf((candidate - a).dot(b - a) / segment_length_squared, 0.0, 1.0)
			closest_t = lerpf(t0, t1, segment_t)
			closest_local_point = candidate

	return {
		"strand": self,
		"point": to_global(closest_local_point),
		"t": closest_t,
		"distance": sqrt(closest_distance),
	}


# Обновление времени покачивания. DELTA НУЖНА ТОЛЬКО ДЛЯ затухания раскачки.
func set_sway_time(value: float, delta: float = 0.0) -> void:
	sway_time = value

	# Раскачка игрока затухает сама, если вша больше не качает прядь.
	if delta > 0.0 and _player_swing_strength > 0.0:
		_player_swing_strength = maxf(0.0, _player_swing_strength - player_swing_decay * delta)

	_update_visuals()


# Вша передаёт сюда силу (0..1) и фазу своей раскачки.
func set_player_swing(strength: float, phase: float) -> void:
	_player_swing_strength = clampf(strength, 0.0, 1.0)
	_player_swing_time = phase
	_update_visuals()


# Пересборка формы после ручного изменения bend/lean.
# Нужно событию "гребень": оно собирает пряди в пучок и возвращает их обратно.
func regenerate_shape() -> void:
	_generate_base_points()
	_update_visuals()


# Основные точки пряди (форма без покачивания), считаются один раз в _ready.
func _generate_base_points() -> void:
	_base_points.clear()
	var point_count: int = maxi(segments, 2)

	for index in range(point_count + 1):
		var t: float = float(index) / float(point_count)
		var x: float = lean * t + bend * t * t
		x += sin(t * PI * wiggle_waves) * wiggle * t
		_base_points.append(Vector2(x, strand_length * t))


# Линейная интерполяция точки по базовому массиву (без покачивания).
func _sample_base_point(t: float) -> Vector2:
	if _base_points.is_empty():
		return Vector2.ZERO

	var last_index: int = _base_points.size() - 1
	var scaled_t: float = clampf(t, 0.0, 1.0) * float(last_index)
	var index: int = int(floor(scaled_t))
	var next_index: int = mini(index + 1, last_index)
	var local_t: float = scaled_t - float(index)
	return _base_points[index].lerp(_base_points[next_index], local_t)


# ЧИСЛО ДЛЯ БАЛАНСА: итоговое боковое отклонение в точке t.
# Состоит из фонового покачивания + раскачки игрока. Множитель t*t даёт
# "закреплённость у корня" и максимальную свободу у кончика.
func _sway_offset(t: float) -> float:
	var total: float = 0.0

	if not is_zero_approx(sway_amplitude):
		var wave: float = sin(sway_time * sway_speed + sway_phase + t * TAU * sway_waves)
		total += wave * sway_amplitude

	if not is_zero_approx(_player_swing_strength):
		var swing_wave: float = cos(_player_swing_time + t * 2.0)
		total += swing_wave * _player_swing_strength * player_swing_amplitude

	return total * t * t


# Создание визуала линии (Line2D) и блика.
func _build_lines() -> void:
	_main_line = Line2D.new()
	_main_line.name = "MainLine"
	_main_line.width = thickness
	_main_line.default_color = main_color
	_main_line.antialiased = false
	_main_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_main_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_main_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(_main_line)

	_highlight_line = Line2D.new()
	_highlight_line.name = "HighlightLine"
	_highlight_line.width = maxf(1.0, thickness * 0.28)
	_highlight_line.default_color = highlight_color
	_highlight_line.antialiased = false
	_highlight_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_highlight_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_highlight_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	_highlight_line.visible = show_highlight
	_main_line.add_child(_highlight_line)


# Маркер-точка на кончике пряди, чтобы было видно, где волос заканчивается.
func _build_tip_cap() -> void:
	_tip_cap = Polygon2D.new()
	_tip_cap.name = "TipCap"
	_tip_cap.color = tip_color

	# Маленький круг из 12 точек радиусом, зависящим от толщины.
	var radius: float = maxf(2.0, thickness * 0.7)
	var circle: PackedVector2Array = PackedVector2Array()
	for index in range(12):
		var angle: float = TAU * float(index) / 12.0
		circle.append(Vector2(cos(angle), sin(angle)) * radius)
	_tip_cap.polygon = circle
	add_child(_tip_cap)


# Пересчёт вершин линии и маркера кончика под текущее покачивание.
func _update_visuals() -> void:
	if _main_line == null or _base_points.is_empty():
		return

	var points: PackedVector2Array = PackedVector2Array()
	for index in range(_base_points.size()):
		var t: float = float(index) / float(_base_points.size() - 1)
		var point: Vector2 = _base_points[index]
		point.x += _sway_offset(t)
		points.append(point)

	_main_line.points = points
	_highlight_line.points = points
	_highlight_line.width = maxf(1.0, thickness * 0.28)
	_highlight_line.default_color = highlight_color
	_highlight_line.visible = show_highlight

	# Маркер кончика следует за последней точкой пряди.
	if _tip_cap != null:
		_tip_cap.position = points[-1]
