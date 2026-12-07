# =============================================================================
# Louse (вошь) — управляемый персонаж.
#
# ВАЖНО ДЛЯ НОВИЧКОВ В GODOT:
# - CharacterBody2D — узел, который сам двигается физикой. "velocity" — вектор
#   скорости в пикселях в секунду, move_and_slide() применяет его к позиции.
# - Волосы представлены "прядями" (HairStrand). Каждая прядь параметризована
#   числом t от 0 до 1: t=0 — корень (у кожи головы), t=1 — кончик волоса.
#   Вошь ходит по пряди, меняя только своё t.
# - _physics_process(delta) вызывается физикой ~60 раз в секунду, delta —
#   время одного кадра (обычно 1/60). Все движения должны умножаться на delta,
#   чтобы скорость не зависела от FPS.
# =============================================================================

class_name Louse
extends CharacterBody2D

# События, на которые могут подписаться другие узлы (например, сцена уровня).
signal attached(strand: HairStrand, strand_t: float)
signal detached
signal hurt
signal died
signal respawned

# Состояния персонажа. FREE — падает по воздуху, ATTACHED — сидит на волосе,
# HURT — короткое окно после урона, DEAD — жизни закончились.
enum State {
	FREE,
	ATTACHED,
	HURT,
	DEAD,
}

# ---------------------------------------------------------------------------
# ТЮНИНГ: все числа ниже можно безбоязненно менять в редакторе Godot
# (панель Inspector справа), не трогая код. Подбирайте под ощущения игры.
# ---------------------------------------------------------------------------

@export_group("Movement")
# Скорость ползания вдоль волоса, пикселей в секунду.
@export var crawl_speed: float = 165.0
# Множитель гравитации в свободном падении (1.0 — нормальная).
@export var fall_gravity_scale: float = 1.0
# Торможение по горизонтали в воздухе (больше — медленнее снос).
@export var air_drag: float = 180.0
# РАДИУС ЗАХВАТА ПРОБЕЛОМ — увеличен по просьбе (было 155, стало 220).
@export var grab_radius: float = 220.0
# РАДИУС ПЕРЕКЛЮЧЕНИЯ НА ПЕРЕСЕЧЕНИИ: если рядом (в этом радиусе) есть другой
# волос, Space переключает вошь на него (вместо отрыва).
# ТЮНИНГ: больше — переключаться легче, но крестики перестают быть "точными".
@export var intersection_switch_radius: float = 56.0
# "Буфер" захвата: если нажать Space чуть раньше, чем подлететь к волосу, захват всё равно сработает.
@export var grab_buffer_time: float = 0.15
# Пауза после захвата/отрыва, чтобы не было случайных переползаний.
@export var detach_cooldown_time: float = 0.18
# Минимальное t на пряди — вошь не может заползти выше этого значения
# (это и есть граница кожи головы/скальпа).
@export var min_t_on_strand: float = 0.05

@export_group("Swing")
# Механика раскачки: чередующиеся нажатия A/D в такт движения качают прядь.
# РАСКАЧКА, ПИКЕ — Space ОТРЫВАЕТ ВШУ С ИМПУЛЬСОМ (перелёт к соседним волосам).
# Прибавка силы за каждое удачное нажатие (0..1, ~3 нажатия = максимум).
@export var swing_pump_gain: float = 0.34
# Максимальная раскрутка (угловая скорость волны, рад/с).
@export var swing_max_omega: float = 5.5
# Базовая раскрутка, с которой вошь качается сама по себе.
@export var swing_base_omega: float = 3.2
# Скорость затухания раскачки (единиц силы в секунду).
@export var swing_decay: float = 0.12
# ПОРОГ УГЛА РАСКАЧКИ (ваш вариант 45°/135° к горизонту): раскачка A/D активна
# только на волосах, которые ближе к вертикали (отклонение касательной волоса
# от вертикали <= swing_angle_band_deg). На более горизонтальных волосах A/D
# ПОЛЗУТ, а раскачка полностью отключена.
# ТЮНИНГ: 45 — классика, 30 — строже (почти только вертикальные), 60 — мягче.
@export var swing_angle_band_deg: float = 45.0
# Минимальная пауза между "насосами" раскачки (защита от дабл-кликов).
@export var swing_pump_cooldown: float = 0.22
# Порог силы раскачки, начиная с которого Space делает мощный отрыв.
@export var swing_peak_threshold: float = 0.15
# Скорость мощного отрыва вбок в пике раскачки (пиксели/сек).
@export var swing_launch_speed: float = 300.0
# Добавка к отрыву вдоль волоса (чтобы вошь не только летела вбок).
@export var swing_launch_along: float = 60.0
# Скорость доворота "головы вперёд" (рад/с). Больше — резче.
@export var turn_speed: float = 10.0

@export_group("Health")
# Неуязвимость после урона, секунды (моргание).
@export var invulnerability_time: float = 1.5
# Сколько длится состояние HURT, секунды.
@export var hurt_lock_time: float = 0.3
# Как часто обновлять "безопасную точку" для респавна, секунды.
@export var safe_point_interval: float = 0.4
# Рисовать ли отладку (круги радиусов, линии).
@export var debug_draw: bool = false

@onready var _sprite: Sprite2D = $Sprite2D

# --- Внутреннее состояние (менять вручную не нужно) ---
var _state: State = State.FREE
var _current_strand: HairStrand = null
var _current_t: float = 0.0
var _safe_strand: HairStrand = null
var _safe_t: float = 0.0
var _spawn_position: Vector2 = Vector2.ZERO
var _hair_field: HairField = null
var _grab_buffer: float = 0.0
var _detach_cooldown: float = 0.0
var _invulnerability: float = 0.0
var _hurt_timer: float = 0.0
var _safe_timer: float = 0.0
var _flash_time: float = 0.0

# --- Раскачка ---
var _swing_strength: float = 0.0  # 0..1, сколько раскачали прядь
var _swing_time: float = 0.0      # фаза волны, растёт со временем
var _swing_omega: float = 3.2     # текущая скорость волны
var _pump_cooldown: float = 0.0   # таймер между "насосами"

# --- Поворот головы по движению ---
var _last_position: Vector2 = Vector2.ZERO
var _heading: float = PI / 2.0  # стартовое направление — вниз


func _ready() -> void:
	# Режим "плавающий": без пола, вошь просто летает/цепляется.
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	_spawn_position = global_position
	_last_position = global_position
	_find_hair_field()
	queue_redraw()


func set_spawn_position(value: Vector2) -> void:
	_spawn_position = value


func set_debug_draw(enabled: bool) -> void:
	debug_draw = enabled
	queue_redraw()


func is_attached() -> bool:
	return _state == State.ATTACHED and _current_strand != null


func get_state_name() -> String:
	match _state:
		State.FREE:
			return "FREE"
		State.ATTACHED:
			return "ATTACHED"
		State.HURT:
			return "HURT"
		State.DEAD:
			return "DEAD"
	return "UNKNOWN"


# Текст для отладочной панели (показывает силу раскачки и режим клавиш).
func get_debug_text() -> String:
	var strand_text: String = "—"
	if _current_strand != null and is_instance_valid(_current_strand):
		strand_text = "%s, t=%.2f" % [_current_strand.name, _current_t]

	var mode_text: String = "—"
	if _current_strand != null and is_instance_valid(_current_strand):
		# Подсказываем, что сейчас делают клавиши на этом волосе.
		mode_text = "горизонт. (A/D ползут)" if _is_strand_horizontal() else "вертик. (A/D раскачка)"

	return "Состояние: %s\nВолос: %s\nЖизни: %d/%d\nСкорость: %.0f\nРаскачка: %.0f%%\nРежим: %s" % [
		get_state_name(),
		strand_text,
		GameState.lives,
		GameState.MAX_LIVES,
		velocity.length(),
		_swing_strength * 100.0,
		mode_text,
	]


# Урон от препятствий. Сброс invulnerability_time не даёт умирать за один кадр.
func take_damage(amount: int = 1) -> void:
	if _state == State.DEAD or _invulnerability > 0.0:
		return

	var run_ended: bool = GameState.damage(amount)
	_invulnerability = invulnerability_time
	_hurt_timer = hurt_lock_time
	_flash_time = 0.0

	# Урон сбивает с волоса: вошь отлетает с импульсом прочь от опасности.
	if _current_strand != null and is_instance_valid(_current_strand):
		var tangent: Vector2 = _current_strand.get_tangent_at(_current_t)
		_detach(tangent * 45.0 + Vector2.UP * 90.0)

	_state = State.HURT

	if run_ended:
		_die()
	else:
		hurt.emit()


# Падение вниз мимо уровня: без потери жизни возвращаемся к безопасной точке.
func fall_into_death_zone() -> void:
	if _state == State.DEAD:
		return
	respawn_at_safe_point()


func respawn_at_safe_point() -> void:
	_state = State.FREE
	_current_strand = null
	velocity = Vector2.ZERO
	_grab_buffer = 0.0
	_detach_cooldown = detach_cooldown_time
	_hurt_timer = 0.0
	_invulnerability = 0.8
	_flash_time = 0.0
	_swing_strength = 0.0
	_swing_time = 0.0

	# Приоритет респавна (по ГДД): чекпоинт (с полными жизнями) > последняя
	# безопасная точка на волосе > стартовая точка уровня.
	if GameState.checkpoint_id != "":
		GameState.restore_lives()
		global_position = GameState.checkpoint_position
		var nearest_after_checkpoint: Dictionary = _find_nearest_hair(grab_radius)
		if not nearest_after_checkpoint.is_empty():
			_attach_to(nearest_after_checkpoint["strand"], nearest_after_checkpoint["t"])
		else:
			_state = State.FREE
		_invulnerability = 1.0
	elif _safe_strand != null and is_instance_valid(_safe_strand):
		# Есть сохранённая безопасная точка — прикрепляемся к ней сразу.
		_attach_to(_safe_strand, _safe_t)
		_invulnerability = 1.0
	else:
		global_position = _spawn_position
		rotation = 0.0

	respawned.emit()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _state == State.DEAD:
		return

	_invulnerability = maxf(0.0, _invulnerability - delta)
	_detach_cooldown = maxf(0.0, _detach_cooldown - delta)
	_flash_time += delta
	_update_flash()

	if _state == State.ATTACHED:
		_update_attached(delta)
	else:
		_update_free(delta)

	_update_heading(delta)

	if debug_draw:
		queue_redraw()


# Space — ключевая клавиша: переключение / отрыв / захват.
# Приоритеты вмешательства:
#   1) рядом пересечение волос   -> Space ПЕРЕКЛЮЧАЕТ на соседний волос;
#   2) волос раскачан в пике     -> Space делает разлёт-перелёт;
#   3) иначе                     -> обычный отрыв.
# В воздухе Space всегда захват ближайшей пряди.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("grab"):
		if _state == State.ATTACHED:
			# Переключение важнее разлёта: на самих крестиках тайминг-прыжок не нужен.
			if not _try_switch_at_intersection():
				_detach(Vector2.ZERO)
		elif _state == State.FREE:
			_grab_buffer = grab_buffer_time


# Ориентация волоса решает, что делают клавиши:
# - волос ближе к вертикали  -> W/S ползут, A/D раскачивают;
# - волос почти горизонтален -> A/D ползут влево-вправо, W/S ничего,
#   раскачка отключена (ограничение по углу 45°/135° к горизонту).
func _update_attached(delta: float) -> void:
	if _current_strand == null or not is_instance_valid(_current_strand):
		_current_strand = null
		_state = State.FREE
		return

	var horizontal: float = Input.get_axis("move_left", "move_right")
	var vertical: float = Input.get_axis("move_up", "move_down")

	if _is_strand_horizontal():
		# На горизонтальном волосе "вперёд" — это A/D. Знак зависит от того,
		# куда смотрит кончик (tangent.x), чтобы D всегда вёл к кончику,
		# а A — к корню, неважно, наклонён волос влево или вправо.
		var along: float = horizontal * signf(_current_strand.get_tangent_at(_current_t).x)
		_crawl(along, delta)
	else:
		# Раскачка: чередующиеся A/D в такт волны качают прядь. Автопереползания
		# на пересечении БОЛЬШЕ НЕТ — только осмысленный Space.
		_update_swing(horizontal, delta)
		_crawl(vertical, delta)

	# Передаём силу раскачки пряди и ставим вошь на её текущую точку.
	_update_attached_transform()
	_update_safe_point(delta)


# Горизонтален ли текущий волос (касательная почти параллельна земной линии).
func _is_strand_horizontal() -> bool:
	if _current_strand == null:
		return false

	var tangent: Vector2 = _current_strand.get_tangent_at(_current_t)
	# Угол касательной к горизонту, приведённый к диапазону 0..180 градусов.
	var angle_from_horizontal: float = rad_to_deg(absf(angle_difference(tangent.angle(), 0.0)))
	return (
		angle_from_horizontal < swing_angle_band_deg
		or angle_from_horizontal > 180.0 - swing_angle_band_deg
	)


# Ползание вдоль волоса: меняем t (0 — корень, 1 — кончик). along > 0 — к кончику.
func _crawl(along: float, delta: float) -> void:
	if _current_strand == null or absf(along) <= 0.01:
		return

	var strand_length: float = maxf(_current_strand.strand_length, 1.0)
	_current_t = clampf(
		_current_t + along * (crawl_speed / strand_length) * delta,
		min_t_on_strand,  # не выше скальпа
		1.0
	)

	# Дошёл до кончика и продолжаешь в ту же сторону — срываешься.
	if _current_t >= 1.0 and along > 0.0:
		_detach(Vector2.ZERO)


# Раскачка: "насос" при нажатии в ту же сторону, куда качается волна.
func _update_swing(horizontal: float, delta: float) -> void:
	_pump_cooldown = maxf(0.0, _pump_cooldown - delta)
	_swing_time += _swing_omega * delta
	_swing_strength = maxf(0.0, _swing_strength - swing_decay * delta)

	# Направление движения волны: фаза = cos(swing_time), скорость = -sin(swing_time).
	var motion_side: int = -signf(sin(_swing_time))

	if _current_strand != null and absf(horizontal) > 0.01 and _pump_cooldown <= 0.0:
		# Только нажатие в сторону текущего движения добавляет силу.
		if signf(horizontal) == motion_side:
			_swing_strength = minf(_swing_strength + swing_pump_gain, 1.0)
		_pump_cooldown = swing_pump_cooldown

	# Раскрутка плавно стремится к базовой; сильная раскачка поднимает её к максимуму.
	_swing_omega = lerpf(swing_base_omega, swing_max_omega, _swing_strength)


# --- Поведение в свободном падении ---
func _update_free(delta: float) -> void:
	if _state == State.HURT:
		_hurt_timer = maxf(0.0, _hurt_timer - delta)
		if _hurt_timer <= 0.0:
			_state = State.FREE

	# Буфер захвата: Space был нажат, вошь ещё подлетает к волосу.
	if _grab_buffer > 0.0:
		_grab_buffer = maxf(0.0, _grab_buffer - delta)
		if _state == State.FREE and _try_attach():
			return

	var gravity: Vector2 = Vector2(0.0, 520.0)
	if _hair_field != null:
		gravity = _hair_field.gravity

	velocity += gravity * fall_gravity_scale * delta
	velocity.x = move_toward(velocity.x, 0.0, air_drag * delta)
	move_and_slide()


# Захват: ищем ближайшую прядь в радиусе grab_radius.
func _try_attach() -> bool:
	var nearest: Dictionary = _find_nearest_hair(grab_radius)
	if nearest.is_empty():
		return false
	if nearest["distance"] > grab_radius:
		return false

	_attach_to(nearest["strand"], nearest["t"])
	return true


func _find_nearest_hair(max_distance: float) -> Dictionary:
	if _hair_field == null:
		_find_hair_field()
	if _hair_field == null:
		return {}
	return _hair_field.find_nearest(global_position, max_distance)


# Старт уровня: вошь с самого начала прикреплена к ближайшему волосу.
# Спавн-позицию для респавна передвигаем на точку прикрепления, чтобы при
# падении без безопасной точки вошь возвращалась именно на волос, а не в воздух.
func spawn_attached() -> void:
	_find_hair_field()
	if _hair_field == null:
		return

	var nearest: Dictionary = _hair_field.find_nearest(global_position, grab_radius)
	if nearest.is_empty():
		return

	_attach_to(nearest["strand"], nearest["t"])
	_spawn_position = global_position


# Переключение на пересечении: если рядом (в intersection_switch_radius) есть
# соседний волос — Space переводит вошь на него, а не отцепляет.
# Так игрок САМ выбирает момент, и нет случайных "автоперелетов" на крестиках.
func _try_switch_at_intersection() -> bool:
	if _hair_field == null or _current_strand == null:
		return false

	var candidate: Dictionary = _hair_field.find_switch_candidate(
		global_position,
		_current_strand,
		intersection_switch_radius
	)

	if candidate.is_empty():
		return false

	_attach_to(candidate["strand"], candidate["t"])
	return true


func _attach_to(strand: HairStrand, strand_t: float) -> void:
	if strand == null or not is_instance_valid(strand):
		return

	_current_strand = strand
	_current_t = clampf(strand_t, min_t_on_strand, 1.0)
	_state = State.ATTACHED
	velocity = Vector2.ZERO
	_grab_buffer = 0.0
	_detach_cooldown = detach_cooldown_time
	_hurt_timer = 0.0
	_safe_timer = 0.0
	_last_position = global_position
	_update_attached_transform()
	attached.emit(_current_strand, _current_t)
	queue_redraw()


# Отрыв от волоса. Если вошь успела раскачать прядь — это происходит в пике
# раскачки и превращается в перелёт с усилием swing_launch_speed.
func _detach(push_velocity: Vector2) -> void:
	if _current_strand == null:
		return

	var tangent: Vector2 = _current_strand.get_tangent_at(_current_t)
	var swing_value: float = _swing_strength * cos(_swing_time)
	# Направление "наружу от пряди" — в сторону, куда отогнута прядь (локальный X).
	var swing_side: Vector2 = Vector2.RIGHT.rotated(_current_strand.rotation)

	_current_strand = null
	_state = State.FREE
	_detach_cooldown = detach_cooldown_time

	if push_velocity != Vector2.ZERO:
		velocity = push_velocity
	elif swing_value >= swing_peak_threshold or swing_value <= -swing_peak_threshold:
		# Мощный отрыв: летим в сторону, куда отогнута прядь (вбок).
		velocity = swing_side * signf(swing_value) * swing_launch_speed + tangent * swing_launch_along
	else:
		# Обычный отрыв: короткий толчок, чтобы отклеиться от волоса.
		velocity = tangent * 55.0 + Vector2.UP * 45.0

	# После отрыва прядь плавно успокаивается сама (затухание в HairStrand).
	_swing_strength = 0.0
	_swing_time = 0.0

	detached.emit()
	queue_redraw()


# Ставит вшу точно на точку пряди и разворачивает головой по движению.
func _update_attached_transform() -> void:
	if _current_strand == null:
		return

	# Каждый кадр передаём пряди силу/фазу раскачки, чтобы вошь качалась вместе с ней.
	_current_strand.set_player_swing(_swing_strength, _swing_time)
	global_position = _current_strand.get_point_at(_current_t)


# Поворот "голова вперёд": плавно доворачиваемся к направлению фактического
# движения (по разнице позиций). Работает и на волосе, и в полёте.
func _update_heading(delta: float) -> void:
	if _state == State.DEAD:
		return

	var movement: Vector2 = global_position - _last_position
	_last_position = global_position

	if movement.length_squared() > 0.25:
		_heading = lerp_angle(_heading, movement.angle(), turn_speed * delta)

	# Спрайт вши нарисован головой вправо (+X), поэтому поворот и есть направление.
	rotation = _heading


# Сохранение "безопасной точки": не прямо у скальпа, не на кончике и не в опасности.
func _update_safe_point(delta: float) -> void:
	if _current_strand == null:
		return

	_safe_timer += delta
	if _safe_timer < safe_point_interval:
		return
	_safe_timer = 0.0

	if _current_t < min_t_on_strand + 0.05 or _current_t > 0.94:
		return
	if _is_touching_hazard(global_position):
		return

	_safe_strand = _current_strand
	_safe_t = _current_t


# Проверка PhysicsDirectSpaceState2D: стоит ли точка внутри препятствия.
# collision_mask = 2 — это слой "Hazard" (слой 2 в настройках проекта).
func _is_touching_hazard(world_position: Vector2) -> bool:
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var query: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()
	query.position = world_position
	query.collision_mask = 2
	query.collide_with_areas = true
	query.collide_with_bodies = false
	return not space.intersect_point(query, 1).is_empty()


func _find_hair_field() -> void:
	_hair_field = get_tree().get_first_node_in_group("hair_field") as HairField
	if _hair_field == null:
		_hair_field = get_parent().get_node_or_null("HairField") as HairField


# Моргание в период неуязвимости (полупрозрачность спрайта).
func _update_flash() -> void:
	if _sprite == null:
		return

	if _invulnerability <= 0.0:
		_sprite.modulate.a = 1.0
		return

	var flash: float = 0.45 + 0.55 * absf(sin(_flash_time * 22.0))
	_sprite.modulate.a = flash


func _die() -> void:
	_state = State.DEAD
	_current_strand = null
	velocity = Vector2.ZERO
	if _sprite != null:
		_sprite.modulate = Color(0.65, 0.25, 0.2, 1.0)
	died.emit()
	queue_redraw()


# Отладочные круги: радиус захвата (синий круг) и направление к корню пряди.
func _draw() -> void:
	if not debug_draw:
		return

	draw_arc(Vector2.ZERO, grab_radius, 0.0, TAU, 64, Color(0.3, 0.8, 1.0, 0.25), 1.5)
	draw_circle(Vector2.ZERO, 3.0, Color(1.0, 0.9, 0.25, 0.9))

	if _current_strand != null and is_instance_valid(_current_strand):
		draw_line(Vector2.ZERO, to_local(_current_strand.get_root_global()), Color(0.9, 0.7, 0.25, 0.35), 1.0)
